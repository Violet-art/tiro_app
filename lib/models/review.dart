class Review {
  final String id;
  final String bookingId;
  final String customerId;
  final String workerId;
  final String customerName;
  final double rating;
  final String comment;
  final DateTime createdAt;

  const Review({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.workerId,
    required this.customerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory Review.fromJson(
    Map<String, dynamic> json,
  ) {
    return Review(
      id: json['id'] ?? '',
      bookingId: json['bookingId'] ?? '',
      customerId: json['customerId'] ?? '',
      workerId: json['workerId'] ?? '',
      customerName:
          json['customerName'] ?? '',
      rating:
          (json['rating'] ?? 0).toDouble(),
      comment: json['comment'] ?? '',
      createdAt: DateTime.parse(
        json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bookingId': bookingId,
      'customerId': customerId,
      'workerId': workerId,
      'customerName': customerName,
      'rating': rating,
      'comment': comment,
      'createdAt':
          createdAt.toIso8601String(),
    };
  }

  Review copyWith({
    String? id,
    String? bookingId,
    String? customerId,
    String? workerId,
    String? customerName,
    double? rating,
    String? comment,
    DateTime? createdAt,
  }) {
    return Review(
      id: id ?? this.id,
      bookingId:
          bookingId ?? this.bookingId,
      customerId:
          customerId ?? this.customerId,
      workerId:
          workerId ?? this.workerId,
      customerName:
          customerName ?? this.customerName,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      createdAt:
          createdAt ?? this.createdAt,
    );
  }
}