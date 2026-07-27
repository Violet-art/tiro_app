import 'package:cloud_firestore/cloud_firestore.dart';

/// One document per conversation at /chats/{chatId}.
/// chatId is deterministic: the two participant uids sorted and joined
/// with "_", so two users always land on the same thread no matter who
/// starts it. See ChatRepository.chatIdFor().
class ChatThread {
  final String id;
  final List<String> participantIds;
  final Map<String, String> participantNames; // uid -> display name
  final String lastMessage;
  final DateTime lastTimestamp;
  final Map<String, int> unreadCount; // uid -> unread count for that user

  ChatThread({
    required this.id,
    required this.participantIds,
    required this.participantNames,
    required this.lastMessage,
    required this.lastTimestamp,
    this.unreadCount = const {},
  });

  factory ChatThread.fromMap(String id, Map<String, dynamic> map) {
    return ChatThread(
      id: id,
      participantIds: List<String>.from(map['participantIds'] ?? const []),
      participantNames: Map<String, String>.from(map['participantNames'] ?? const {}),
      lastMessage: map['lastMessage'] ?? '',
      lastTimestamp: (map['lastTimestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      unreadCount: Map<String, int>.from(map['unreadCount'] ?? const {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'participantIds': participantIds,
      'participantNames': participantNames,
      'lastMessage': lastMessage,
      'lastTimestamp': Timestamp.fromDate(lastTimestamp),
      'unreadCount': unreadCount,
    };
  }
}

/// One document per message at /chats/{chatId}/messages/{messageId}.
class ChatMessageDoc {
  final String id;
  final String senderId;
  final String text;
  final DateTime timestamp;

  ChatMessageDoc({
    required this.id,
    required this.senderId,
    required this.text,
    required this.timestamp,
  });

  factory ChatMessageDoc.fromMap(String id, Map<String, dynamic> map) {
    return ChatMessageDoc(
      id: id,
      senderId: map['senderId'] ?? '',
      text: map['text'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'text': text,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}
