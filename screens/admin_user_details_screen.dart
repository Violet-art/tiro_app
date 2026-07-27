import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/firestore_services.dart';
import '../theme/colors.dart';
import 'admin_activity_helpers.dart';

/// Full profile + usage analytics + activity history for a single user,
/// opened by tapping a row in the admin dashboard's Users tab.
class AdminUserDetailScreen extends StatelessWidget {
  final String uid;

  const AdminUserDetailScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: const Text('User Details', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.watchUser(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data?.data();
          if (data == null) {
            return const Center(child: Text('User not found', style: TextStyle(color: AppColors.textMuted)));
          }

          final fullName = data['fullName'] as String? ?? 'Unnamed';
          final email = data['email'] as String? ?? '—';
          final phone = data['phone'] as String? ?? '—';
          final role = data['role'] as String? ?? 'client';
          final status = data['status'] as String? ?? 'active';
          final suspended = status == 'suspended';
          final verificationStatus = data['verificationStatus'] as String?;
          final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
          final profileImageUrl = data['profileImage'] as String?;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ProfileHeader(
                fullName: fullName,
                email: email,
                phone: phone,
                role: role,
                suspended: suspended,
                verificationStatus: verificationStatus,
                createdAt: createdAt,
                avatarUrl: (profileImageUrl != null && profileImageUrl.isNotEmpty) ? profileImageUrl : null,
                uid: uid,
              ),
              const SizedBox(height: 20),
              const Text(
                'ANALYTICS',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
              ),
              const SizedBox(height: 8),
              _AnalyticsSection(uid: uid, role: role, fullName: fullName),
              const SizedBox(height: 20),
              const Text(
                'ACTIVITY HISTORY',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
              ),
              const SizedBox(height: 8),
              _UserActivityHistory(uid: uid),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatefulWidget {
  final String fullName;
  final String email;
  final String phone;
  final String role;
  final bool suspended;
  final String? verificationStatus;
  final DateTime? createdAt;
  final String? avatarUrl;
  final String uid;

  const _ProfileHeader({
    required this.fullName,
    required this.email,
    required this.phone,
    required this.role,
    required this.suspended,
    required this.verificationStatus,
    required this.createdAt,
    required this.avatarUrl,
    required this.uid,
  });

  @override
  State<_ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<_ProfileHeader> {
  bool _busy = false;

  Future<void> _toggleSuspend() async {
    setState(() => _busy = true);
    try {
      await FirestoreService.setUserSuspended(uid: widget.uid, suspended: !widget.suspended);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _joinedLabel {
    final d = widget.createdAt;
    if (d == null) return 'Join date unknown';
    return 'Joined ${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                backgroundImage: widget.avatarUrl != null ? NetworkImage(widget.avatarUrl!) : null,
                child: widget.avatarUrl == null
                    ? Text(
                        widget.fullName.isNotEmpty ? widget.fullName[0].toUpperCase() : '?',
                        style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 20),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.fullName, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 17)),
                    const SizedBox(height: 4),
                    Text(widget.email, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    Text(widget.phone, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(_joinedLabel, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: widget.role,
                color: widget.role == 'worker' ? AppColors.primary : AppColors.accent,
              ),
              _Badge(
                label: widget.suspended ? 'suspended' : 'active',
                color: widget.suspended ? AppColors.error : AppColors.success,
              ),
              if (widget.role == 'worker' && widget.verificationStatus != null)
                _Badge(
                  label: widget.verificationStatus!,
                  color: widget.verificationStatus == 'approved'
                      ? AppColors.success
                      : widget.verificationStatus == 'pending'
                          ? AppColors.warning
                          : AppColors.error,
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _toggleSuspend,
              icon: _busy
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(widget.suspended ? Icons.lock_open : Icons.block, size: 16),
              label: Text(widget.suspended ? 'Reactivate Account' : 'Suspend Account'),
              style: OutlinedButton.styleFrom(
                foregroundColor: widget.suspended ? AppColors.success : AppColors.error,
                side: BorderSide(color: widget.suspended ? AppColors.success : AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class _AnalyticsSection extends StatefulWidget {
  final String uid;
  final String role;
  final String fullName;

  const _AnalyticsSection({required this.uid, required this.role, required this.fullName});

  @override
  State<_AnalyticsSection> createState() => _AnalyticsSectionState();
}

class _AnalyticsSectionState extends State<_AnalyticsSection> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = FirestoreService.getUserAnalytics(uid: widget.uid, role: widget.role, fullName: widget.fullName);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('Could not load analytics: ${snapshot.error}', style: const TextStyle(color: AppColors.error)),
          );
        }
        final a = snapshot.data ?? const {};
        final tiles = widget.role == 'worker'
            ? [
                _MetricTile(label: 'Pending Quotes', value: '${a['pendingQuotes'] ?? 0}'),
                _MetricTile(label: 'Total Quotes Sent', value: '${a['totalQuotesSubmitted'] ?? 0}'),
                _MetricTile(label: 'Portfolio Photos', value: '${a['portfolioPhotos'] ?? 0}'),
                _MetricTile(label: 'Reviews Received', value: '${a['reviewsReceived'] ?? 0}'),
              ]
            : [
                _MetricTile(label: 'Jobs Posted', value: '${a['jobsPosted'] ?? 0}'),
                _MetricTile(label: 'Open Jobs', value: '${a['openJobs'] ?? 0}'),
                _MetricTile(label: 'Completed Jobs', value: '${a['completedJobs'] ?? 0}'),
                _MetricTile(label: 'Bookings Made', value: '${a['bookingsMade'] ?? 0}'),
                _MetricTile(label: 'Total Spent', value: 'BWP ${a['totalSpent'] ?? 0}'),
              ];

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: tiles,
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 156,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
        ],
      ),
    );
  }
}

class _UserActivityHistory extends StatelessWidget {
  final String uid;

  const _UserActivityHistory({required this.uid});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchActivityLogsForUser(uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No activity recorded yet', style: TextStyle(color: AppColors.textMuted)),
          );
        }
        return Column(
          children: docs.map((doc) => ActivityTile(data: doc.data())).toList(),
        );
      },
    );
  }
}