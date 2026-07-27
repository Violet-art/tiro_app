import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/review.dart';
import 'user_repository.dart';

class ReviewRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final UserRepository _userRepo = UserRepository();
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('reviews');

  String newReviewId() => _col.doc().id;

  /// Writes the review and updates the worker's aggregate rating/count
  /// in one call, so the rest of the app never gets out of sync.
  Future<void> submitReview(Review review) async {
    await _col.doc(review.id).set(review.toMap());
    await _userRepo.incrementReviewStats(review.workerId, newRating: review.rating.toDouble());
  }

  Stream<List<Review>> watchReviewsForWorker(String workerId) {
    return _col
        .where('workerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Review.fromMap(d.id, d.data())).toList());
  }
}
