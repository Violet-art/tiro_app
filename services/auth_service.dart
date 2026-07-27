import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user.dart';

/// Wraps Firebase Auth + the Firestore `users` doc into the single
/// [UserModel] stream the rest of the app (AuthWrapper in main.dart,
/// AuthGate) routes on.
///
/// This mirrors AuthRepository (repositories/auth_repository.dart) but
/// exposes the simpler surface those two routing widgets expect
/// (`authStateChanges()` as a method returning `Stream<UserModel?>`,
/// instead of a getter returning app-specific `UserData`).
class AuthService {
  final fb_auth.FirebaseAuth _auth = fb_auth.FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  fb_auth.User? get currentUser => _auth.currentUser;

  String get currentUid => _auth.currentUser?.uid ?? 'guest';

  /// Emits `null` when signed out, otherwise a [UserModel] built from the
  /// Firebase user plus their `role` (and other profile fields) from
  /// Firestore. Falls back to [UserRole.pending] if the Firestore doc
  /// doesn't exist yet (e.g. the split second after sign-up before
  /// `createOrUpdateUserProfile` finishes writing it) or can't be read.
  Stream<UserModel?> authStateChanges() {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;

      try {
        final doc = await _db.collection('users').doc(firebaseUser.uid).get();
        final data = doc.data();
        if (data == null) {
          return UserModel.fromFirebase(firebaseUser);
        }
        return UserModel.fromMap(data, firebaseUser.uid);
      } catch (_) {
        // Network hiccup or rules issue — still let the user through as
        // "pending" rather than stranding them on a spinner forever.
        return UserModel.fromFirebase(firebaseUser);
      }
    });
  }

  Future<void> signOut() => _auth.signOut();

  Future<fb_auth.UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<fb_auth.UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }
}
