class Worker {
  final String id;
  final String userId;
  final String name;
  final String profession;
  final String phoneNumber;
  final String email;
  final String location;
  final String bio;
  final String? profileImage;

  final double rating;
  final int totalReviews;
  final int completedJobs;
  final bool isAvailable;
  final bool isVerified;

  final List<String> skills;
  final DateTime createdAt;

  const Worker({
    required this.id,
    required this.userId,
    required this.name,
    required this.profession,
    required this.phoneNumber,
    required this.email,
    required this.location,
    required this.bio,
    this.profileImage,
    this.rating = 0.0,
    this.totalReviews = 0,
    this.completedJobs = 0,
    this.isAvailable = true,
    this.isVerified = false,
    required this.skills,
    required this.createdAt,
  });

  factory Worker.fromJson(
    Map<String, dynamic> json,
  ) {
    return Worker(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      name: json['name'] ?? '',
      profession: json['profession'] ?? '',
      phoneNumber:
          json['phoneNumber'] ?? '',
      email: json['email'] ?? '',
      location: json['location'] ?? '',
      bio: json['bio'] ?? '',
      profileImage:
          json['profileImage'],
      rating:
          (json['rating'] ?? 0)
              .toDouble(),
      totalReviews:
          json['totalReviews'] ?? 0,
      completedJobs:
          json['completedJobs'] ?? 0,
      isAvailable:
          json['isAvailable'] ?? true,
      isVerified:
          json['isVerified'] ?? false,
      skills:
          List<String>.from(
            json['skills'] ?? [],
          ),
      createdAt: DateTime.parse(
        json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'profession': profession,
      'phoneNumber': phoneNumber,
      'email': email,
      'location': location,
      'bio': bio,
      'profileImage': profileImage,
      'rating': rating,
      'totalReviews': totalReviews,
      'completedJobs': completedJobs,
      'isAvailable': isAvailable,
      'isVerified': isVerified,
      'skills': skills,
      'createdAt':
          createdAt.toIso8601String(),
    };
  }

  Worker copyWith({
    String? id,
    String? userId,
    String? name,
    String? profession,
    String? phoneNumber,
    String? email,
    String? location,
    String? bio,
    String? profileImage,
    double? rating,
    int? totalReviews,
    int? completedJobs,
    bool? isAvailable,
    bool? isVerified,
    List<String>? skills,
    DateTime? createdAt,
  }) {
    return Worker(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      profession:
          profession ?? this.profession,
      phoneNumber:
          phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      location:
          location ?? this.location,
      bio: bio ?? this.bio,
      profileImage:
          profileImage ??
              this.profileImage,
      rating: rating ?? this.rating,
      totalReviews:
          totalReviews ??
              this.totalReviews,
      completedJobs:
          completedJobs ??
              this.completedJobs,
      isAvailable:
          isAvailable ??
              this.isAvailable,
      isVerified:
          isVerified ??
              this.isVerified,
      skills: skills ?? this.skills,
      createdAt:
          createdAt ?? this.createdAt,
    );
  }
}