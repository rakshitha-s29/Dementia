import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

/// A change that Firestore cannot queue by itself and must be retried when
/// the phone is back online. Firestore already caches documents and queues
/// document writes (game sessions, journal text, schedule updates) and replays
/// them with their fixed ids, so the outbox only holds file uploads.
class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.entryId,
    required this.patientId,
    required this.field,
    required this.localPath,
    required this.folder,
    required this.contentType,
    required this.createdAt,
    this.attempts = 0,
    this.lastError,
  });

  /// `<entryId>_<field>`: re-queuing the same upload replaces it (no duplicates).
  final String id;
  final String entryId;
  final String patientId;

  /// Journal field the uploaded URL goes into: photoUrl | voiceNoteUrl.
  final String field;
  final String localPath;

  /// Storage sub-folder: photos | voice.
  final String folder;
  final String contentType;
  final DateTime createdAt;
  final int attempts;
  final String? lastError;

  static String idFor(String entryId, String field) => '${entryId}_$field';
}

abstract class SyncOutbox {
  Future<void> enqueue(OutboxItem item);
  Future<List<OutboxItem>> pending();
  Future<void> remove(String id);
  Future<void> recordFailure(String id, String error);
  Future<int> count();
}

/// In-memory outbox for the web build (where uploads aren't queued) and tests.
class MemorySyncOutbox implements SyncOutbox {
  final Map<String, OutboxItem> _items = {};

  @override
  Future<void> enqueue(OutboxItem item) async => _items[item.id] = item;

  @override
  Future<List<OutboxItem>> pending() async =>
      _items.values.toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<void> remove(String id) async => _items.remove(id);

  @override
  Future<void> recordFailure(String id, String error) async {
    final i = _items[id];
    if (i == null) return;
    _items[id] = OutboxItem(
      id: i.id,
      entryId: i.entryId,
      patientId: i.patientId,
      field: i.field,
      localPath: i.localPath,
      folder: i.folder,
      contentType: i.contentType,
      createdAt: i.createdAt,
      attempts: i.attempts + 1,
      lastError: error,
    );
  }

  @override
  Future<int> count() async => _items.length;
}

/// The local SQLite database (Drift) holding the `sync_outbox` table.
/// One table, so it is written by hand rather than with drift_dev codegen.
class OutboxDatabase extends GeneratedDatabase {
  OutboxDatabase(super.executor);

  static const _createTable = '''
    CREATE TABLE IF NOT EXISTS sync_outbox (
      id TEXT NOT NULL PRIMARY KEY,
      entry_id TEXT NOT NULL,
      patient_id TEXT NOT NULL,
      field TEXT NOT NULL,
      local_path TEXT NOT NULL,
      folder TEXT NOT NULL,
      content_type TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0,
      last_error TEXT
    )''';

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => customStatement(_createTable),
        beforeOpen: (_) => customStatement(_createTable),
      );
}

class DriftSyncOutbox implements SyncOutbox {
  DriftSyncOutbox(this._db);

  /// Opens (or creates) `smriticare_outbox.sqlite` in the app's documents folder.
  static Future<DriftSyncOutbox> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}smriticare_outbox.sqlite');
    return DriftSyncOutbox(OutboxDatabase(NativeDatabase.createInBackground(file)));
  }

  /// For tests.
  factory DriftSyncOutbox.inMemory() => DriftSyncOutbox(OutboxDatabase(NativeDatabase.memory()));

  final OutboxDatabase _db;

  @override
  Future<void> enqueue(OutboxItem i) => _db.customStatement(
        'INSERT OR REPLACE INTO sync_outbox '
        '(id, entry_id, patient_id, field, local_path, folder, content_type, created_at, attempts, last_error) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          i.id,
          i.entryId,
          i.patientId,
          i.field,
          i.localPath,
          i.folder,
          i.contentType,
          i.createdAt.millisecondsSinceEpoch,
          i.attempts,
          i.lastError,
        ],
      );

  @override
  Future<List<OutboxItem>> pending() async {
    final rows = await _db.customSelect('SELECT * FROM sync_outbox ORDER BY created_at').get();
    return [
      for (final r in rows)
        OutboxItem(
          id: r.read<String>('id'),
          entryId: r.read<String>('entry_id'),
          patientId: r.read<String>('patient_id'),
          field: r.read<String>('field'),
          localPath: r.read<String>('local_path'),
          folder: r.read<String>('folder'),
          contentType: r.read<String>('content_type'),
          createdAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('created_at')),
          attempts: r.read<int>('attempts'),
          lastError: r.readNullable<String>('last_error'),
        ),
    ];
  }

  @override
  Future<void> remove(String id) => _db.customStatement('DELETE FROM sync_outbox WHERE id = ?', [id]);

  @override
  Future<void> recordFailure(String id, String error) => _db.customStatement(
        'UPDATE sync_outbox SET attempts = attempts + 1, last_error = ? WHERE id = ?',
        [error, id],
      );

  @override
  Future<int> count() async {
    final row = await _db.customSelect('SELECT COUNT(*) AS c FROM sync_outbox').getSingle();
    return row.read<int>('c');
  }

  Future<void> close() => _db.close();
}

/// Opens the real outbox lazily so app start-up isn't delayed.
class DeferredSyncOutbox implements SyncOutbox {
  DeferredSyncOutbox(Future<SyncOutbox> Function() open) : _open = open;

  final Future<SyncOutbox> Function() _open;
  Future<SyncOutbox>? _opened;
  Future<SyncOutbox> get _db => _opened ??= _open();

  @override
  Future<void> enqueue(OutboxItem item) async => (await _db).enqueue(item);

  @override
  Future<List<OutboxItem>> pending() async => (await _db).pending();

  @override
  Future<void> remove(String id) async => (await _db).remove(id);

  @override
  Future<void> recordFailure(String id, String error) async => (await _db).recordFailure(id, error);

  @override
  Future<int> count() async => (await _db).count();
}
