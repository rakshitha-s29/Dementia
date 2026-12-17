import 'dart:io';

import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import 'package:dementia_care/core/sync/sync_outbox.dart';

/// Phones and desktop: `smriticare_outbox.sqlite` in the app's documents
/// folder, opened lazily so app start-up never waits on disk.
SyncOutbox createLocalOutbox() => DeferredSyncOutbox(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}smriticare_outbox.sqlite');
      return DriftSyncOutbox(OutboxDatabase(NativeDatabase.createInBackground(file)));
    });

/// For tests: a SQLite outbox in memory.
DriftSyncOutbox inMemoryDriftOutbox() => DriftSyncOutbox(OutboxDatabase(NativeDatabase.memory()));
