import 'package:dementia_care/core/sync/sync_outbox.dart';

/// Browser: uploads waiting while offline are kept until the page closes.
SyncOutbox createLocalOutbox() => MemorySyncOutbox();
