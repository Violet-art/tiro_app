import 'package:cloud_firestore/cloud_firestore.dart';

/// One document per job at /jobs/{jobId}.
class JobPost {
  final String id;
  final String clientId;
  final String clientName;
  final String title;
  final String category;
  final String description;
  final String location;
  final String budget;
  final String? preferredDate;
  final String? duration;
  final String? photoUrl;
  final String status; // Pending, Accepted, In Progress, Completed, Cancelled
  final String? assignedWorkerId;
  final String? assignedWorkerName;
  final DateTime createdAt;

  JobPost({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.title,
    required this.category,
    required this.description,
    required this.location,
    required this.budget,
    this.preferredDate,
    this.duration,
    this.photoUrl,
    this.status = "Pending",
    this.assignedWorkerId,
    this.assignedWorkerName,
    required this.createdAt,
  });

  factory JobPost.fromMap(String id, Map<String, dynamic> map) {
    return JobPost(
      id: id,
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? '',
      title: map['title'] ?? '',
      category: map['category'] ?? '',
      description: map['description'] ?? '',
      location: map['location'] ?? '',
      budget: map['budget'] ?? '',
      preferredDate: map['preferredDate'],
      duration: map['duration'],
      photoUrl: map['photoUrl'],
      status: map['status'] ?? 'Pending',
      assignedWorkerId: map['assignedWorkerId'],
      assignedWorkerName: map['assignedWorkerName'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientId': clientId,
      'clientName': clientName,
      'title': title,
      'category': category,
      'description': description,
      'location': location,
      'budget': budget,
      'preferredDate': preferredDate,
      'duration': duration,
      'photoUrl': photoUrl,
      'status': status,
      'assignedWorkerId': assignedWorkerId,
      'assignedWorkerName': assignedWorkerName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// One document per quote at /jobs/{jobId}/quotes/{quoteId}.
class Quote {
  final String id;
  final String workerId;
  final String workerName;
  final double price;
  final String eta;
  final String experience;
  final bool materialsIncluded;
  final String? message;
  final DateTime createdAt;

  Quote({
    required this.id,
    required this.workerId,
    required this.workerName,
    required this.price,
    required this.eta,
    required this.experience,
    this.materialsIncluded = false,
    this.message,
    required this.createdAt,
  });

  factory Quote.fromMap(String id, Map<String, dynamic> map) {
    return Quote(
      id: id,
      workerId: map['workerId'] ?? '',
      workerName: map['workerName'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      eta: map['eta'] ?? '',
      experience: map['experience'] ?? '',
      materialsIncluded: map['materialsIncluded'] ?? false,
      message: map['message'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'workerId': workerId,
      'workerName': workerName,
      'price': price,
      'eta': eta,
      'experience': experience,
      'materialsIncluded': materialsIncluded,
      'message': message,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
