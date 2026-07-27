import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/firestore_services.dart';
import '../theme/colors.dart';
import 'admin_activity_helpers.dart';
import 'admin_user_details_screen.dart';

/// Admin-only dashboard: platform stats, worker verification queue,
/// user management, a live view of every job on the platform, and a
/// live activity feed.
///
/// Reached via `AdminLoginScreen` (admin_login.dart) — a dedicated
/// email/password sign-in separate from the app's normal phone-based
/// client/worker flow — or via `AdminGate` (admin_gate.dart) if you
/// wire up an alternate entry point that checks an already-active
/// session's `isAdmin` flag. Either way, this screen assumes that check
/// has already passed by the time it's shown.
///
/// The sign-out button in the AppBar matters here specifically because
/// FirebaseAuth only holds one active session per device: signing in as
/// admin via AdminLoginScreen replaces whatever client/worker session
/// was previously active. Closing this screen with the back button
/// leaves that admin session signed in — use "Sign Out of Admin" to
/// actually end it (e.g. before handing the device to someone else, or
/// before logging back into a regular account for testing).
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out of Admin?'),
        content: const Text("You'll need to sign in again with the admin email and password to return here."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          title: const Text(
            'Tiro Admin',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900),
          ),
          iconTheme: const IconThemeData(color: AppColors.textPrimary),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: AppColors.textSecondary),
              tooltip: 'Sign Out of Admin',
              onPressed: () => _signOut(context),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Verifications'),
              Tab(text: 'Users'),
              Tab(text: 'Jobs'),
              Tab(text: 'Activity'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _OverviewTab(),
            _VerificationsTab(),
            _UsersTab(),
            _JobsTab(),
            _ActivityTab(),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// OVERVIEW
// ===========================================================================

class _OverviewTab extends StatefulWidget {
  const _OverviewTab();

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  late Future<Map<String, int>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = FirestoreService.getPlatformStats();
  }

  Future<void> _refresh() async {
    final next = FirestoreService.getPlatformStats();
    setState(() => _statsFuture = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, int>>(
        future: _statsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ListView(
              children: [
                const SizedBox(height: 80),
                Center(
                  child: Text(
                    'Could not load stats: ${snapshot.error}',
                    style: const TextStyle(color: AppColors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            );
          }
          final stats = snapshot.data ?? const {};
          return GridView.count(
            padding: const EdgeInsets.all(16),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              _StatCard(
                label: 'Total Workers',
                value: stats['totalWorkers'] ?? 0,
                icon: Icons.engineering_outlined,
                color: AppColors.primary,
              ),
              _StatCard(
                label: 'Total Clients',
                value: stats['totalClients'] ?? 0,
                icon: Icons.people_outline,
                color: AppColors.accent,
              ),
              _StatCard(
                label: 'Pending Verifications',
                value: stats['pendingVerifications'] ?? 0,
                icon: Icons.hourglass_empty,
                color: AppColors.warning,
              ),
              _StatCard(
                label: 'Total Jobs',
                value: stats['totalJobs'] ?? 0,
                icon: Icons.work_outline,
                color: AppColors.primary,
              ),
              _StatCard(
                label: 'Open Jobs',
                value: stats['openJobs'] ?? 0,
                icon: Icons.pending_actions_outlined,
                color: AppColors.accent,
              ),
              _StatCard(
                label: 'Completed Jobs',
                value: stats['completedJobs'] ?? 0,
                icon: Icons.check_circle_outline,
                color: AppColors.success,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          Text(
            '$value',
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w900),
          ),
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

// ===========================================================================
// VERIFICATIONS
// ===========================================================================

class _VerificationsTab extends StatelessWidget {
  const _VerificationsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchPendingVerifications(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Text('No pending verifications', style: TextStyle(color: AppColors.textMuted)),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final uid = docs[i].id;
            final data = docs[i].data();
            return _VerificationCard(
              uid: uid,
              fullName: data['fullName'] as String? ?? 'Unknown Worker',
              profession: data['profession'] as String? ?? data['category'] as String? ?? 'Not specified',
              location: data['location'] as String? ?? '—',
            );
          },
        );
      },
    );
  }
}

class _VerificationCard extends StatelessWidget {
  final String uid;
  final String fullName;
  final String profession;
  final String location;

  const _VerificationCard({
    required this.uid,
    required this.fullName,
    required this.profession,
    required this.location,
  });

  Future<void> _openReviewSheet(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => _VerificationReviewSheet(uid: uid, fullName: fullName),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminUserDetailScreen(uid: uid))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.warning.withValues(alpha: 0.15),
              child: Text(
                fullName.isNotEmpty ? fullName[0].toUpperCase() : '?',
                style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fullName, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('$profession · $location', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => _openReviewSheet(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              child: const Text('Review', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerificationReviewSheet extends StatefulWidget {
  final String uid;
  final String fullName;

  const _VerificationReviewSheet({required this.uid, required this.fullName});

  @override
  State<_VerificationReviewSheet> createState() => _VerificationReviewSheetState();
}

class _VerificationReviewSheetState extends State<_VerificationReviewSheet> {
  late Future<List<Map<String, dynamic>>> _docsFuture;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _docsFuture = FirestoreService.getVerificationDocuments(widget.uid);
  }

  Future<void> _decide(bool approved) async {
    setState(() => _submitting = true);
    try {
      await FirestoreService.setVerificationStatus(uid: widget.uid, approved: approved);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approved ? '${widget.fullName} was approved' : '${widget.fullName} was rejected'),
          backgroundColor: approved ? AppColors.success : AppColors.error,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.fullName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text('Submitted documents', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.45),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _docsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
                    );
                  }
                  final docs = snapshot.data ?? [];
                  if (docs.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('No documents on file', style: TextStyle(color: AppColors.textMuted)),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: docs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final docType = docs[i]['docType'] as String? ?? 'Document';
                      final imageUrl = docs[i]['imageUrl'] as String? ?? '';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            docType,
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: imageUrl.isNotEmpty
                                ? Image.network(imageUrl, height: 160, width: double.infinity, fit: BoxFit.cover)
                                : Container(
                                    height: 160,
                                    color: AppColors.background,
                                    alignment: Alignment.center,
                                    child: const Text('Could not load image', style: TextStyle(color: AppColors.textMuted)),
                                  ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _submitting ? null : () => _decide(false),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Reject', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submitting ? null : () => _decide(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Approve', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// USERS
// ===========================================================================

enum _UserFilter { all, workers, clients, suspended }

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  _UserFilter _filter = _UserFilter.all;
  String _search = '';

  bool _matchesFilter(Map<String, dynamic> data) {
    switch (_filter) {
      case _UserFilter.all:
        return true;
      case _UserFilter.workers:
        return data['role'] == 'worker';
      case _UserFilter.clients:
        return data['role'] == 'client';
      case _UserFilter.suspended:
        return data['status'] == 'suspended';
    }
  }

  bool _matchesSearch(Map<String, dynamic> data) {
    if (_search.trim().isEmpty) return true;
    final q = _search.trim().toLowerCase();
    final name = (data['fullName'] as String? ?? '').toLowerCase();
    final email = (data['email'] as String? ?? '').toLowerCase();
    return name.contains(q) || email.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search by name or email',
              prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _FilterChip(
                label: 'All',
                selected: _filter == _UserFilter.all,
                onTap: () => setState(() => _filter = _UserFilter.all),
              ),
              _FilterChip(
                label: 'Workers',
                selected: _filter == _UserFilter.workers,
                onTap: () => setState(() => _filter = _UserFilter.workers),
              ),
              _FilterChip(
                label: 'Clients',
                selected: _filter == _UserFilter.clients,
                onTap: () => setState(() => _filter = _UserFilter.clients),
              ),
              _FilterChip(
                label: 'Suspended',
                selected: _filter == _UserFilter.suspended,
                onTap: () => setState(() => _filter = _UserFilter.suspended),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirestoreService.watchAllUsers(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = (snapshot.data?.docs ?? [])
                  .where((d) => _matchesFilter(d.data()) && _matchesSearch(d.data()))
                  .toList();
              if (docs.isEmpty) {
                return const Center(child: Text('No users match', style: TextStyle(color: AppColors.textMuted)));
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final uid = docs[i].id;
                  final data = docs[i].data();
                  return _UserRow(
                    uid: uid,
                    fullName: data['fullName'] as String? ?? 'Unnamed',
                    email: data['email'] as String? ?? '—',
                    role: data['role'] as String? ?? 'client',
                    suspended: data['status'] == 'suspended',
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// A single row in the Users list. Tapping anywhere on the row (outside
/// the Suspend/Reactivate button) opens the full profile + analytics +
/// activity history screen for that user.
class _UserRow extends StatefulWidget {
  final String uid;
  final String fullName;
  final String email;
  final String role;
  final bool suspended;

  const _UserRow({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.role,
    required this.suspended,
  });

  @override
  State<_UserRow> createState() => _UserRowState();
}

class _UserRowState extends State<_UserRow> {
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

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminUserDetailScreen(uid: widget.uid))),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text(
                  widget.fullName.isNotEmpty ? widget.fullName[0].toUpperCase() : '?',
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.fullName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (widget.role == 'worker' ? AppColors.primary : AppColors.accent).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.role,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: widget.role == 'worker' ? AppColors.primary : AppColors.accent,
                            ),
                          ),
                        ),
                        if (widget.suspended) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                            child: const Text('suspended', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.error)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(widget.email, style: const TextStyle(color: AppColors.textMuted, fontSize: 11), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(
                      onPressed: _toggleSuspend,
                      child: Text(
                        widget.suspended ? 'Reactivate' : 'Suspend',
                        style: TextStyle(
                          color: widget.suspended ? AppColors.success : AppColors.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// JOBS
// ===========================================================================

class _JobsTab extends StatefulWidget {
  const _JobsTab();

  @override
  State<_JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<_JobsTab> {
  String _statusFilter = 'All';
  static const _statuses = ['All', 'Open', 'Scheduled', 'In Progress', 'Completed'];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const Text('Status:', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _statusFilter,
                dropdownColor: AppColors.surface,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                items: _statuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (v) => setState(() => _statusFilter = v ?? 'All'),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirestoreService.watchAllJobs(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = (snapshot.data?.docs ?? [])
                  .where((d) => _statusFilter == 'All' || d.data()['status'] == _statusFilter)
                  .toList();
              if (docs.isEmpty) {
                return const Center(child: Text('No jobs match', style: TextStyle(color: AppColors.textMuted)));
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final data = docs[i].data();
                  return _JobRow(
                    title: data['title'] as String? ?? 'Untitled job',
                    status: data['status'] as String? ?? 'Open',
                    location: data['location'] as String? ?? '—',
                    isUrgent: data['isUrgent'] as bool? ?? false,
                    createdAt: data['createdAt'] as Timestamp?,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _JobRow extends StatelessWidget {
  final String title;
  final String status;
  final String location;
  final bool isUrgent;
  final Timestamp? createdAt;

  const _JobRow({
    required this.title,
    required this.status,
    required this.location,
    required this.isUrgent,
    required this.createdAt,
  });

  Color get _statusColor {
    switch (status) {
      case 'Completed':
        return AppColors.success;
      case 'In Progress':
        return AppColors.warning;
      case 'Scheduled':
        return AppColors.accent;
      default:
        return AppColors.primary;
    }
  }

  String get _dateLabel {
    final date = createdAt?.toDate();
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isUrgent)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Text('🔴', style: TextStyle(fontSize: 11)),
                      ),
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('$location · $_dateLabel', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
            child: Text(status, style: TextStyle(color: _statusColor, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// ACTIVITY (live feed)
// ===========================================================================

class _ActivityTab extends StatelessWidget {
  const _ActivityTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchActivityLogs(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('No activity yet', style: TextStyle(color: AppColors.textMuted)));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) => ActivityTile(data: docs[i].data()),
        );
      },
    );
  }
}