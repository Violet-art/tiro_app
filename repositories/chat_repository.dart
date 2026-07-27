import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat.dart';

class ChatRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('chats');

  /// Deterministic thread id so two users always land on the same
  /// conversation regardless of who opens it first.
  String chatIdFor(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return sorted.join('_');
  }

  /// Creates the thread doc if it doesn't exist yet, then returns its id.
  Future<String> ensureThread({
    required String currentUid,
    required String currentName,
    required String otherUid,
    required String otherName,
  }) async {
    final id = chatIdFor(currentUid, otherUid);
    final ref = _col.doc(id);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set(ChatThread(
        id: id,
        participantIds: [currentUid, otherUid],
        participantNames: {currentUid: currentName, otherUid: otherName},
        lastMessage: '',
        lastTimestamp: DateTime.now(),
      ).toMap());
    }
    return id;
  }

  Stream<List<ChatMessageDoc>> watchMessages(String chatId) {
    return _col
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => ChatMessageDoc.fromMap(d.id, d.data())).toList());
  }

  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) async {
    final messagesRef = _col.doc(chatId).collection('messages');
    final now = DateTime.now();
    await messagesRef.add(ChatMessageDoc(id: '', senderId: senderId, text: text, timestamp: now).toMap());
    await _col.doc(chatId).update({
      'lastMessage': text,
      'lastTimestamp': Timestamp.fromDate(now),
    });
  }

  /// All threads a user is part of, most recent first — for a future
  /// "Chats" list screen.
  Stream<List<ChatThread>> watchThreadsFor(String uid) {
    return _col
        .where('participantIds', arrayContains: uid)
        .orderBy('lastTimestamp', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => ChatThread.fromMap(d.id, d.data())).toList());
  }
}
