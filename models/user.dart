import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  pending,
  client,
  worker,
}

class UserModel {
  final String uid;
  final String phone;
  final String fullName;
  final String email;
  final String? photoUrl;
  final UserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserModel({
    required this.uid,
    required this.phone,
    required this.fullName,
    required this.email,
    this.photoUrl,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Firebase User → UserModel
  factory UserModel.fromFirebase(
    User user, {
    UserRole role = UserRole.pending,
  }) {
    final now = DateTime.now();

    return UserModel(
      uid: user.uid,
      phone: user.phoneNumber ?? '',
      fullName: user.displayName ?? '',
      email: user.email ?? '',
      photoUrl: user.photoURL,
      role: role,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Firestore → UserModel
  factory UserModel.fromMap(
    Map<String, dynamic> map,
    String uid,
  ) {
    return UserModel(
      uid: uid,
      phone: map['phone'] ?? '',
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      photoUrl: map['photoUrl'],
      role: UserRole.values.firstWhere(
        (e) => e.name == (map['role'] ?? 'pending'),
        orElse: () => UserRole.pending,
      ),
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  /// UserModel → Firestore
  Map<String, dynamic> toMap() {
    return {
      'phone': phone,
      'fullName': fullName,
      'email': email,
      'photoUrl': photoUrl,
      'role': role.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  UserModel copyWith({
    String? phone,
    String? fullName,
    String? email,
    String? photoUrl,
    UserRole? role,
    DateTime? updatedAt,
  }) {
    return UserModel(
      uid: uid,
      phone: phone ?? this.phone,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _parseDate(dynamic value) {
    if (value == null) {
      return DateTime.now();
    }

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.now();
  }
}