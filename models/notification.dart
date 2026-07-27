import 'package:cloud_firestore/cloud_firestore.dart';

/// Define the audience type to fix the "Undefined name" errors.
enum NotificationAudience {
  client,
  worker,
}

/// One document per notification at /notifications/{uid}/items/{notifId}.
class AppNotificationDoc {
  final String id;
  final String title;
  final String message;
  final String type; // "quote" | "booking" | "message" | "job_completed" | etc.
  final bool isRead;
  final DateTime createdAt;

  AppNotificationDoc({
    required this.id,
    required this.title,
    required this.message,
    this.type = "general",
    this.isRead = false,
    required this.createdAt,
  });

  factory AppNotificationDoc.fromMap(String id, Map<String, dynamic> map) {
    return AppNotificationDoc(
      id: id,
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      type: map['type'] ?? 'general',
      isRead: map['isRead'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'message': message,
      'type': type,
      'isRead': isRead,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
