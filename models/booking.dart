import 'package:cloud_firestore/cloud_firestore.dart';

/// One document per booking at /bookings/{bookingId}.
/// Distinct from JobPost: a JobPost is an open request any worker can
/// quote on; a Booking is a direct request to one specific worker for
/// a specific date/time (the flow in booking_request_screen.dart).
class Booking {
  final String id;
  final String clientId;
  final String clientName;
  final String workerId;
  final String workerName;
  final DateTime date;
  final String time; // formatted, e.g. "09:00 AM"
  final String? notes;
  final String status; // pending, accepted, inProgress, completed, cancelled
  final DateTime createdAt;

  Booking({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.workerId,
    required this.workerName,
    required this.date,
    required this.time,
    this.notes,
    this.status = "pending",
    required this.createdAt,
  });

  factory Booking.fromMap(String id, Map<String, dynamic> map) {
    return Booking(
      id: id,
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? '',
      workerId: map['workerId'] ?? '',
      workerName: map['workerName'] ?? '',
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      time: map['time'] ?? '',
      notes: map['notes'],
      status: map['status'] ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientId': clientId,
      'clientName': clientName,
      'workerId': workerId,
      'workerName': workerName,
      'date': Timestamp.fromDate(date),
      'time': time,
      'notes': notes,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
