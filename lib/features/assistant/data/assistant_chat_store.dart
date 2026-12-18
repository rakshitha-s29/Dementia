import 'package:cloud_firestore/cloud_firestore.dart';

/// A saved conversation with Smriti: `assistantChats/{chatId}`, readable only
/// by the caregiver who had it.
class SavedChat {
  const SavedChat({
    required this.chatId,
    required this.patientId,
    required this.caregiverUid,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.messages = const [],
  });

  final String chatId;
  final String patientId;
  final String caregiverUid;

  /// The first question, shortened.
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Each bubble as a plain map (see ChatEntry.toMap).
  final List<Map<String, dynamic>> messages;

  factory SavedChat.fromMap(String id, Map<String, dynamic> m) {
    DateTime ts(Object? v) => v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
    return SavedChat(
      chatId: id,
      patientId: m['patientId'] as String? ?? '',
      caregiverUid: m['caregiverUid'] as String? ?? '',
      title: m['title'] as String? ?? 'Chat',
      createdAt: ts(m['createdAt']),
      updatedAt: ts(m['updatedAt']),
      messages: [
        for (final e in (m['messages'] as List?) ?? const [])
          if (e is Map) Map<String, dynamic>.from(e),
      ],
    );
  }

  Map<String, dynamic> toMap() => {
        'patientId': patientId,
        'caregiverUid': caregiverUid,
        'title': title,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        'messages': messages,
      };
}

abstract class AssistantChatStore {
  /// This caregiver's chats about one patient, newest first (without messages
  /// guaranteed; use [load] to open one).
  Stream<List<SavedChat>> watchChats({required String caregiverUid, required String patientId});

  Future<SavedChat?> load(String chatId);

  Future<void> save(SavedChat chat);

  Future<void> delete(String chatId);

  String newId();
}

class FirestoreAssistantChatStore implements AssistantChatStore {
  FirestoreAssistantChatStore({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const collection = 'assistantChats';

  CollectionReference<Map<String, dynamic>> get _col => _db.collection(collection);

  @override
  Stream<List<SavedChat>> watchChats({required String caregiverUid, required String patientId}) => _col
      .where('caregiverUid', isEqualTo: caregiverUid)
      .where('patientId', isEqualTo: patientId)
      .orderBy('updatedAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map((d) => SavedChat.fromMap(d.id, d.data())).toList());

  @override
  Future<SavedChat?> load(String chatId) async {
    final d = await _col.doc(chatId).get();
    return d.exists ? SavedChat.fromMap(d.id, d.data()!) : null;
  }

  @override
  Future<void> save(SavedChat chat) => _col.doc(chat.chatId).set(chat.toMap());

  @override
  Future<void> delete(String chatId) => _col.doc(chatId).delete();

  @override
  String newId() => _col.doc().id;
}
