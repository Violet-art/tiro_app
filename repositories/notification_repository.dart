import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/notification.dart';

class NotificationRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _itemsCol(String uid) =>
      _db.collection('notifications').doc(uid).collection('items');

  Stream<List<AppNotificationDoc>> watchNotifications(String uid) {
    return _itemsCol(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => AppNotificationDoc.fromMap(d.id, d.data())).toList());
  }

  Future<void> push(String uid, AppNotificationDoc notification) {
    return _itemsCol(uid).add(notification.toMap());
  }

  Future<void> markRead(String uid, String notificationId) {
    return _itemsCol(uid).doc(notificationId).update({'isRead': true});
  }

  Future<void> markAllRead(String uid) async {
    final snap = await _itemsCol(uid).where('isRead', isEqualTo: false).get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}


