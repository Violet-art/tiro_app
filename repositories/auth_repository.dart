import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart';

/// Wraps Firebase Auth and Firestore for auth + user profile access.
/// Used by AuthWrapper in main.dart and UserProfile screen.
class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Auth state ──────────────────────────────────────────────────────────

  /// Stream of the currently signed-in user.
  /// Maps Firebase [User] → [UserModel], fetching the Firestore role so
  /// AuthWrapper can route to the correct shell.
  Stream<UserModel?> get authStateChanges {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      try {
        final doc = await _db
            .collection('users')
            .doc(firebaseUser.uid)
            .get();
        final roleString = doc.data()?['role'] as String? ?? 'pending';
        final role = UserRole.values.firstWhere(
          (value) => value.toString().split('.').last == roleString,
          orElse: () => UserRole.pending,
        );
        return UserModel.fromFirebase(firebaseUser, role: role);
      } catch (_) {
        return UserModel.fromFirebase(firebaseUser);
      }
    });
  }

  /// The currently signed-in Firebase user (synchronous, may be null).
  User? get currentUser => _auth.currentUser;

  // ── Profile ─────────────────────────────────────────────────────────────

  /// Fetches the Firestore user doc for [uid].
  Future<UserData?> getUserData(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      if (!doc.exists || doc.data() == null) return null;
      return UserData.fromMap(doc.data()!, uid);
    } catch (_) {
      return null;
    }
  }

  // ── Auth actions ─────────────────────────────────────────────────────────

  Future<void> logout() async {
    await _auth.signOut();
  }
}

/// Profile data returned by [AuthRepository.getUserData].
class UserData {
  final String uid;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final String? profileImage;
  final String? location;
  final bool isVerified;
  final double rating;
  final int reviewCount;

  const UserData({
    required this.uid,
    required this.fullName,
    required this.email,
    this.phone,
    required this.role,
    this.profileImage,
    this.location,
    this.isVerified = false,
    this.rating = 0,
    this.reviewCount = 0,
  });

  factory UserData.fromMap(Map<String, dynamic> map, String uid) {
    return UserData(
      uid: uid,
      fullName: map['fullName'] as String? ?? 'Unknown User',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String?,
      role: map['role'] as String? ?? 'pending',
      profileImage: map['profileImageUrl'] as String?,
      location: map['location'] as String?,
      isVerified: map['verificationStatus'] == 'verified' ||
          map['isVerified'] == true,
      rating: (map['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
    );
  }
}