class User {
  final String id;
  final String name;
  final String email;
  final String phoneNumber;
  final String userType;
  final String? profileImage;
  final String location;
  final bool isVerified;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.userType,
    this.profileImage,
    required this.location,
    this.isVerified = false,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      userType: json['userType'] ?? 'customer',
      profileImage: json['profileImage'],
      location: json['location'] ?? '',
      isVerified: json['isVerified'] ?? false,
      createdAt: DateTime.parse(
        json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'userType': userType,
      'profileImage': profileImage,
      'location': location,
      'isVerified': isVerified,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? phoneNumber,
    String? userType,
    String? profileImage,
    String? location,
    bool? isVerified,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber:
          phoneNumber ?? this.phoneNumber,
      userType: userType ?? this.userType,
      profileImage:
          profileImage ?? this.profileImage,
      location: location ?? this.location,
      isVerified:
          isVerified ?? this.isVerified,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}