import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart';

class UserRepository {
  UserRepository();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Get a single user once
  Future<UserModel?> getUser(String uid) async {
    final doc = await _users.doc(uid).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return UserModel.fromMap(doc.data()!, doc.id);
  }

  /// Listen to user changes
  Stream<UserModel?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return UserModel.fromMap(doc.data()!, doc.id);
    });
  }

  /// Update any fields
  Future<void> updateUser(
    String uid,
    Map<String, dynamic> fields,
  ) async {
    fields['updatedAt'] = FieldValue.serverTimestamp();

    await _users.doc(uid).update(fields);
  }

  /// Update active role
  Future<void> setActiveRole(
    String uid,
    String role,
  ) async {
    await _users.doc(uid).update({
      'activeRole': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Update profile photo
  Future<void> setPhotoUrl(
    String uid,
    String url,
  ) async {
    await _users.doc(uid).update({
      'photoUrl': url,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// All workers
  Stream<List<UserModel>> watchWorkers() {
    return _users
        .where('role', isEqualTo: 'worker')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => UserModel.fromMap(
                  doc.data(),
                  doc.id,
                ),
              )
              .toList(),
        );
  }

  /// Update worker rating
  Future<void> incrementReviewStats(
    String workerId, {
    required double newRating,
  }) async {
    final ref = _users.doc(workerId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);

      final data = snapshot.data() ?? {};

      final reviews =
          (data['reviewsCount'] ?? 0) as int;

      final rating =
          ((data['rating'] ?? 0) as num).toDouble();

      final totalReviews = reviews + 1;

      final average =
          ((rating * reviews) + newRating) /
              totalReviews;

      transaction.update(ref, {
        'reviewsCount': totalReviews,
        'rating': average,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}