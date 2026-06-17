class Quote {
  final String id;
  final String jobId;
  final String workerId;
  final String workerName;
  final double amount;
  final String description;
  final String estimatedDuration;
  final String status;
  final DateTime createdAt;

  const Quote({
    required this.id,
    required this.jobId,
    required this.workerId,
    required this.workerName,
    required this.amount,
    required this.description,
    required this.estimatedDuration,
    required this.status,
    required this.createdAt,
  });

  factory Quote.fromJson(
    Map<String, dynamic> json,
  ) {
    return Quote(
      id: json['id'] ?? '',
      jobId: json['jobId'] ?? '',
      workerId: json['workerId'] ?? '',
      workerName: json['workerName'] ?? '',
      amount:
          (json['amount'] ?? 0).toDouble(),
      description:
          json['description'] ?? '',
      estimatedDuration:
          json['estimatedDuration'] ?? '',
      status: json['status'] ?? 'pending',
      createdAt: DateTime.parse(
        json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'jobId': jobId,
      'workerId': workerId,
      'workerName': workerName,
      'amount': amount,
      'description': description,
      'estimatedDuration':
          estimatedDuration,
      'status': status,
      'createdAt':
          createdAt.toIso8601String(),
    };
  }

  Quote copyWith({
    String? id,
    String? jobId,
    String? workerId,
    String? workerName,
    double? amount,
    String? description,
    String? estimatedDuration,
    String? status,
    DateTime? createdAt,
  }) {
    return Quote(
      id: id ?? this.id,
      jobId: jobId ?? this.jobId,
      workerId: workerId ?? this.workerId,
      workerName:
          workerName ?? this.workerName,
      amount: amount ?? this.amount,
      description:
          description ?? this.description,
      estimatedDuration:
          estimatedDuration ??
              this.estimatedDuration,
      status: status ?? this.status,
      createdAt:
          createdAt ?? this.createdAt,
    );
  }
}