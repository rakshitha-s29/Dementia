import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/sync/sync_outbox.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';

enum SyncState { online, offline, syncing, synced }

/// Tracks connectivity, replays queued uploads when the phone is back online,
/// and exposes a status for the on-screen sync indicator.
///
/// Firestore handles cached reads and queued document writes itself; this adds
/// what it can't: file uploads made offline, and a visible status.
class SyncService extends ChangeNotifier {
  SyncService({
    required this.outbox,
    required this.media,
    required this.journal,
    Stream<bool>? onlineChanges,
    Future<bool> Function()? checkOnline,
    Future<void> Function()? waitForPendingWrites,
    this.syncedBannerDuration = const Duration(seconds: 3),
  })  : _onlineChanges = onlineChanges ?? _connectivityStream(),
        _checkOnline = checkOnline ?? _connectivityNow,
        _waitForPendingWrites = waitForPendingWrites ?? (() => FirebaseFirestore.instance.waitForPendingWrites());

  final SyncOutbox outbox;
  final PatientMediaService? media;
  final PatientDataRepository? journal;
  final Stream<bool> _onlineChanges;
  final Future<bool> Function() _checkOnline;
  final Future<void> Function() _waitForPendingWrites;
  final Duration syncedBannerDuration;

  SyncState _state = SyncState.online;
  int _pendingUploads = 0;
  bool _processing = false;
  StreamSubscription<bool>? _sub;
  Timer? _syncedTimer;

  SyncState get state => _state;
  int get pendingUploads => _pendingUploads;

  static bool _isOnline(List<ConnectivityResult> r) => r.any((x) => x != ConnectivityResult.none);
  static Stream<bool> _connectivityStream() => Connectivity().onConnectivityChanged.map(_isOnline);
  static Future<bool> _connectivityNow() async => _isOnline(await Connectivity().checkConnectivity());

  Future<void> start() async {
    _pendingUploads = await outbox.count();
    final online = await _checkOnline();
    _setState(online ? SyncState.online : SyncState.offline);
    _sub = _onlineChanges.listen((online) {
      if (!online) {
        _setState(SyncState.offline);
      } else if (_state == SyncState.offline) {
        unawaited(_syncNow());
      }
    });
    if (online && _pendingUploads > 0) await _syncNow();
  }

  /// Queues a journal photo / voice note that couldn't be uploaded.
  Future<void> enqueueJournalMedia({
    required String entryId,
    required String patientId,
    required String field,
    required String localPath,
    required String folder,
    required String contentType,
  }) async {
    await outbox.enqueue(OutboxItem(
      id: OutboxItem.idFor(entryId, field),
      entryId: entryId,
      patientId: patientId,
      field: field,
      localPath: localPath,
      folder: folder,
      contentType: contentType,
      createdAt: DateTime.now(),
    ));
    _pendingUploads = await outbox.count();
    notifyListeners();
  }

  /// Uploads every queued file and points its journal entry at the cloud copy.
  @visibleForTesting
  Future<void> processOutbox() async {
    final media = this.media;
    final journal = this.journal;
    if (media == null || journal == null || _processing) return;
    _processing = true;
    try {
      for (final item in await outbox.pending()) {
        if (!kIsWeb && !File(item.localPath).existsSync()) {
          // The file is gone (app data cleared): nothing can ever be uploaded.
          await outbox.remove(item.id);
          continue;
        }
        try {
          final url = await media.uploadJournalFileOrThrow(
            patientId: item.patientId,
            localPath: item.localPath,
            folder: item.folder,
            contentType: item.contentType,
          );
          await journal.updateJournalMedia(entryId: item.entryId, field: item.field, url: url);
          await outbox.remove(item.id);
        } on FirebaseException catch (e) {
          // Entry deleted meanwhile, or no longer allowed: drop it.
          if (e.code == 'not-found' || e.code == 'permission-denied') {
            await outbox.remove(item.id);
          } else {
            await outbox.recordFailure(item.id, e.code);
          }
        } catch (e) {
          await outbox.recordFailure(item.id, '$e');
        }
      }
    } finally {
      _pendingUploads = await outbox.count();
      _processing = false;
    }
  }

  Future<void> _syncNow() async {
    _setState(SyncState.syncing);
    try {
      await processOutbox();
      await _waitForPendingWrites().timeout(const Duration(seconds: 30));
    } catch (e) {
      debugPrint('Sync incomplete: $e');
    }
    if (_state == SyncState.offline) return; // Went offline again meanwhile.
    _setState(SyncState.synced);
    _syncedTimer?.cancel();
    _syncedTimer = Timer(syncedBannerDuration, () {
      if (_state == SyncState.synced) _setState(SyncState.online);
    });
  }

  void _setState(SyncState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _syncedTimer?.cancel();
    super.dispose();
  }
}
