/// Small formatting helpers for job posting timestamps — turning a raw
/// `createdAt` into "5m ago" and an `expiresAt` into a status badge
/// ("Expires in 3d" / "Expires today" / "Expired"). Kept here rather than
/// inline in each screen since both the worker job feed and the client's
/// own job list need the same wording.
library time_ago;

enum JobExpiryState { fresh, soon, expired, unknown }

class JobExpiry {
  final JobExpiryState state;
  final String label;

  const JobExpiry(this.state, this.label);
}

String postedAgo(DateTime? createdAt) {
  if (createdAt == null) return '';
  final diff = DateTime.now().difference(createdAt);
  if (diff.inSeconds < 60) return 'Posted just now';
  if (diff.inMinutes < 60) return 'Posted ${diff.inMinutes}m ago';
  if (diff.inHours < 24) return 'Posted ${diff.inHours}h ago';
  if (diff.inDays < 7) return 'Posted ${diff.inDays}d ago';
  return 'Posted ${(diff.inDays / 7).floor()}w ago';
}

/// "Soon" means less than 24h of life left — close enough that a worker
/// should treat it with urgency, distinct from "expired" (no longer
/// acceptable to quote on at all).
JobExpiry expiryFor(DateTime? expiresAt) {
  if (expiresAt == null) return const JobExpiry(JobExpiryState.unknown, '');
  final remaining = expiresAt.difference(DateTime.now());

  if (remaining.isNegative) {
    return const JobExpiry(JobExpiryState.expired, 'Expired');
  }
  if (remaining.inHours < 24) {
    return const JobExpiry(JobExpiryState.soon, 'Expires today');
  }
  if (remaining.inDays == 1) {
    return const JobExpiry(JobExpiryState.soon, 'Expires in 1d');
  }
  return JobExpiry(JobExpiryState.fresh, 'Expires in ${remaining.inDays}d');
}