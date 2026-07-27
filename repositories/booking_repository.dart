import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/booking.dart';

class BookingRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('bookings');

  String newBookingId() => _col.doc().id;

  Future<void> createBooking(Booking booking) {
    return _col.doc(booking.id).set(booking.toMap());
  }

  Stream<List<Booking>> watchBookingsForClient(String clientId) {
    return _col
        .where('clientId', isEqualTo: clientId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Booking.fromMap(d.id, d.data())).toList());
  }

  Stream<List<Booking>> watchBookingsForWorker(String workerId) {
    return _col
        .where('workerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Booking.fromMap(d.id, d.data())).toList());
  }

  Future<void> updateStatus(String bookingId, String status) {
    return _col.doc(bookingId).update({'status': status});
  }

  Future<void> cancelBooking(String bookingId) {
    return _col.doc(bookingId).update({'status': 'cancelled'});
  }
}
