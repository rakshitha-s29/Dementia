import 'dart:async';

/// Waits up to [within] for a Firestore write to be acknowledged.
///
/// With offline persistence enabled, Firestore applies writes to the local
/// cache immediately but only completes the future once the server confirms,
/// which never happens while offline. Returns true when the server confirmed,
/// false when the write is still queued locally (it will sync later). Errors
/// such as permission-denied are rethrown.
Future<bool> confirmOrQueue(
  Future<void> write, {
  Duration within = const Duration(seconds: 4),
}) async {
  var confirmed = false;
  await write.then((_) => confirmed = true).timeout(within, onTimeout: () => false);
  return confirmed;
}
