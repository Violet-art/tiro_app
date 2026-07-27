import 'package:cloud_firestore/cloud_firestore.dart';

/// One document per review at /reviews/{reviewId}.
/// Written by a client about a worker after a completed job/booking.
class Review {
  final String id;
  final String workerId;
  final String workerName;
  final String clientId;
  final String clientName;
  final String? jobId;
  final String serviceType;
  final int rating; // 1-5
  final List<String> tags;
  final String comment;
  final DateTime createdAt;

  Review({
    required this.id,
    required this.workerId,
    required this.workerName,
    required this.clientId,
    required this.clientName,
    this.jobId,
    required this.serviceType,
    required this.rating,
    this.tags = const [],
    this.comment = "",
    required this.createdAt,
  });

  factory Review.fromMap(String id, Map<String, dynamic> map) {
    return Review(
      id: id,
      workerId: map['workerId'] ?? '',
      workerName: map['workerName'] ?? '',
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? '',
      jobId: map['jobId'],
      serviceType: map['serviceType'] ?? '',
      rating: map['rating'] ?? 0,
      tags: List<String>.from(map['tags'] ?? const []),
      comment: map['comment'] ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'workerId': workerId,
      'workerName': workerName,
      'clientId': clientId,
      'clientName': clientName,
      'jobId': jobId,
      'serviceType': serviceType,
      'rating': rating,
      'tags': tags,
      'comment': comment,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
