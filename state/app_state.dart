import 'dart:io';
import 'package:flutter/material.dart' show ChangeNotifier;

/// A single job posting, created by a client and visible to workers.
class JobPost {
  final String id;
  String title;
  String category;
  String description;
  String location;
  String budget;
  String? preferredDate;
  String? duration;
  File? photo;
  String status; // Pending, Accepted, In Progress, Completed, Cancelled
  String? clientName;
  String? workerName;
  List<Quote> quotes;

  JobPost({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.location,
    required this.budget,
    this.preferredDate,
    this.duration,
    this.photo,
    this.status = "Pending",
    this.clientName = "Tiro Member",
    this.workerName,
    List<Quote>? quotes,
  }) : quotes = quotes ?? [];
}

class Quote {
  final String workerName;
  final double price;
  final String eta;
  final String experience;
  final bool materialsIncluded;
  final String? message;

  Quote({
    required this.workerName,
    required this.price,
    required this.eta,
    required this.experience,
    this.materialsIncluded = false,
    this.message,
  });
}

class ChatMessage {
  final String text;
  final bool isMe;
  final DateTime timestamp;

  ChatMessage({required this.text, required this.isMe, required this.timestamp});
}

class AppNotification {
  final String title;
  final String message;
  final String time;
  bool isRead;

  AppNotification({
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
  });
}

/// Single global state for the whole app.
/// Wrap the app root in ChangeNotifierProvider<AppState> once,
/// then access via context.watch<AppState>() / context.read<AppState>().
class AppState extends ChangeNotifier {
  // ---- Identity ----
  String clientName = "Tiro Member";
  String workerName = "Kgosi Modise";
  File? clientPhoto;
  File? workerPhoto;
  bool isWorkerMode = false;

  void setClientPhoto(File file) {
    clientPhoto = file;
    notifyListeners();
  }

  void setWorkerPhoto(File file) {
    workerPhoto = file;
    notifyListeners();
  }

  void setMode(bool workerMode) {
    isWorkerMode = workerMode;
    notifyListeners();
  }

  // ---- Jobs ----
  final List<JobPost> jobs = [
    JobPost(
      id: "j1",
      title: "Kitchen sink leak",
      category: "Plumbing",
      description: "Leaking pipe under the kitchen sink, needs urgent repair.",
      location: "Block 9, Gaborone",
      budget: "BWP 350",
      status: "Pending",
      clientName: "Mpho Tau",
    ),
    JobPost(
      id: "j2",
      title: "Bathroom plumbing",
      category: "Plumbing",
      description: "Replace worn out bathroom fittings.",
      location: "Mogoditshane",
      budget: "BWP 400",
      status: "Pending",
      clientName: "Lesego Kgosi",
    ),
    JobPost(
      id: "j3",
      title: "Water heater install",
      category: "Plumbing",
      description: "Install a new solar water heater.",
      location: "Tlokweng",
      budget: "BWP 600",
      status: "Accepted",
      clientName: "Boipelo R.",
    ),
    JobPost(
      id: "j4",
      title: "Drainage repair",
      category: "Plumbing",
      description: "Fix blocked outdoor drainage.",
      location: "Gaborone West",
      budget: "BWP 450",
      status: "In Progress",
      clientName: "Otto M.",
    ),
  ];

  String newJobId() =>
      "j${jobs.length + 1}_${DateTime.now().millisecondsSinceEpoch}";

  void addJob(JobPost job) {
    jobs.insert(0, job);
    notifyListeners();
  }

  void updateJobStatus(String id, String status) {
    final job = jobs.firstWhere((j) => j.id == id);
    job.status = status;
    notifyListeners();
  }

  void removeJob(String id) {
    jobs.removeWhere((j) => j.id == id);
    notifyListeners();
  }

  void addQuoteToJob(String jobId, Quote quote) {
    final job = jobs.firstWhere((j) => j.id == jobId);
    job.quotes.add(quote);
    notifyListeners();
  }

  List<JobPost> jobsByStatus(String status) =>
      jobs.where((j) => j.status == status).toList();

  // ---- Chats ----
  final Map<String, List<ChatMessage>> _chats = {
    "Support": [
      ChatMessage(
        text: "Welcome to Tiro! How can we help today?",
        isMe: false,
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
    ],
    "Kgosi Modise": [
      ChatMessage(
        text: "Hello, are you available tomorrow?",
        isMe: true,
        timestamp: DateTime.now().subtract(const Duration(minutes: 60)),
      ),
      ChatMessage(
        text: "Yes, I am available from 8 AM.",
        isMe: false,
        timestamp: DateTime.now().subtract(const Duration(minutes: 55)),
      ),
    ],
  };

  List<ChatMessage> messagesFor(String contact) {
    return _chats.putIfAbsent(contact, () => []);
  }

  void sendMessage(String contact, String text) {
    final list = messagesFor(contact);
    list.add(ChatMessage(text: text, isMe: true, timestamp: DateTime.now()));
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 900), () {
      list.add(ChatMessage(
        text: "Thanks for the message — I'll get back to you shortly.",
        isMe: false,
        timestamp: DateTime.now(),
      ));
      notifyListeners();
    });
  }

  // ---- Notifications ----
  final List<AppNotification> notifications = [
    AppNotification(
      title: "New Quote Received",
      message: "John Plumbing submitted a quote for your job.",
      time: "2m ago",
    ),
    AppNotification(
      title: "Booking Confirmed",
      message: "Your booking with Sarah Cleaning is confirmed.",
      time: "1h ago",
      isRead: true,
    ),
    AppNotification(
      title: "New Message",
      message: "You have a new message from Mike Electrician.",
      time: "3h ago",
      isRead: true,
    ),
    AppNotification(
      title: "Job Completed",
      message: "Please rate your recent service.",
      time: "Yesterday",
      isRead: true,
    ),
  ];

  void markAllNotificationsRead() {
    for (final n in notifications) {
      n.isRead = true;
    }
    notifyListeners();
  }

  void markNotificationRead(AppNotification n) {
    n.isRead = true;
    notifyListeners();
  }

  void pushNotification(AppNotification n) {
    notifications.insert(0, n);
    notifyListeners();
  }
}