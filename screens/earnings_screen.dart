import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
import '../screens/leave_review_screen.dart';

/// A single completed, paid piece of work — either a job (posted by a
/// client, quoted/assigned via the jobs+quotes flow) or a booking
/// (client booked this worker directly). Both collections feed the same
/// earnings history, chart, and stats, since both increment the same
/// `totalEarnings` / `completedJobsCount` fields on the worker's user
/// doc in FirestoreService.markJobCompleted / markBookingCompleted.
class _EarningsEntry {
  final String id;
  final String title;
  final String clientId;
  final String? clientName;
  final double amount;
  final DateTime? completedAt;

  const _EarningsEntry({
    required this.id,
    required this.title,
    required this.clientId,
    required this.clientName,
    required this.amount,
    required this.completedAt,
  });
}

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  static const _monthLabels = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  // Jobs don't store the client's name inline (only clientId), so names
  // are resolved lazily and cached here to avoid re-fetching the same
  // client on every rebuild. Bookings already carry clientName, so they
  // never need this.
  final Map<String, String> _clientNameCache = {};

  Future<void> _resolveClientName(String clientId) async {
    if (clientId.isEmpty || _clientNameCache.containsKey(clientId)) return;
    _clientNameCache[clientId] = ''; // placeholder so we don't fire duplicate lookups
    final data = await FirestoreService.getUserData(clientId);
    final name = (data?['fullName'] as String?)?.trim();
    _clientNameCache[clientId] = (name != null && name.isNotEmpty) ? name : 'Client';
    if (mounted) setState(() {});
  }

  List<_EarningsEntry> _mergeEntries(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> jobsSnap,
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> bookingsSnap,
  ) {
    final entries = <_EarningsEntry>[];

    for (final doc in jobsSnap.data?.docs ?? const []) {
      final data = doc.data();
      if (data['status'] != 'Completed') continue;
      final finalPrice = (data['finalPrice'] as num?)?.toDouble();
      if (finalPrice == null) continue;

      final clientId = data['clientId'] as String? ?? '';
      final cached = _clientNameCache[clientId];
      if (cached == null) {
        _resolveClientName(clientId);
      }

      final title = (data['title'] as String?)?.trim();
      entries.add(_EarningsEntry(
        id: doc.id,
        title: (title != null && title.isNotEmpty) ? title : 'Completed job',
        clientId: clientId,
        clientName: (cached != null && cached.isNotEmpty) ? cached : null,
        amount: finalPrice,
        completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      ));
    }

    for (final doc in bookingsSnap.data?.docs ?? const []) {
      final data = doc.data();
      if (data['status'] != 'Completed') continue;
      final finalPrice = (data['finalPrice'] as num?)?.toDouble();
      if (finalPrice == null) continue;

      final notes = (data['notes'] as String?)?.trim();
      entries.add(_EarningsEntry(
        id: doc.id,
        title: (notes != null && notes.isNotEmpty) ? notes : 'Booking',
        clientId: data['clientId'] as String? ?? '',
        clientName: data['clientName'] as String?,
        amount: finalPrice,
        completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      ));
    }

    entries.sort((a, b) {
      final ad = a.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.completedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });

    return entries;
  }

  /// Last 6 calendar months (oldest first, current month last), each
  /// paired with the sum of entries completed in that month.
  List<MapEntry<DateTime, double>> _monthlyBreakdown(List<_EarningsEntry> entries) {
    final now = DateTime.now();
    final months = List.generate(6, (i) {
      final monthsAgo = 5 - i;
      return DateTime(now.year, now.month - monthsAgo, 1);
    });

    return months.map((m) {
      final sum = entries.where((e) {
        final d = e.completedAt;
        return d != null && d.year == m.year && d.month == m.month;
      }).fold<double>(0, (acc, e) => acc + e.amount);
      return MapEntry(m, sum);
    }).toList();
  }

  void _showClientHistory(BuildContext context, _EarningsEntry payment, List<_EarningsEntry> allEntries) {
    final clientLabel = payment.clientName ?? 'Client';
    final history = allEntries.where((e) => e.clientId == payment.clientId && e.clientId.isNotEmpty).toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    child: Text(
                      clientLabel.isNotEmpty ? clientLabel[0] : '?',
                      style: const TextStyle(color: AppColors.primary, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(clientLabel, style: const TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w900)),
                        const Text("Gaborone", style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const Text("Job History with Client", style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Expanded(
                child: history.isEmpty
                    ? const Center(
                        child: Text("No other completed jobs with this client yet.", style: TextStyle(color: AppColors.textSecondary)),
                      )
                    : ListView(
                        controller: scrollController,
                        children: history
                            .map((e) => _buildHistoryItem(
                                  e.title,
                                  _formatFullDate(e.completedAt),
                                  "BWP ${e.amount.toStringAsFixed(0)}",
                                ))
                            .toList(),
                      ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => LeaveReviewScreen(
                          workerName: clientLabel,
                          serviceType: payment.title,
                          isRatingClient: true,                          jobOrBookingId: payment.id,                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.star_outline),
                  label: const Text("RATE THIS CLIENT"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.background,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryItem(String title, String date, String amount) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                Text(date, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Text(amount, style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  String _formatFullDate(DateTime? date) {
    if (date == null) return '';
    return '${date.day} ${_monthLabels[date.month - 1]} ${date.year}';
  }

  String _formatShortDate(DateTime? date) {
    if (date == null) return '';
    return '${date.day} ${_monthLabels[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirestoreService.currentUid;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.watchUser(uid),
        builder: (context, userSnap) {
          final userData = userSnap.data?.data();
          final totalEarnings = (userData?['totalEarnings'] as num?)?.toDouble() ?? 0;
          final completedJobsCount = (userData?['completedJobsCount'] as num?)?.toInt() ?? 0;
          final avgPerJob = completedJobsCount > 0 ? totalEarnings / completedJobsCount : 0;

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirestoreService.watchJobsForWorker(uid),
            builder: (context, jobsSnap) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirestoreService.watchBookingsForWorker(uid),
                builder: (context, bookingsSnap) {
                  final loading = jobsSnap.connectionState == ConnectionState.waiting ||
                      bookingsSnap.connectionState == ConnectionState.waiting;

                  final entries = _mergeEntries(jobsSnap, bookingsSnap);
                  final monthly = _monthlyBreakdown(entries);
                  final maxValue = monthly.map((m) => m.value).fold<double>(0, (a, b) => a > b ? a : b);
                  final thisYearTotal = entries
                      .where((e) => e.completedAt?.year == DateTime.now().year)
                      .fold<double>(0, (acc, e) => acc + e.amount);

                  final thisMonth = monthly.isNotEmpty ? monthly.last.value : 0.0;
                  final lastMonth = monthly.length > 1 ? monthly[monthly.length - 2].value : 0.0;
                  final double? pctChange = lastMonth > 0
                      ? ((thisMonth - lastMonth) / lastMonth * 100)
                      : (thisMonth > 0 ? null : 0);

                  final recentPayments = entries.take(10).toList();

                  return CustomScrollView(
                    slivers: [
                      SliverAppBar(
                        expandedHeight: 200,
                        pinned: true,
                        backgroundColor: AppColors.surface,
                        flexibleSpace: FlexibleSpaceBar(
                          background: Container(
                            padding: const EdgeInsets.fromLTRB(24, 60, 24, 20),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.primary, AppColors.primaryDark],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Text("Total Earnings", style: TextStyle(color: Colors.white, fontSize: 16)),
                                const SizedBox(height: 4),
                                Text(
                                  "BWP ${totalEarnings.toStringAsFixed(0)}",
                                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900),
                                ),
                                if (pctChange != null)
                                  Row(
                                    children: [
                                      Icon(
                                        pctChange >= 0 ? Icons.trending_up : Icons.trending_down,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "${pctChange >= 0 ? '+' : ''}${pctChange.toStringAsFixed(0)}% vs last month",
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _buildStatItem("$completedJobsCount", "Jobs Done", AppColors.primary),
                                  const SizedBox(width: 12),
                                  _buildStatItem("BWP ${avgPerJob.toStringAsFixed(0)}", "Avg/Job", AppColors.success),
                                  const SizedBox(width: 12),
                                  _buildStatItem("BWP ${thisYearTotal.toStringAsFixed(0)}", "This Year", AppColors.accent),
                                ],
                              ),
                              const SizedBox(height: 32),
                              const Text("Monthly Overview", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                              const SizedBox(height: 24),
                              Container(
                                height: 180,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: loading
                                    ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                                    : Row(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: monthly.map((m) {
                                          final now = DateTime.now();
                                          final isCurrent = m.key.year == now.year && m.key.month == now.month;
                                          final barHeight = maxValue > 0 ? (m.value / maxValue * 100) : 0.0;
                                          return Expanded(
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                Container(
                                                  height: barHeight,
                                                  margin: const EdgeInsets.symmetric(horizontal: 6),
                                                  decoration: BoxDecoration(
                                                    color: isCurrent ? AppColors.primary : AppColors.primary.withValues(alpha: 0.2),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  _monthLabels[m.key.month - 1],
                                                  style: TextStyle(
                                                    color: isCurrent ? AppColors.primary : AppColors.textSecondary,
                                                    fontSize: 12,
                                                    fontWeight: isCurrent ? FontWeight.w900 : FontWeight.normal,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ),
                              ),
                              const SizedBox(height: 32),
                              const Text("Recent Payments", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                              const SizedBox(height: 16),
                              if (loading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                                )
                              else if (recentPayments.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                    child: Text("No completed payments yet.", style: TextStyle(color: AppColors.textSecondary)),
                                  ),
                                )
                              else
                                ...recentPayments.map((payment) => _buildPaymentCard(context, payment, entries)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildStatItem(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentCard(BuildContext context, _EarningsEntry payment, List<_EarningsEntry> allEntries) {
    final clientLabel = payment.clientName ?? 'Client';
    return InkWell(
      onTap: () => _showClientHistory(context, payment, allEntries),
      borderRadius: BorderRadius.circular(16),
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
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.payments_outlined, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(payment.title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
                  Text("$clientLabel • ${_formatShortDate(payment.completedAt)}", style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text("BWP ${payment.amount.toStringAsFixed(0)}", style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text("Paid", style: TextStyle(color: AppColors.success, fontSize: 10, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}