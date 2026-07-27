import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart' hide NotificationAudience;
import '../utils/botswana_locations.dart';
import 'client_quote.dart';
import 'chat_screen.dart';
import 'workers_job.dart';

enum NotificationAudience {
  client,
  worker,
}

class NotificationsScreen extends StatefulWidget {
  final bool embedded;
  final NotificationAudience audience;

  const NotificationsScreen({
    super.key,
    this.embedded = false,
    this.audience = NotificationAudience.worker,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // Maps a notification's `type` field (written by FirestoreService) to
  // how it should look. Falls back to a generic bell for unknown types.
  static const Map<String, (IconData, Color)> _typeStyle = {
    'quote': (Icons.payments_outlined, AppColors.success),
    'booking': (Icons.calendar_today_outlined, AppColors.primary),
    'chat': (Icons.chat_bubble_outline, AppColors.warning),
    'job_complete': (Icons.check_circle_outline, AppColors.accent),
    'job_post': (Icons.work_outline, AppColors.primary),
    'rating': (Icons.star_outline, AppColors.warning),
  };

  (IconData, Color) _styleFor(String type) =>
      _typeStyle[type] ?? (Icons.notifications_outlined, AppColors.textSecondary);

  void _markAllRead() {
    FirestoreService.markAllNotificationsRead(FirestoreService.currentUid);
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear all notifications?', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'This will permanently delete every notification. This can\'t be undone.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await FirestoreService.clearAllNotifications(FirestoreService.currentUid);
  }

  void _markOneRead(String notificationId, bool alreadyRead) {
    if (alreadyRead) return;
    FirestoreService.markNotificationRead(FirestoreService.currentUid, notificationId);
  }

  /// Routes a tap on a notification to wherever it's actually about,
  /// using the `data` payload FirestoreService now attaches when it
  /// writes the notification. Previously notifications were a dead end —
  /// tapping one only marked it read.
  void _openNotification(BuildContext context, String type, Map<String, dynamic> data) {
    switch (type) {
      case 'new_application':
      case 'job_posted':
      case 'job_started':
      case 'job_completed':
      case 'offer_declined':
        final jobId = data['jobId'] as String?;
        if (jobId == null) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => ClientQuotesScreen(jobId: jobId)));
        break;
      case 'application_accepted':
        final clientId = data['clientId'] as String?;
        final clientName = data['clientName'] as String?;
        if (clientId == null) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(workerId: clientId, workerName: clientName ?? 'Client', isClient: true)));
        break;
      case 'application_rejected':
      case 'earnings_update':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const MyJobsScreen()));
        break;
      case 'rate_worker_prompt':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingScreen(showHistoryOnly: true)));
        break;
      case 'booking':
        if (widget.audience == NotificationAudience.worker) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const MyJobsScreen()));
        } else {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingScreen()));
        }
        break;
      default:
        // No known destination for this type (e.g. welcome/system
        // messages) — just leave it marked read.
        break;
    }
  }

  PopupMenuButton<String> _menuButton() {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
      onSelected: (value) {
        if (value == 'mark_all') _markAllRead();
        if (value == 'clear_all') _clearAll();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'mark_all', child: Text('Mark all as read')),
        PopupMenuItem(value: 'clear_all', child: Text('Clear all')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchNotifications(FirestoreService.currentUid),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final bool isLoading = snapshot.connectionState == ConnectionState.waiting;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: widget.embedded
              ? AppBar(
                  backgroundColor: AppColors.background,
                  elevation: 0,
                  automaticallyImplyLeading: false,
                  title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                  actions: docs.isEmpty ? null : [_menuButton(), const SizedBox(width: 8)],
                )
              : AppBar(
                  title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                  backgroundColor: AppColors.background,
                  actions: docs.isEmpty ? null : [_menuButton(), const SizedBox(width: 8)],
                ),
          body: isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : docs.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_off_outlined, size: 64, color: AppColors.textMuted),
                          SizedBox(height: 16),
                          Text(
                            'No notifications yet',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(24),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data();
                        final bool isRead = data['isRead'] as bool? ?? false;
                        final String type = data['type'] as String? ?? 'general';
                        final (icon, color) = _styleFor(type);
                        final Timestamp? ts = data['createdAt'] as Timestamp?;
                        final String time = ts != null ? _timeAgo(ts.toDate()) : '';

                        final notifData = (data['data'] as Map<String, dynamic>?) ?? const {};

                        return InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () {
                            _markOneRead(doc.id, isRead);
                            _openNotification(context, type, notifData);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: !isRead ? AppColors.primary.withValues(alpha: 0.03) : AppColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: !isRead ? AppColors.primary.withValues(alpha: 0.2) : AppColors.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(icon, color: color, size: 22),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              data['title'] as String? ?? '',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textPrimary,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          if (!isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              margin: const EdgeInsets.only(left: 8, top: 4),
                                              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        data['message'] as String? ?? '',
                                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        time,
                                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        );
      },
    );
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }
}