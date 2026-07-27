import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/colors.dart';

/// Maps an `activity_logs` action slug to an icon, a color, and a
/// human-readable description built from that entry's `metadata`.
/// Keep this in sync with every `logActivity(action: '...')` call in
/// FirestoreService — an unrecognized slug still renders (falls through
/// to a generic gray dot + the raw slug) rather than crashing, so new
/// action types show up immediately even before this map is updated.
class ActivityDescription {
  final IconData icon;
  final Color color;
  final String text;

  const ActivityDescription({required this.icon, required this.color, required this.text});
}

ActivityDescription describeActivity(Map<String, dynamic> data) {
  final action = data['action'] as String? ?? 'unknown';
  final metadata = (data['metadata'] as Map<String, dynamic>?) ?? const {};

  switch (action) {
    case 'user_registered':
      return ActivityDescription(
        icon: Icons.person_add_alt_1,
        color: AppColors.accent,
        text: '${metadata['fullName'] ?? 'A user'} signed up as a ${metadata['role'] ?? 'user'}',
      );
    case 'role_switched':
      return ActivityDescription(
        icon: Icons.swap_horiz,
        color: AppColors.accent,
        text: 'Switched to ${metadata['role'] ?? 'a different'} mode',
      );
    case 'job_posted':
      return ActivityDescription(
        icon: Icons.work_outline,
        color: AppColors.primary,
        text: '${metadata['isUrgent'] == true ? "Urgent job" : "Job"} posted: "${metadata['jobTitle'] ?? 'Untitled'}"',
      );
    case 'job_declined':
      return ActivityDescription(
        icon: Icons.cancel_outlined,
        color: AppColors.error,
        text: 'Declined job "${metadata['jobTitle'] ?? ''}"',
      );
    case 'job_started':
      return ActivityDescription(
        icon: Icons.play_circle_outline,
        color: AppColors.warning,
        text: 'Started job "${metadata['jobTitle'] ?? ''}"',
      );
    case 'job_completed':
      return ActivityDescription(
        icon: Icons.check_circle_outline,
        color: AppColors.success,
        text: 'Completed job "${metadata['jobTitle'] ?? ''}"'
            '${metadata['finalPrice'] != null ? ' — BWP ${metadata['finalPrice']}' : ''}',
      );
    case 'quote_submitted':
      return ActivityDescription(
        icon: Icons.request_quote_outlined,
        color: AppColors.primary,
        text: '${metadata['workerName'] ?? 'A worker'} quoted BWP ${metadata['price'] ?? '?'} on "${metadata['jobTitle'] ?? ''}"',
      );
    case 'quote_declined':
      return ActivityDescription(
        icon: Icons.thumb_down_outlined,
        color: AppColors.error,
        text: 'Quote declined for "${metadata['jobTitle'] ?? ''}"',
      );
    case 'quote_accepted':
      return ActivityDescription(
        icon: Icons.thumb_up_outlined,
        color: AppColors.success,
        text: 'Quote accepted for "${metadata['jobTitle'] ?? ''}"',
      );
    case 'booking_created':
      return ActivityDescription(
        icon: Icons.calendar_today_outlined,
        color: AppColors.primary,
        text: 'Booking request sent to ${metadata['workerName'] ?? 'a worker'}',
      );
    case 'booking_status_updated':
      return ActivityDescription(
        icon: Icons.event_note_outlined,
        color: AppColors.accent,
        text: 'Booking status changed to ${metadata['status'] ?? 'updated'}',
      );
    case 'review_added':
      return ActivityDescription(
        icon: Icons.star_outline,
        color: AppColors.warning,
        text: '${metadata['rating'] ?? '?'}★ review left for ${metadata['toUserName'] ?? 'a user'}',
      );
    case 'verification_submitted':
      return ActivityDescription(
        icon: Icons.upload_file_outlined,
        color: AppColors.accent,
        text: 'Submitted ${metadata['docType'] ?? 'a'} document for verification',
      );
    case 'verification_approved':
      return const ActivityDescription(
        icon: Icons.verified_outlined,
        color: AppColors.success,
        text: 'Verification approved',
      );
    case 'verification_rejected':
      return const ActivityDescription(
        icon: Icons.gpp_bad_outlined,
        color: AppColors.error,
        text: 'Verification rejected',
      );
    case 'user_suspended':
      return const ActivityDescription(
        icon: Icons.block,
        color: AppColors.error,
        text: 'Account suspended',
      );
    case 'user_reactivated':
      return const ActivityDescription(
        icon: Icons.lock_open,
        color: AppColors.success,
        text: 'Account reactivated',
      );
    default:
      return ActivityDescription(
        icon: Icons.circle,
        color: AppColors.textMuted,
        text: action,
      );
  }
}

/// Relative timestamp, e.g. "2m ago", "3h ago", "5d ago" — falls back to
/// a plain date once it's more than a week old.
String timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}

/// A single row in an activity feed — used by both the admin dashboard's
/// live "Activity" tab and a single user's activity history.
class ActivityTile extends StatelessWidget {
  final Map<String, dynamic> data;

  const ActivityTile({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final desc = describeActivity(data);
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: desc.color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(desc.icon, color: desc.color, size: 15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(desc.text, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Text(
            createdAt != null ? timeAgo(createdAt) : '',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}