class Booking {
  final String id;
  final String customerId;
  final String workerId;
  final String workerName;
  final DateTime bookingDate;
  final String location;
  final String notes;
  final String status;
  final double amount;
  final DateTime createdAt;

  const Booking({
    required this.id,
    required this.customerId,
    required this.workerId,
    required this.workerName,
    required this.bookingDate,
    required this.location,
    required this.notes,
    required this.status,
    required this.amount,
    required this.createdAt,
  });

  factory Booking.fromJson(
    Map<String, dynamic> json,
  ) {
    return Booking(
      id: json['id'] ?? '',
      customerId: json['customerId'] ?? '',
      workerId: json['workerId'] ?? '',
      workerName: json['workerName'] ?? '',
      bookingDate: DateTime.parse(
        json['bookingDate'],
      ),
      location: json['location'] ?? '',
      notes: json['notes'] ?? '',
      status: json['status'] ?? 'pending',
      amount:
          (json['amount'] ?? 0).toDouble(),
      createdAt: DateTime.parse(
        json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'workerId': workerId,
      'workerName': workerName,
      'bookingDate':
          bookingDate.toIso8601String(),
      'location': location,
      'notes': notes,
      'status': status,
      'amount': amount,
      'createdAt':
          createdAt.toIso8601String(),
    };
  }

  Booking copyWith({
    String? id,
    String? customerId,
    String? workerId,
    String? workerName,
    DateTime? bookingDate,
    String? location,
    String? notes,
    String? status,
    double? amount,
    DateTime? createdAt,
  }) {
    return Booking(
      id: id ?? this.id,
      customerId:
          customerId ?? this.customerId,
      workerId: workerId ?? this.workerId,
      workerName:
          workerName ?? this.workerName,
      bookingDate:
          bookingDate ?? this.bookingDate,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      amount: amount ?? this.amount,
      createdAt:
          createdAt ?? this.createdAt,
    );
  }
}