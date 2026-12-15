import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Persists cognitive game sessions (engagement metrics only).
abstract class GameRepository {
  /// All sessions for [patientId], newest first.
  Stream<List<GameSession>> watchSessions(String patientId);

  /// Creates the session document. Uses the session id as the document id so
  /// an offline retry can never create a duplicate.
  Future<void> saveSession(GameSession session);
}

class FirestoreGameRepository implements GameRepository {
  FirestoreGameRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<GameSession>> watchSessions(String patientId) {
    // Single-field query + in-memory sort: no composite index required.
    return _firestore
        .collection(FirestoreCollections.gameSessions)
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snap) => snap.docs.map((d) => GameSession.fromMap(d.data(), id: d.id)).toList()
          ..sort((a, b) => b.completedAt.compareTo(a.completedAt)));
  }

  @override
  Future<void> saveSession(GameSession session) {
    return _firestore
        .collection(FirestoreCollections.gameSessions)
        .doc(session.sessionId)
        .set(session.toMap());
  }
}

/// Number of sessions played on the same calendar day as [now].
int sessionsPlayedOn(List<GameSession> sessions, DateTime now) => sessions
    .where((s) =>
        s.completedAt.year == now.year &&
        s.completedAt.month == now.month &&
        s.completedAt.day == now.day)
    .length;
