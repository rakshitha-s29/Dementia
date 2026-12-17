// Picks the outbox for the platform: SQLite (Drift) on phones and desktop,
// in-memory in the browser. Conditional import keeps dart:ffi out of web builds.
export 'local_outbox_web.dart' if (dart.library.io) 'local_outbox_native.dart';
