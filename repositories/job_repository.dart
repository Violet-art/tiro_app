import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/job.dart';

class JobRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('jobs');

  /// Generates an id up front so a photo can be uploaded to a stable
  /// Storage path before the Firestore doc is written.
  String newJobId() => _col.doc().id;

  Future<void> createJob(JobPost job) {
    return _col.doc(job.id).set(job.toMap());
  }

  /// All jobs with status "Pending" — what workers see as new requests.
  Stream<List<JobPost>> watchPendingJobs() {
    return _col
        .where('status', isEqualTo: 'Pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => JobPost.fromMap(d.id, d.data())).toList());
  }

  /// All jobs posted by a specific client, any status.
  Stream<List<JobPost>> watchJobsForClient(String clientId) {
    return _col
        .where('clientId', isEqualTo: clientId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => JobPost.fromMap(d.id, d.data())).toList());
  }

  /// All jobs currently assigned to a specific worker, any status.
  Stream<List<JobPost>> watchJobsForWorker(String workerId) {
    return _col
        .where('assignedWorkerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => JobPost.fromMap(d.id, d.data())).toList());
  }

  Future<void> updateStatus(String jobId, String status) {
    return _col.doc(jobId).update({'status': status});
  }

  Future<void> assignWorker(String jobId, String workerId, String workerName) {
    return _col.doc(jobId).update({
      'assignedWorkerId': workerId,
      'assignedWorkerName': workerName,
      'status': 'Accepted',
    });
  }

  Future<void> deleteJob(String jobId) {
    return _col.doc(jobId).delete();
  }

  // ---- Quotes subcollection: /jobs/{jobId}/quotes/{quoteId} ----

  CollectionReference<Map<String, dynamic>> _quotesCol(String jobId) =>
      _col.doc(jobId).collection('quotes');

  Future<void> addQuote(String jobId, Quote quote) {
    return _quotesCol(jobId).doc(quote.id).set(quote.toMap());
  }

  Stream<List<Quote>> watchQuotes(String jobId) {
    return _quotesCol(jobId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Quote.fromMap(d.id, d.data())).toList());
  }

  String newQuoteId(String jobId) => _quotesCol(jobId).doc().id;
}
