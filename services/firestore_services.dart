import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import '../utils/category_data.dart';

enum NotificationAudience {
  client,
  worker,
}

/// Central place for all Firestore reads/writes, and now all Storage
/// uploads too. Every attachment type (profile photo, portfolio photo,
/// verification document, chat image, chat video/file, quote photo)
/// uploads its bytes to Firebase Storage and stores only the resulting
/// download URL on the Firestore document — nothing is stored inline as
/// base64 anymore, so there's no per-document size ceiling to worry
/// about and every upload path shares one consistent mechanism.
///
/// ACTIVITY / AUDIT LOG: every state-changing action a user takes
/// (posting a job, quoting, accepting/declining, completing a job,
/// booking, reviewing, verification submit/approve/reject, suspension,
/// role switches, signup) writes a row to the top-level `activity_logs`
/// collection via [logActivity]. This powers the admin dashboard's live
/// feed ([watchActivityLogs]) and per-user history
/// ([watchActivityLogsForUser]). Logging failures are swallowed inside
/// [logActivity] on purpose — an audit-log write must never be the
/// reason a real user-facing action fails.
///
/// NOTE ON NOTIFICATION COVERAGE: this file fires notifications for
/// every event that is fully driven by *this app's own actions*
/// (posting jobs, quoting, accepting/declining, chatting, booking
/// lifecycle, reviews, verification). A few categories from the full
/// notification taxonomy can't live here because they aren't triggered
/// by a user action inside the Dart app at all:
///   - Reminders ("job starts in 1 hour", "expires soon") need a
///     time-based trigger — a Cloud Function with a scheduled/cron job,
///     since nothing in the client is running when nobody has the app open.
///   - Promotions & most System notifications are admin/ops broadcasts —
///     best sent from a Cloud Function or admin tool, not per-user calls.
///   - Payment notifications (success/failed/refund/withdrawal/earnings/
///     invoice) depend on whatever payment processor you integrate
///     (Stripe/PayFast/etc.) — hook `addNotification` into that
///     integration's webhook/callback once it exists.
///   - Some Account notifications (email verified, password changed,
///     new device login) are native Firebase Auth events — wire those
///     from the Auth screens/listeners, not from here.
class FirestoreService {
  FirestoreService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Shared size cap for every attachment (profile photo, portfolio
  /// photo, verification doc, booking photo, chat image). Enforced
  /// client-side before upload starts so a huge pick fails fast with a
  /// clear message rather than stalling on a slow upload.
  static const int maxPhotoBytes = 5 * 1024 * 1024; // 5MB

  /// Returns the currently signed-in user's uid, or 'guest' if no auth
  /// is wired up yet (so the app still works while you finish Auth).
  static String get currentUid => FirebaseAuth.instance.currentUser?.uid ?? 'guest';

  /// Shared helper: uploads [file]'s bytes to [path] in Storage and
  /// returns the download URL. Every attachment upload method in this
  /// file routes through here so the size check, content-type, and
  /// error surface are all consistent in one place.
  static Future<String> _uploadToStorage({
    required String path,
    required XFile file,
    String contentType = 'image/jpeg',
  }) async {
    final bytes = await file.readAsBytes();
    if (bytes.length > maxPhotoBytes) {
      throw AttachmentTooLargeException(bytes.length, maxPhotoBytes);
    }
    final ref = _storage.ref().child(path);
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return await ref.getDownloadURL();
  }

  // ---------------------------------------------------------------------
  // ACTIVITY / AUDIT LOG
  // ---------------------------------------------------------------------

  static Future<void> logActivity({
    required String action,
    String? uid,
    String? targetType,
    String? targetId,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await _db.collection('activity_logs').add({
        'action': action,
        'uid': uid,
        'targetType': targetType,
        'targetId': targetId,
        'metadata': metadata ?? const {},
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Swallowed intentionally — see class doc comment.
    }
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchActivityLogs({int limit = 100}) {
    return _db.collection('activity_logs').orderBy('createdAt', descending: true).limit(limit).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchActivityLogsForUser(String uid, {int limit = 50}) {
    return _db
        .collection('activity_logs')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  // ---------------------------------------------------------------------
  // USERS
  // ---------------------------------------------------------------------

  /// Uploads [file] to Storage at `profile_photos/{uid}/avatar.jpg`
  /// (fixed filename, so re-uploading overwrites the old photo instead
  /// of leaving orphaned files behind) and saves the resulting download
  /// URL on the user's profile doc as `profileImage`.
  static Future<void> updateProfileImageFromFile({
    required String uid,
    required XFile file,
  }) async {
    final url = await _uploadToStorage(
      path: 'profile_photos/$uid/avatar.jpg',
      file: file,
    );

    await _db.collection('users').doc(uid).set({
      'profileImage': url,
    }, SetOptions(merge: true));
  }

  static Future<Map<String, dynamic>?> getUserData(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchUser(String uid) {
    return _db.collection('users').doc(uid).snapshots();
  }

  static Future<Map<String, dynamic>?> getUserByPhone(String phone) async {
    final query = await _db.collection('users').where('phone', isEqualTo: phone).limit(1).get();
    if (query.docs.isEmpty) return null;
    return {'uid': query.docs.first.id, ...query.docs.first.data()};
  }

  static Future<bool> isUserAdmin(String uid) async {
    if (uid == 'guest') return false;
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data()?['isAdmin'] == true;
  }

  static Future<void> updateUserRole(String uid, String role) async {
    await _db.collection('users').doc(uid).update({
      'role': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    unawaited(addNotification(
      uid: uid,
      title: 'Mode Switched',
      message: 'You have successfully switched to $role mode.',
      type: 'account_update',
      targetAudience: role == 'client' ? NotificationAudience.client : NotificationAudience.worker,
    ));

    unawaited(logActivity(
      action: 'role_switched',
      uid: uid,
      targetType: 'user',
      targetId: uid,
      metadata: {'role': role},
    ));
  }

  static Future<void> setPresence(String uid, bool isOnline) async {
    if (uid == 'guest') return;
    await _db.collection('users').doc(uid).set({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchUserPresence(String uid) {
    return _db.collection('users').doc(uid).snapshots();
  }

  /// Uploads a chat attachment (image, video, or general file) to
  /// Storage under `chat_media/{chatId}/...` and returns its download
  /// URL. Every chat attachment — including plain images, which used to
  /// be stored inline as base64 — now goes through this one path, so
  /// there's a single mechanism and a single Storage rule to reason
  /// about for the whole chat feature.
  static Future<String> uploadChatAttachment({
    required String chatId,
    required XFile file,
  }) async {
    final ext = file.name.contains('.') ? file.name.split('.').last : 'dat';
    final ref = _storage.ref().child('chat_media/$chatId/${DateTime.now().millisecondsSinceEpoch}.$ext');
    final bytes = await file.readAsBytes();
    await ref.putData(bytes);
    return await ref.getDownloadURL();
  }

  static Future<void> updateClientProfileDetails({
    required String uid,
    String? fullName,
    String? phone,
    String? location,
    String? nationality,
  }) async {
    await _db.collection('users').doc(uid).set({
      if (fullName != null && fullName.trim().isNotEmpty) 'fullName': fullName.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (location != null) 'location': location,
      if (nationality != null) 'nationality': nationality,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> updateWorkerProfileDetails({
    required String uid,
    String? phone,
    String? category,
    String? profession,
    String? bio,
    String? location,
    String? nationality,
    List<String>? skills,
    int? experienceYears,
  }) async {
    await _db.collection('users').doc(uid).set({
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (category != null) 'category': category,
      if (profession != null) 'profession': profession,
      if (bio != null) 'bio': bio,
      if (location != null) 'location': location,
      if (nationality != null) 'nationality': nationality,
      if (skills != null) 'skills': skills,
      if (experienceYears != null) 'experienceYears': experienceYears,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> createOrUpdateUserProfile({
    required String uid,
    required String fullName,
    required String email,
    String? phone,
    String role = 'client',
    String? profession,
    List<String>? skills,
    String? category,
    String? location,
    String? nationality,
  }) async {
    final existing = await _db.collection('users').doc(uid).get();
    final isNewUser = !existing.exists;

    await _db.collection('users').doc(uid).set({
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'role': role,
      if (profession != null) 'profession': profession,
      if (skills != null) 'skills': skills,
      if (category != null) 'category': category,
      if (location != null) 'location': location,
      if (nationality != null) 'nationality': nationality,
      'isVerified': false,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (isNewUser) {
      unawaited(addNotification(
        uid: uid,
        title: 'Welcome to Tiro!',
        message: 'Hi $fullName, your account is ready. ${role == 'worker' ? 'Browse jobs near you to get started.' : 'Post your first job to get quotes from workers.'}',
        type: 'welcome',
        targetAudience: role == 'client' ? NotificationAudience.client : NotificationAudience.worker,
      ));

      unawaited(logActivity(
        action: 'user_registered',
        uid: uid,
        targetType: 'user',
        targetId: uid,
        metadata: {'fullName': fullName, 'role': role},
      ));
    }
  }

  // ---------------------------------------------------------------------
  // PORTFOLIO PHOTOS  (worker's uploaded work photos, shown on their
  // public profile so clients can see past work before booking)
  //
  // Each photo uploads to Storage under
  // portfolio_photos/{uid}/{photoId}.jpg, with a matching Firestore doc
  // under users/{uid}/portfolio_photos/{photoId} holding the download
  // URL — the doc id is generated first so the Storage filename and the
  // Firestore doc id always match, which makes deletion (removing both
  // the file and its record) a single clean lookup.
  // ---------------------------------------------------------------------

  static Future<String> addPortfolioPhoto({
    required String uid,
    required XFile file,
  }) async {
    final docRef = _db.collection('users').doc(uid).collection('portfolio_photos').doc();

    final url = await _uploadToStorage(
      path: 'portfolio_photos/$uid/${docRef.id}.jpg',
      file: file,
    );

    await docRef.set({
      'imageUrl': url,
      'uploadedAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  /// Deletes a single portfolio photo by its doc id — removes both the
  /// Storage file and the Firestore record. The Storage delete is best
  /// effort: if the file's already gone (or was never uploaded, e.g.
  /// leftover pre-migration base64-only doc), we still remove the
  /// Firestore doc so the UI doesn't keep showing a dead entry.
  static Future<void> removePortfolioPhoto({
    required String uid,
    required String photoId,
  }) async {
    try {
      await _storage.ref().child('portfolio_photos/$uid/$photoId.jpg').delete();
    } catch (_) {
      // Already gone, or never existed — fall through to the Firestore delete.
    }
    await _db.collection('users').doc(uid).collection('portfolio_photos').doc(photoId).delete();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchPortfolioPhotos(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('portfolio_photos')
        .orderBy('uploadedAt', descending: true)
        .snapshots();
  }

  static Future<Map<String, dynamic>?> getWorkerProfile(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data();
  }

  // ---------------------------------------------------------------------
  // JOBS  (client posts a job)
  // ---------------------------------------------------------------------

  // Default listing lifetime when the client doesn't pick one explicitly.
  // Urgent jobs need workers to see them fast or not at all, so they get
  // a short window; standard jobs stay open long enough for a few quotes
  // to come in without cluttering the feed indefinitely.
  static const Duration _urgentJobLifetime = Duration(hours: 48);
  static const Duration _standardJobLifetime = Duration(days: 7);

  static Future<String> createJob({
    required String clientId,
    required String title,
    required String description,
    required String location,
    required bool isUrgent,
    String status = 'Open',
    String? category,
    double? latitude,
    double? longitude,
    double? budget,
    DateTime? expiresAt,
  }) async {
    final effectiveExpiry = expiresAt ?? DateTime.now().add(isUrgent ? _urgentJobLifetime : _standardJobLifetime);

    final doc = await _db.collection('jobs').add({
      'clientId': clientId,
      'title': title,
      'description': description,
      'location': location,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (budget != null) 'budget': budget,
      'isUrgent': isUrgent,
      'status': status,
      if (category != null && category.isNotEmpty) 'category': category,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(effectiveExpiry),
    });

    unawaited(_notifyWorkersByCategory(
      title: isUrgent ? '🔴 Urgent Job Posted' : 'New Job Available',
      message: title,
      type: isUrgent ? 'urgent_job' : 'new_job_available',
      category: category,
      data: {'jobId': doc.id, 'category': category},
    ));

    unawaited(addNotification(
      uid: clientId,
      title: 'Job Posted Successfully',
      message: 'Your job "$title" is now live. Workers will be able to quote.',
      type: 'job_posted',
      targetAudience: NotificationAudience.client,
      data: {'jobId': doc.id},
    ));

    unawaited(logActivity(
      action: 'job_posted',
      uid: clientId,
      targetType: 'job',
      targetId: doc.id,
      metadata: {'jobTitle': title, 'isUrgent': isUrgent, 'category': category},
    ));

    return doc.id;
  }

  static Future<void> updateJobStatus(String jobId, String status) async {
    await _db.collection('jobs').doc(jobId).update({'status': status});
  }

  /// Lets a client remove one of their own postings from their dashboard.
  /// This is a hard delete of the job doc itself — intended for jobs that
  /// haven't been accepted yet (still 'Open'/'Pending'), where "remove"
  /// really means "take this off the marketplace, no one has started it".
  /// Distinct from [hideJobForWorker] below, which only hides a card for
  /// one worker and leaves the job untouched for everyone else.
  /// NOTE: this does not cascade-delete any `quotes` docs that reference
  /// this jobId — they're orphaned rather than cleaned up. Fine for now
  /// since quotes are only ever looked up by jobId (an orphaned quote is
  /// simply never queried again), but worth a Cloud Function sweep later
  /// if that collection needs to stay tidy.
  static Future<void> deleteJob(String jobId) async {
    await _db.collection('jobs').doc(jobId).delete();

    unawaited(logActivity(
      action: 'job_removed',
      uid: currentUid,
      targetType: 'job',
      targetId: jobId,
    ));
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchJobsForClient(String clientId) {
    return _db
        .collection('jobs')
        .where('clientId', isEqualTo: clientId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Live list of every open job on the platform, newest first — the
  /// general "browse jobs" feed a worker sees before applying. Distinct
  /// from [watchJobsForWorker], which only returns jobs already assigned
  /// to that worker. Distance sorting/filtering by the worker's current
  /// location happens client-side on top of this stream (see
  /// GeoUtils.distanceKm) rather than as a Firestore query, since
  /// Firestore has no native radius query and job volumes here don't
  /// yet justify a geohash-indexed field.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchOpenJobs() {
    return _db
        .collection('jobs')
        .where('status', isEqualTo: 'Open')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchJobsForWorker(String workerId) {
    return _db
        .collection('jobs')
        .where('assignedWorkerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Removes a job card from one worker's own feed, without touching the
  /// job document itself — other workers still see it, and it still
  /// counts toward the client's applicant pool. This is the "remove
  /// from my screen" action on a job card, distinct from [declineJob]
  /// (which is only meaningful once a worker has actually been assigned
  /// the job). Stored per-worker so it persists across app restarts
  /// instead of just hiding the card for the current session.
  static Future<void> hideJobForWorker(String workerId, String jobId) async {
    await _db.collection('users').doc(workerId).collection('hiddenJobs').doc(jobId).set({
      'hiddenAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> unhideJobForWorker(String workerId, String jobId) async {
    await _db.collection('users').doc(workerId).collection('hiddenJobs').doc(jobId).delete();
  }

  /// Live set of job ids this worker has dismissed from their feed, used
  /// to filter [watchOpenJobs] client-side so hidden cards don't
  /// reappear on the next refresh or app open.
  static Stream<Set<String>> watchHiddenJobIds(String workerId) {
    return _db.collection('users').doc(workerId).collection('hiddenJobs').snapshots().map(
          (snap) => snap.docs.map((d) => d.id).toSet(),
        );
  }

  static Future<void> declineJob(String jobId) async {
    final jobDoc = await _db.collection('jobs').doc(jobId).get();
    final clientId = jobDoc.data()?['clientId'] as String?;
    final jobTitle = jobDoc.data()?['title'] as String? ?? 'your job';
    final workerId = jobDoc.data()?['assignedWorkerId'] as String?;

    await _db.collection('jobs').doc(jobId).update({
      'status': 'Open',
      'assignedWorkerId': FieldValue.delete(),
    });

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Worker Declined',
        message: 'A worker declined "$jobTitle". Your job is open again for other workers.',
        type: 'offer_declined',
        targetAudience: NotificationAudience.client,
        data: {'jobId': jobId},
      ));
    }

    unawaited(logActivity(
      action: 'job_declined',
      uid: workerId,
      targetType: 'job',
      targetId: jobId,
      metadata: {'jobTitle': jobTitle},
    ));
  }

  static Future<void> markJobInProgress(String jobId) async {
    await _db.collection('jobs').doc(jobId).update({'status': 'In Progress'});

    final jobDoc = await _db.collection('jobs').doc(jobId).get();
    final clientId = jobDoc.data()?['clientId'] as String?;
    final workerId = jobDoc.data()?['assignedWorkerId'] as String?;
    final jobTitle = jobDoc.data()?['title'] as String? ?? 'Your job';
    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Job Started',
        message: '"$jobTitle" has started.',
        type: 'job_started',
        targetAudience: NotificationAudience.client,
        data: {'jobId': jobId},
      ));
    }

    unawaited(logActivity(
      action: 'job_started',
      uid: workerId,
      targetType: 'job',
      targetId: jobId,
      metadata: {'jobTitle': jobTitle},
    ));
  }

  static Future<void> markJobCompleted(String jobId, {double? finalPrice}) async {
    await _db.collection('jobs').doc(jobId).update({
      'status': 'Completed',
      if (finalPrice != null) 'finalPrice': finalPrice,
      'completedAt': FieldValue.serverTimestamp(),
    });

    final jobDoc = await _db.collection('jobs').doc(jobId).get();
    final data = jobDoc.data();
    final clientId = data?['clientId'] as String?;
    final workerId = data?['assignedWorkerId'] as String?;
    final jobTitle = data?['title'] as String? ?? 'Your job';

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Job Completed',
        message: '"$jobTitle" was marked as completed.',
        type: 'job_completed',
        targetAudience: NotificationAudience.client,
        data: {'jobId': jobId},
      ));
      unawaited(addNotification(
        uid: clientId,
        title: 'Rate Your Worker',
        message: 'How did it go? Leave a rating for the worker who completed "$jobTitle".',
        type: 'rate_worker_prompt',
        targetAudience: NotificationAudience.client,
        data: {'jobId': jobId, 'workerId': workerId, 'ratingTarget': 'worker'},
      ));
    }

    if (workerId != null) {
      if (finalPrice != null) {
        await _db.collection('users').doc(workerId).set({
          'totalEarnings': FieldValue.increment(finalPrice),
          'completedJobsCount': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }
      unawaited(addNotification(
        uid: workerId,
        title: 'Payment Received',
        message: finalPrice != null
            ? 'You earned BWP ${finalPrice.toStringAsFixed(0)} for "$jobTitle"'
            : 'A job is marked completed. Payment will reflect in your earnings shortly.',
        type: 'earnings_update',
        targetAudience: NotificationAudience.worker,
        data: {'jobId': jobId, 'ratingTarget': 'client'},
      ));
    }

    unawaited(logActivity(
      action: 'job_completed',
      uid: workerId,
      targetType: 'job',
      targetId: jobId,
      metadata: {'jobTitle': jobTitle, 'finalPrice': finalPrice, 'clientId': clientId},
    ));
  }

  // ---------------------------------------------------------------------
  // QUOTES  (worker applies for a job)
  // ---------------------------------------------------------------------

  static Future<void> submitQuote({
    required String jobId,
    required String workerId,
    required double price,
    String message = '',
    String? estimatedTime,
    bool materialsIncluded = false,
    List<String> photoUrls = const [],
  }) async {
    final workerDoc = await _db.collection('users').doc(workerId).get();
    final workerData = workerDoc.data();

    final jobDoc = await _db.collection('jobs').doc(jobId).get();
    final clientId = jobDoc.data()?['clientId'] as String?;
    final jobTitle = jobDoc.data()?['title'] as String? ?? 'your job';

    final quoteDoc = await _db.collection('quotes').add({
      'jobId': jobId,
      'jobTitle': jobTitle,
      'clientId': clientId,
      'workerId': workerId,
      'workerName': workerData?['fullName'] ?? 'Worker',
      'workerRating': workerData?['avgRating'] ?? 0,
      'price': price,
      'message': message,
      'estimatedTime': estimatedTime ?? '',
      'materialsIncluded': materialsIncluded,
      'photoUrls': photoUrls,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'New Application',
        message: 'A worker applied for "$jobTitle". Check their quote.',
        type: 'new_application',
        targetAudience: NotificationAudience.client,
        data: {'jobId': jobId, 'quoteId': quoteDoc.id},
      ));
    }

    unawaited(logActivity(
      action: 'quote_submitted',
      uid: workerId,
      targetType: 'quote',
      targetId: quoteDoc.id,
      metadata: {'jobId': jobId, 'jobTitle': jobTitle, 'price': price, 'workerName': workerData?['fullName']},
    ));
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchQuotesForJob(String jobId) {
    return _db
        .collection('quotes')
        .where('jobId', isEqualTo: jobId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchMyQuotes(String workerId) {
    return _db
        .collection('quotes')
        .where('workerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Future<void> declineQuote({required String quoteId, required String jobId}) async {
    final quoteDoc = await _db.collection('quotes').doc(quoteId).get();
    final data = quoteDoc.data();
    await _db.collection('quotes').doc(quoteId).update({'status': 'declined'});

    final workerId = data?['workerId'] as String?;
    final jobTitle = data?['jobTitle'] as String? ?? 'a job';
    if (workerId != null) {
      unawaited(addNotification(
        uid: workerId,
        title: 'Application Not Selected',
        message: 'The client declined your quote for "$jobTitle".',
        type: 'application_rejected',
        targetAudience: NotificationAudience.worker,
        data: {'jobId': jobId},
      ));
    }

    unawaited(logActivity(
      action: 'quote_declined',
      uid: data?['clientId'] as String?,
      targetType: 'quote',
      targetId: quoteId,
      metadata: {'jobId': jobId, 'jobTitle': jobTitle, 'workerId': workerId},
    ));
  }

  /// Uploads a work-sample photo attached to a quote and returns its
  /// download URL. Call this for each picked photo before [submitQuote],
  /// then pass the collected URLs in.
  static Future<String> uploadQuotePhoto({
    required String workerId,
    required XFile file,
    required int index,
  }) async {
    return _uploadToStorage(
      path: 'quote_photos/$workerId/${DateTime.now().millisecondsSinceEpoch}_$index.jpg',
      file: file,
    );
  }

  static Future<void> acceptQuote({
    required String jobId,
    required String quoteId,
    required String workerId,
  }) async {
    final batch = _db.batch();

    final otherQuotes = await _db.collection('quotes').where('jobId', isEqualTo: jobId).get();
    for (final doc in otherQuotes.docs) {
      batch.update(doc.reference, {'status': doc.id == quoteId ? 'accepted' : 'declined'});
    }

    // The accepted quote's price previously lived only on the `quotes`
    // doc and was never copied anywhere else. That meant by the time the
    // job was later marked completed, there was no price left to record
    // as earnings — markJobCompleted was always called with
    // finalPrice: null, so a worker's totalEarnings/completedJobsCount
    // silently never moved even though the job showed as Completed.
    // Persisting it here as `agreedPrice` lets the job carry its own
    // price forward instead of depending on the quotes collection still
    // being reachable/consistent later.
    QueryDocumentSnapshot<Map<String, dynamic>>? acceptedQuoteDoc;
    for (final d in otherQuotes.docs) {
      if (d.id == quoteId) {
        acceptedQuoteDoc = d;
        break;
      }
    }
    final agreedPrice = (acceptedQuoteDoc?.data()['price'] as num?)?.toDouble();

    batch.update(_db.collection('jobs').doc(jobId), {
      'status': 'Scheduled',
      'assignedWorkerId': workerId,
      if (agreedPrice != null) 'agreedPrice': agreedPrice,
    });

    await batch.commit();

    final jobDoc = await _db.collection('jobs').doc(jobId).get();
    final jobTitle = jobDoc.data()?['title'] as String? ?? 'a job';
    final clientId = jobDoc.data()?['clientId'] as String?;
    String? clientName;
    if (clientId != null) {
      final clientDoc = await _db.collection('users').doc(clientId).get();
      clientName = clientDoc.data()?['fullName'] as String?;
    }

    unawaited(addNotification(
      uid: workerId,
      title: 'Application Accepted',
      message: 'Your application for "$jobTitle" was accepted! You can now message the client.',
      type: 'application_accepted',
      targetAudience: NotificationAudience.worker,
      data: {'jobId': jobId, 'clientId': clientId, 'clientName': clientName},
    ));

    for (final doc in otherQuotes.docs) {
      if (doc.id == quoteId) continue;
      final losingWorkerId = doc.data()['workerId'] as String?;
      if (losingWorkerId == null) continue;
      unawaited(addNotification(
        uid: losingWorkerId,
        title: 'Application Not Selected',
        message: 'The client chose another worker for "$jobTitle".',
        type: 'application_rejected',
        targetAudience: NotificationAudience.worker,
        data: {'jobId': jobId},
      ));
    }

    unawaited(logActivity(
      action: 'quote_accepted',
      uid: clientId,
      targetType: 'job',
      targetId: jobId,
      metadata: {'jobTitle': jobTitle, 'workerId': workerId, 'quoteId': quoteId},
    ));
  }

  // ---------------------------------------------------------------------
  // BOOKINGS  (client books a specific worker directly, outside the
  // job-posting/quote flow)
  // ---------------------------------------------------------------------

  // On-demand bookings ("I need someone now") only give a worker this
  // long to accept or decline before the request auto-expires and the
  // client is told to try someone else. Scheduled bookings (a specific
  // future date/time) aren't time-pressured the same way, so they don't
  // carry a response deadline.
  static const Duration onDemandResponseWindow = Duration(minutes: 30);

  /// Every status change to a booking gets appended here, under the
  /// booking itself (`bookings/{id}/history/{auto}`) — distinct from the
  /// general `activity_logs` collection, which is a flat cross-entity
  /// feed not meant for reconstructing one booking's timeline. This is
  /// what actually answers "what happened to this booking, in order",
  /// which activity_logs can only do with a filtered, unindexed scan.
  static Future<void> _logBookingTransition({
    required String bookingId,
    required String toStatus,
    String? fromStatus,
    String? actorUid,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await _db.collection('bookings').doc(bookingId).collection('history').add({
        'toStatus': toStatus,
        'fromStatus': fromStatus,
        'actorUid': actorUid,
        'metadata': metadata ?? const {},
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Swallowed intentionally, same as logActivity — a missing history
      // entry shouldn't block the actual status change from going through.
    }
  }

  /// Ordered transition history for one booking, oldest first, for a
  /// "booking activity" / audit view.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchBookingHistory(String bookingId) {
    return _db.collection('bookings').doc(bookingId).collection('history').orderBy('at', descending: false).snapshots();
  }

  static Future<String> createBooking({
    required String clientId,
    required String? workerId,
    required String workerName,
    required DateTime date,
    required String time,
    required bool isUrgent,
    // true = "book now", a same-day request the worker needs to act on
    // fast (see onDemandResponseWindow); false = a specific future
    // date/time the client picked, with no hard response deadline.
    bool isOnDemand = false,
    String notes = '',
  }) async {
    final clientDoc = await _db.collection('users').doc(clientId).get();
    final clientName = clientDoc.data()?['fullName'] as String? ?? 'Client';
    final respondBy = isOnDemand ? DateTime.now().add(onDemandResponseWindow) : null;

    final doc = await _db.collection('bookings').add({
      'clientId': clientId,
      'clientName': clientName,
      'workerId': workerId,
      'workerName': workerName,
      'date': date,
      'time': time,
      'isUrgent': isUrgent,
      'bookingType': isOnDemand ? 'onDemand' : 'scheduled',
      if (respondBy != null) 'respondBy': Timestamp.fromDate(respondBy),
      'notes': notes,
      'status': 'Open',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (workerId != null) {
      unawaited(addNotification(
        uid: workerId,
        title: isOnDemand ? '🔴 Booking Request — respond within 30 min' : (isUrgent ? '🔴 Urgent Booking Request' : 'New Booking Request'),
        message: notes.trim().isNotEmpty ? notes.trim() : 'A client wants to book you.',
        type: 'booking',
        targetAudience: NotificationAudience.worker,
        data: {'bookingId': doc.id},
      ));
    }

    unawaited(addNotification(
      uid: clientId,
      title: 'Booking Request Sent',
      message: 'Your booking request with $workerName has been sent.',
      type: 'booking',
      targetAudience: NotificationAudience.client,
      data: {'bookingId': doc.id},
    ));

    unawaited(logActivity(
      action: 'booking_created',
      uid: clientId,
      targetType: 'booking',
      targetId: doc.id,
      metadata: {'workerId': workerId, 'workerName': workerName, 'isUrgent': isUrgent, 'isOnDemand': isOnDemand},
    ));
    unawaited(_logBookingTransition(bookingId: doc.id, toStatus: 'Open', actorUid: clientId, metadata: {'isOnDemand': isOnDemand}));

    return doc.id;
  }

  /// Uploads a photo attached to a booking (e.g. "here's the issue" or
  /// "here's proof of completed work") to Storage under
  /// `booking_photos/{bookingId}/...` and returns its download URL. Call
  /// this for each picked photo, then append the URL onto the booking's
  /// `photoUrls` array field.
  static Future<String> uploadBookingPhoto({
    required String bookingId,
    required XFile file,
    required int index,
  }) async {
    return _uploadToStorage(
      path: 'booking_photos/$bookingId/${DateTime.now().millisecondsSinceEpoch}_$index.jpg',
      file: file,
    );
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchBookingsForWorker(String workerId) {
    return _db
        .collection('bookings')
        .where('workerId', isEqualTo: workerId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchBookingsForClient(String clientId) {
    return _db
        .collection('bookings')
        .where('clientId', isEqualTo: clientId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Pure, synchronous check — no Firestore read — so UI code can decide
  /// whether to render a booking as "expired" the instant it streams in,
  /// without waiting on a round trip. Pass the raw doc data straight from
  /// a snapshot.
  static bool isBookingResponseExpired(Map<String, dynamic> data) {
    if (data['bookingType'] != 'onDemand') return false;
    if (data['status'] != 'Open') return false;
    final respondBy = (data['respondBy'] as Timestamp?)?.toDate();
    if (respondBy == null) return false;
    return DateTime.now().isAfter(respondBy);
  }

  /// Called (fire-and-forget) once a screen notices an on-demand booking
  /// past its response window and still sitting Open — there's no
  /// scheduled backend job to do this centrally, so it's enforced
  /// lazily, the same pattern used for job-posting expiry: whoever reads
  /// it next is the one that flips it. Safe to call more than once for
  /// the same booking; the second call is a no-op status-wise.
  static Future<void> expireStaleBooking(String bookingId) async {
    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    if (data == null || !isBookingResponseExpired(data)) return;

    await _db.collection('bookings').doc(bookingId).update({'status': 'Expired'});

    final clientId = data['clientId'] as String?;
    final workerName = data['workerName'] as String? ?? 'The worker';
    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'No Response In Time',
        message: '$workerName didn\'t respond within 30 minutes. Try booking someone else.',
        type: 'offer_declined',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(action: 'booking_expired', targetType: 'booking', targetId: bookingId, metadata: {'clientId': clientId}));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: 'Expired', fromStatus: 'Open', metadata: {'reason': 'no_response_30min'}));
  }

  static Future<void> updateBookingStatus(String bookingId, String status) async {
    await _db.collection('bookings').doc(bookingId).update({'status': status});

    unawaited(logActivity(
      action: 'booking_status_updated',
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'status': status},
    ));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: status));
  }

  static Future<void> acceptBooking(String bookingId) async {
    await _db.collection('bookings').doc(bookingId).update({'status': 'Scheduled'});

    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final clientId = data?['clientId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'The worker';

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Booking Confirmed',
        message: '$workerName accepted your booking request.',
        type: 'booking',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(
      action: 'booking_accepted',
      uid: data?['workerId'] as String?,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'clientId': clientId},
    ));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: 'Scheduled', fromStatus: 'Open', actorUid: data?['workerId'] as String?));
  }

  static Future<void> declineBooking(String bookingId) async {
    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final clientId = data?['clientId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'The worker';

    await _db.collection('bookings').doc(bookingId).update({'status': 'Closed'});

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Booking Declined',
        message: '$workerName declined your booking request. Try another worker.',
        type: 'offer_declined',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(
      action: 'booking_declined',
      uid: data?['workerId'] as String?,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'clientId': clientId},
    ));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: 'Closed', fromStatus: data?['status'] as String?, actorUid: data?['workerId'] as String?));
  }

  /// Either party can cancel — a client backing out of a request they
  /// sent, or a worker pulling out of one they'd already accepted.
  /// `cancelledBy` records who, since "Cancelled" alone doesn't say that,
  /// and the other party's notification wording depends on it.
  static Future<void> cancelBooking({
    required String bookingId,
    required String cancelledBy, // 'client' or 'worker'
    String? reason,
  }) async {
    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final fromStatus = data?['status'] as String?;
    final clientId = data?['clientId'] as String?;
    final workerId = data?['workerId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'The worker';
    final clientName = data?['clientName'] as String? ?? 'The client';

    await _db.collection('bookings').doc(bookingId).update({
      'status': 'Cancelled',
      'cancelledBy': cancelledBy,
      if (reason != null && reason.trim().isNotEmpty) 'cancellationReason': reason.trim(),
      'cancelledAt': FieldValue.serverTimestamp(),
    });

    final notifyUid = cancelledBy == 'client' ? workerId : clientId;
    final actorName = cancelledBy == 'client' ? clientName : workerName;
    if (notifyUid != null) {
      unawaited(addNotification(
        uid: notifyUid,
        title: 'Booking Cancelled',
        message: reason != null && reason.trim().isNotEmpty ? '$actorName cancelled the booking: ${reason.trim()}' : '$actorName cancelled the booking.',
        type: 'booking',
        targetAudience: cancelledBy == 'client' ? NotificationAudience.worker : NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(
      action: 'booking_cancelled',
      uid: FirebaseAuth.instance.currentUser?.uid,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'cancelledBy': cancelledBy, 'reason': reason},
    ));
    unawaited(_logBookingTransition(
      bookingId: bookingId,
      toStatus: 'Cancelled',
      fromStatus: fromStatus,
      actorUid: FirebaseAuth.instance.currentUser?.uid,
      metadata: {'cancelledBy': cancelledBy, 'reason': reason},
    ));
  }

  /// Moves a booking to a new date/time without losing its identity (same
  /// doc, same chat thread, same history) — a cancel+recreate would
  /// orphan all of that. Only meaningful for bookings that haven't
  /// happened yet, so callers should gate this on status (Open/Scheduled)
  /// in the UI rather than offering it on Completed/Cancelled cards.
  static Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime newDate,
    required String newTime,
  }) async {
    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final oldDate = (data?['date'] as Timestamp?)?.toDate();
    final oldTime = data?['time'] as String?;
    final clientId = data?['clientId'] as String?;
    final workerId = data?['workerId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'your worker';

    await _db.collection('bookings').doc(bookingId).update({
      'date': newDate,
      'time': newTime,
      'rescheduledAt': FieldValue.serverTimestamp(),
    });

    if (workerId != null) {
      unawaited(addNotification(
        uid: workerId,
        title: 'Booking Rescheduled',
        message: 'The client moved this booking to ${newDate.day}/${newDate.month}/${newDate.year} at $newTime.',
        type: 'booking',
        targetAudience: NotificationAudience.worker,
        data: {'bookingId': bookingId},
      ));
    }
    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Booking Rescheduled',
        message: 'Your booking with $workerName is now ${newDate.day}/${newDate.month}/${newDate.year} at $newTime.',
        type: 'booking',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(
      action: 'booking_rescheduled',
      uid: FirebaseAuth.instance.currentUser?.uid,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {
        'oldDate': oldDate?.toIso8601String(),
        'oldTime': oldTime,
        'newDate': newDate.toIso8601String(),
        'newTime': newTime,
      },
    ));
    unawaited(_logBookingTransition(
      bookingId: bookingId,
      toStatus: data?['status'] as String? ?? 'Open',
      fromStatus: data?['status'] as String?,
      actorUid: FirebaseAuth.instance.currentUser?.uid,
      metadata: {
        'event': 'rescheduled',
        'oldDate': oldDate?.toIso8601String(),
        'oldTime': oldTime,
        'newDate': newDate.toIso8601String(),
        'newTime': newTime,
      },
    ));
  }

  static Future<void> markBookingInProgress(String bookingId) async {
    await _db.collection('bookings').doc(bookingId).update({'status': 'In Progress'});

    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final clientId = data?['clientId'] as String?;
    final workerId = data?['workerId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'Your worker';

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Booking Started',
        message: '$workerName has started your booking.',
        type: 'job_started',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
    }

    unawaited(logActivity(
      action: 'booking_started',
      uid: workerId,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'clientId': clientId},
    ));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: 'In Progress', fromStatus: 'Scheduled', actorUid: workerId));
  }

  static Future<void> markBookingCompleted(String bookingId, {double? finalPrice}) async {
    await _db.collection('bookings').doc(bookingId).update({
      'status': 'Completed',
      if (finalPrice != null) 'finalPrice': finalPrice,
      'completedAt': FieldValue.serverTimestamp(),
    });

    final doc = await _db.collection('bookings').doc(bookingId).get();
    final data = doc.data();
    final clientId = data?['clientId'] as String?;
    final workerId = data?['workerId'] as String?;
    final workerName = data?['workerName'] as String? ?? 'Your worker';

    if (clientId != null) {
      unawaited(addNotification(
        uid: clientId,
        title: 'Booking Completed',
        message: '$workerName marked your booking as completed.',
        type: 'job_completed',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId},
      ));
      unawaited(addNotification(
        uid: clientId,
        title: 'Rate Your Worker',
        message: 'How did it go? Leave a rating for $workerName.',
        type: 'rate_worker_prompt',
        targetAudience: NotificationAudience.client,
        data: {'bookingId': bookingId, 'workerId': workerId, 'ratingTarget': 'worker'},
      ));
    }

    if (workerId != null) {
      if (finalPrice != null) {
        await _db.collection('users').doc(workerId).set({
          'totalEarnings': FieldValue.increment(finalPrice),
          'completedJobsCount': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }
      unawaited(addNotification(
        uid: workerId,
        title: finalPrice != null ? 'Payment Received' : 'Booking Marked Completed',
        message: finalPrice != null
            ? 'You earned BWP ${finalPrice.toStringAsFixed(0)} for your booking.'
            : 'A booking is marked completed. Payment will reflect in your earnings shortly.',
        type: 'earnings_update',
        targetAudience: NotificationAudience.worker,
        data: {'bookingId': bookingId, 'ratingTarget': 'client'},
      ));
    }

    unawaited(logActivity(
      action: 'booking_completed',
      uid: workerId,
      targetType: 'booking',
      targetId: bookingId,
      metadata: {'finalPrice': finalPrice, 'clientId': clientId},
    ));
    unawaited(_logBookingTransition(bookingId: bookingId, toStatus: 'Completed', fromStatus: 'In Progress', actorUid: workerId, metadata: {'finalPrice': finalPrice}));
  }

  // ---------------------------------------------------------------------
  // WORKERS
  // ---------------------------------------------------------------------

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchWorkers() {
    return _db.collection("users")
        .where("role", isEqualTo: "worker")
        .snapshots();
  }

  // ---------------------------------------------------------------------
  // REVIEWS  (either side rating the other)
  // ---------------------------------------------------------------------

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchReviewsAbout(String toUserName) {
    return _db
        .collection('reviews')
        .where('toUserName', isEqualTo: toUserName)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Future<void> addReview({
    required String jobOrBookingId,
    required String fromUserId,
    required String toUserName,
    required int rating,
    required List<String> tags,
    required String comment,
    required bool isClientReview,
  }) async {
    final fromUserDoc = await _db.collection('users').doc(fromUserId).get();
    final fromUserName = fromUserDoc.data()?['fullName'] as String? ?? 'Anonymous';

    await _db.collection('reviews').add({
      'jobOrBookingId': jobOrBookingId,
      'fromUserId': fromUserId,
      'fromUserName': fromUserName,
      'toUserName': toUserName,
      'rating': rating,
      'tags': tags,
      'comment': comment,
      'isClientReview': isClientReview,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final match = await _db.collection('users').where('fullName', isEqualTo: toUserName).limit(1).get();
    if (match.docs.isNotEmpty) {
      final recipientRef = match.docs.first.reference;
      final recipientId = match.docs.first.id;
      final recipientRole = match.docs.first.data()['role'] as String?;

      await _db.runTransaction((tx) async {
        final snap = await tx.get(recipientRef);
        final data = snap.data() ?? {};
        final currentAvg = (data['avgRating'] as num?)?.toDouble() ?? 0;
        final currentCount = (data['ratingCount'] as num?)?.toInt() ?? 0;
        final newCount = currentCount + 1;
        final newAvg = ((currentAvg * currentCount) + rating) / newCount;
        tx.set(recipientRef, {
          'avgRating': newAvg,
          'ratingCount': newCount,
        }, SetOptions(merge: true));
      });

      unawaited(addNotification(
        uid: recipientId,
        title: rating >= 5 ? 'You Received a 5-Star Rating!' : 'New Rating Received',
        message: 'You received a $rating-star rating${comment.trim().isNotEmpty ? ': "$comment"' : '.'}',
        type: 'rating_received',
        targetAudience: recipientRole == 'worker' ? NotificationAudience.worker : NotificationAudience.client,
      ));
    }

    unawaited(logActivity(
      action: 'review_added',
      uid: fromUserId,
      targetType: 'review',
      targetId: jobOrBookingId,
      metadata: {'toUserName': toUserName, 'rating': rating, 'isClientReview': isClientReview},
    ));
  }

  // ---------------------------------------------------------------------
  // VERIFICATION  (worker document review)
  // ---------------------------------------------------------------------

  /// Uploads one verification document (National ID/Passport, Trade
  /// Certificate, Supporting Document) to Storage under
  /// `verification_docs/{uid}/{docType}.jpg` (fixed filename per
  /// docType, so resubmitting overwrites the previous file rather than
  /// leaving old rejected documents behind), and saves the resulting
  /// download URL in its own subcollection doc. After the doc lands,
  /// marks the worker's verification as pending review.
  static Future<void> uploadDocument({
    required String uid,
    required String docType,
    required XFile file,
  }) async {
    final url = await _uploadToStorage(
      path: 'verification_docs/$uid/$docType.jpg',
      file: file,
    );

    await _db
        .collection('users')
        .doc(uid)
        .collection('verification_documents')
        .doc(docType)
        .set({
      'docType': docType,
      'imageUrl': url,
      'uploadedAt': FieldValue.serverTimestamp(),
    });

    await _db.collection('users').doc(uid).set({
      'verificationStatus': 'pending',
    }, SetOptions(merge: true));

    unawaited(logActivity(
      action: 'verification_submitted',
      uid: uid,
      targetType: 'user',
      targetId: uid,
      metadata: {'docType': docType},
    ));
  }

  static Future<void> setVerificationStatus({required String uid, required bool approved}) async {
    await _db.collection('users').doc(uid).set({
      'verificationStatus': approved ? 'approved' : 'rejected',
    }, SetOptions(merge: true));

    unawaited(addNotification(
      uid: uid,
      title: approved ? 'Verification Approved' : 'Verification Rejected',
      message: approved
          ? 'Your profile has been verified. You can now start receiving jobs.'
          : 'We couldn\'t verify your documents. Please check and resubmit them.',
      type: approved ? 'verification_approved' : 'verification_rejected',
      targetAudience: NotificationAudience.worker,
    ));

    unawaited(logActivity(
      action: approved ? 'verification_approved' : 'verification_rejected',
      uid: uid,
      targetType: 'user',
      targetId: uid,
    ));
  }

  // ---------------------------------------------------------------------
  // ADMIN ANALYTICS
  // ---------------------------------------------------------------------

  static Future<Map<String, int>> getPlatformStats() async {
    final results = await Future.wait([
      _db.collection('users').where('role', isEqualTo: 'worker').count().get(),
      _db.collection('users').where('role', isEqualTo: 'client').count().get(),
      _db.collection('users').where('verificationStatus', isEqualTo: 'pending').count().get(),
      _db.collection('jobs').count().get(),
      _db.collection('jobs').where('status', isEqualTo: 'Completed').count().get(),
      _db.collection('jobs').where('status', isEqualTo: 'Open').count().get(),
    ]);

    return {
      'totalWorkers': results[0].count ?? 0,
      'totalClients': results[1].count ?? 0,
      'pendingVerifications': results[2].count ?? 0,
      'totalJobs': results[3].count ?? 0,
      'completedJobs': results[4].count ?? 0,
      'openJobs': results[5].count ?? 0,
    };
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchAllUsers() {
    return _db.collection('users').orderBy('createdAt', descending: true).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchPendingVerifications() {
    return _db.collection('users').where('verificationStatus', isEqualTo: 'pending').snapshots();
  }

  static Future<List<Map<String, dynamic>>> getVerificationDocuments(String uid) async {
    final snap = await _db.collection('users').doc(uid).collection('verification_documents').get();
    return snap.docs.map((d) => d.data()).toList();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchAllJobs() {
    return _db.collection('jobs').orderBy('createdAt', descending: true).snapshots();
  }

  static Future<Map<String, dynamic>> getUserAnalytics({
    required String uid,
    required String role,
    String? fullName,
  }) async {
    if (role == 'worker') {
      final futures = <Future<AggregateQuerySnapshot>>[
        _db.collection('quotes').where('workerId', isEqualTo: uid).where('status', isEqualTo: 'pending').count().get(),
        _db.collection('quotes').where('workerId', isEqualTo: uid).count().get(),
        _db.collection('users').doc(uid).collection('portfolio_photos').count().get(),
      ];
      if (fullName != null && fullName.trim().isNotEmpty) {
        futures.add(_db.collection('reviews').where('toUserName', isEqualTo: fullName).count().get());
      }
      final results = await Future.wait(futures);
      return {
        'pendingQuotes': results[0].count ?? 0,
        'totalQuotesSubmitted': results[1].count ?? 0,
        'portfolioPhotos': results[2].count ?? 0,
        'reviewsReceived': results.length > 3 ? results[3].count ?? 0 : 0,
      };
    }

    final results = await Future.wait([
      _db.collection('jobs').where('clientId', isEqualTo: uid).count().get(),
      _db.collection('jobs').where('clientId', isEqualTo: uid).where('status', isEqualTo: 'Open').count().get(),
      _db.collection('jobs').where('clientId', isEqualTo: uid).where('status', isEqualTo: 'Completed').count().get(),
      _db.collection('bookings').where('clientId', isEqualTo: uid).count().get(),
    ]);

    int totalSpent = 0;
    try {
      final sumSnap = await _db
          .collection('jobs')
          .where('clientId', isEqualTo: uid)
          .where('status', isEqualTo: 'Completed')
          .aggregate(sum('finalPrice'))
          .get();
      totalSpent = (sumSnap.getSum('finalPrice') ?? 0).round();
    } catch (_) {
      // See comment above.
    }

    return {
      'jobsPosted': results[0].count ?? 0,
      'openJobs': results[1].count ?? 0,
      'completedJobs': results[2].count ?? 0,
      'bookingsMade': results[3].count ?? 0,
      'totalSpent': totalSpent,
    };
  }

  static Future<void> setUserSuspended({required String uid, required bool suspended}) async {
    await _db.collection('users').doc(uid).set({
      'status': suspended ? 'suspended' : 'active',
    }, SetOptions(merge: true));

    unawaited(addNotification(
      uid: uid,
      title: suspended ? 'Account Suspended' : 'Account Reactivated',
      message: suspended
          ? 'Your account has been suspended. Contact support if you believe this is a mistake.'
          : 'Your account has been reactivated. Welcome back!',
      type: 'account_update',
    ));

    unawaited(logActivity(
      action: suspended ? 'user_suspended' : 'user_reactivated',
      uid: uid,
      targetType: 'user',
      targetId: uid,
    ));
  }

  // ---------------------------------------------------------------------
  // REPORTS
  // ---------------------------------------------------------------------

  /// Reports a single chat message (PR-G08). Writes to a top-level
  /// `reports` collection — kept separate from `activity_logs` since
  /// reports need their own moderation status/lifecycle (pending /
  /// reviewed / actioned) rather than being an append-only audit trail.
  /// Also mirrors the event into `logActivity` so it shows up in the
  /// existing admin activity feed without needing a second dashboard.
  static Future<void> reportMessage({
    required String chatId,
    required String messageId,
    required String reportedUserId,
    String? reason,
    String? messageSnapshot,
  }) async {
    final reporterId = currentUid;

    await _db.collection('reports').add({
      'type': 'message',
      'chatId': chatId,
      'messageId': messageId,
      'reportedUserId': reportedUserId,
      'reporterId': reporterId,
      'reason': reason,
      'messageSnapshot': messageSnapshot,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    unawaited(logActivity(
      action: 'message_reported',
      uid: reporterId,
      targetType: 'message',
      targetId: messageId,
      metadata: {'chatId': chatId, 'reportedUserId': reportedUserId, 'reason': reason},
    ));
  }

  /// Reports a user (client or worker) tied to a specific job/booking —
  /// e.g. a worker flagging a client, or vice versa, from the leave-review
  /// flow. Deliberately takes only [jobOrBookingId] rather than a
  /// `toUserId`/`toUserName` param: it looks the job or booking doc up
  /// itself and derives the "other party" from its `clientId`/`workerId`
  /// fields, so the caller doesn't need to thread an extra id through the
  /// widget tree. Written to the same `reports` collection as
  /// [reportMessage] (with `type: 'user'`) so it shares the existing
  /// pending/reviewed/actioned lifecycle and admin queue.
  static Future<void> reportUser({
    required String jobOrBookingId,
    required String reason,
    String? details,
  }) async {
    final reporterId = currentUid;

    var doc = await _db.collection('jobs').doc(jobOrBookingId).get();
    if (!doc.exists) {
      doc = await _db.collection('bookings').doc(jobOrBookingId).get();
    }
    final data = doc.data();
    final clientId = data?['clientId'] as String?;
    final workerId = data?['workerId'] as String?;

    // Whoever isn't the reporter is the one being reported.
    final reportedUserId = reporterId == clientId ? workerId : clientId;

    await _db.collection('reports').add({
      'type': 'user',
      'jobOrBookingId': jobOrBookingId,
      'reportedUserId': reportedUserId,
      'reporterId': reporterId,
      'reason': reason,
      'details': details,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    unawaited(logActivity(
      action: 'user_reported',
      uid: reporterId,
      targetType: 'user',
      targetId: reportedUserId,
      metadata: {'jobOrBookingId': jobOrBookingId, 'reason': reason},
    ));
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchReports({String? status, int limit = 100}) {
    Query<Map<String, dynamic>> query = _db.collection('reports');
    if (status != null) {
      query = query.where('status', isEqualTo: status);
    }
    return query.orderBy('createdAt', descending: true).limit(limit).snapshots();
  }

  static Future<void> updateReportStatus(String reportId, String status) async {
    await _db.collection('reports').doc(reportId).update({
      'status': status,
      'resolvedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------------
  // NOTIFICATIONS
  // ---------------------------------------------------------------------

  static Future<void> addNotification({
    required String uid,
    required String title,
    required String message,
    String type = 'general',
    NotificationAudience? targetAudience,
    Map<String, dynamic>? data,
  }) async {
    await _db.collection('notifications').doc(uid).collection('items').add({
      'title': title,
      'message': message,
      'type': type,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
      'targetAudience': targetAudience?.name,
      'data': data ?? const {},
    });
  }

  static Future<void> _notifyAllWorkers({
    required String title,
    required String message,
    String type = 'general',
    Map<String, dynamic>? data,
  }) async {
    final workers = await _db.collection('users').where('role', isEqualTo: 'worker').get();
    if (workers.docs.isEmpty) return;

    final batch = _db.batch();
    for (final worker in workers.docs) {
      final ref = _db.collection('notifications').doc(worker.id).collection('items').doc();
      batch.set(ref, {
        'title': title,
        'message': message,
        'type': type,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'targetAudience': NotificationAudience.worker.name,
        'data': data ?? const {},
      });
    }
    await batch.commit();
  }

  static Future<void> _notifyWorkersByCategory({
    required String title,
    required String message,
    required String type,
    String? category,
    Map<String, dynamic>? data,
  }) async {
    final normalizedTarget = category?.trim().isNotEmpty == true ? CategoryData.filterLabelFor(category) : null;

    if (normalizedTarget == null || normalizedTarget.isEmpty) {
      await _notifyAllWorkers(title: title, message: message, type: type, data: data);
      return;
    }

    final workers = await _db.collection('users').where('role', isEqualTo: 'worker').get();
    final matching = workers.docs.where((w) {
      final wData = w.data();
      final workerCategory = (wData['category'] as String?)?.trim();
      final profession = (wData['profession'] as String?)?.trim();
      final normalizedWorker = CategoryData.filterLabelFor(
        workerCategory?.isNotEmpty == true ? workerCategory : CategoryData.categoryForLegacyProfession(profession),
      );
      return normalizedWorker == normalizedTarget;
    }).toList();

    if (matching.isEmpty) return;

    final batch = _db.batch();
    for (final worker in matching) {
      final ref = _db.collection('notifications').doc(worker.id).collection('items').doc();
      batch.set(ref, {
        'title': title,
        'message': message,
        'type': type,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'targetAudience': NotificationAudience.worker.name,
        'data': data ?? const {},
      });
    }
    await batch.commit();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications(String uid, {NotificationAudience? audience}) {
    Query<Map<String, dynamic>> query = _db
        .collection('notifications')
        .doc(uid)
        .collection('items');

    if (audience != null) {
      query = query.where('targetAudience', isEqualTo: audience.name);
    }

    return query.orderBy('createdAt', descending: true).snapshots();
  }

  static Future<void> markNotificationRead(String uid, String notificationId) async {
    await _db
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .doc(notificationId)
        .update({'isRead': true});
  }

  static Future<void> markAllNotificationsRead(String uid) async {
    final items = await _db.collection('notifications').doc(uid).collection('items').where('isRead', isEqualTo: false).get();
    if (items.docs.isEmpty) return;

    final batch = _db.batch();
    for (final item in items.docs) {
      batch.update(item.reference, {'isRead': true});
    }
    await batch.commit();
  }

  static Future<void> clearAllNotifications(String uid) async {
    final items = await _db.collection('notifications').doc(uid).collection('items').get();
    if (items.docs.isEmpty) return;

    final batch = _db.batch();
    for (final item in items.docs) {
      batch.delete(item.reference);
    }
    await batch.commit();
  }
}

/// Thrown when a picked file is too large to upload.
/// `toString()` is written to be shown directly in a snackbar/error
/// message — callers can just do `_showError('$e')`.
class AttachmentTooLargeException implements Exception {
  final int actualBytes;
  final int maxBytes;
  AttachmentTooLargeException(this.actualBytes, this.maxBytes);

  @override
  String toString() =>
      'That file is ${(actualBytes / 1024).round()}KB — the limit is '
      'about ${(maxBytes / 1024).round()}KB. Try a smaller or more '
      'compressed file.';
}