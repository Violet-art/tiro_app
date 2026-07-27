import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart';
import '../screens/leave_review_screen.dart';
import '../services/firestore_services.dart' hide NotificationAudience;

/// Worker's view of everything coming their way: quote applications still
/// awaiting a client decision, direct booking requests, and jobs they've
/// been assigned (scheduled / in progress / completed).
///
/// This used to be backed by a hardcoded `_allJobs` list with fake ids
/// ("1", "2", "3", "4") — none of it was ever read from Firestore, which
/// is why nothing a client did (posting a job, sending a quote decision,
/// making a booking) ever showed up here. Everything below now streams
/// from the real `quotes`, `jobs`, and `bookings` collections.
///
/// Accepted / In Progress / Completed used to read ONLY from `jobs`
/// (via watchJobsForWorker), even though accepting a direct booking
/// (Pending tab's "Accept" button) only ever updates the `bookings`
/// document's status — no `jobs` doc is ever created for it. That meant
/// an accepted booking vanished from Pending and never reappeared
/// anywhere: not in Accepted, In Progress, or Completed. These three
/// tabs now merge both `jobs` and `bookings` streams, and the Start
/// Job / Mark as Completed actions dispatch to the matching
/// FirestoreService method depending on which collection the item
/// actually came from.
class MyJobsScreen extends StatefulWidget {
  final bool embedded;

  const MyJobsScreen({super.key, this.embedded = false});

  @override
  State<MyJobsScreen> createState() => _MyJobsScreenState();
}

/// Lightweight unified view of a card in the Accepted/In Progress/
/// Completed tabs, regardless of whether it originated from the `jobs`
/// collection (assigned via an accepted quote) or the `bookings`
/// collection (a direct booking request the worker accepted).
class _WorkItem {
  final String id;
  final String source; // 'job' or 'booking'
  final String title;
  final String subtitle;
  final String? price;
  final String? clientId;

  const _WorkItem({
    required this.id,
    required this.source,
    required this.title,
    required this.subtitle,
    this.price,
    this.clientId,
  });
}

class _MyJobsScreenState extends State<MyJobsScreen> {
  String _selectedTab = "Pending";
  final List<String> _tabs = const ["Pending", "Accepted", "In Progress", "Completed"];

  String get _uid => FirestoreService.currentUid;

  // Maps a status string to its accent color, reused by the card's left
  // stripe and its status chip so the two always agree. 'Pending' also
  // doubles as the color for the Pending tab's mixed quotes+bookings list.
  static const Map<String, Color> _statusColors = {
    'Pending': Color(0xFFEF9F27),
    'Scheduled': Color(0xFF378ADD),
    'In Progress': Color(0xFF639922),
    'Completed': Color(0xFF1D9E75),
  };

  Color _statusColor(String status) => _statusColors[status] ?? AppColors.textMuted;

  Widget _statusChip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  void _markAsCompleted(_WorkItem item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Job Completed?", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
        content: Text(
          "Would you like to mark \"${item.title}\" as completed and move it to your history?",
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (item.source == 'job') {
                FirestoreService.markJobCompleted(item.id);
              } else {
                FirestoreService.markBookingCompleted(item.id);
              }
              setState(() => _selectedTab = "Completed");
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Job moved to History. You can now rate the client!"), backgroundColor: AppColors.success),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("Confirm"),
          ),
        ],
      ),
    );
  }

  Future<void> _startWork(_WorkItem item) async {
    if (item.source == 'job') {
      await FirestoreService.markJobInProgress(item.id);
    } else {
      await FirestoreService.markBookingInProgress(item.id);
    }
  }

  Widget _pendingCountBadge(bool onSelectedTab) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchMyQuotes(_uid),
      builder: (context, quoteSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.watchBookingsForWorker(_uid),
          builder: (context, bookingSnap) {
            final pendingQuotes = (quoteSnap.data?.docs ?? []).where((d) => (d.data()['status'] as String?) == 'pending').length;
            final openBookings = (bookingSnap.data?.docs ?? []).where((d) => (d.data()['status'] as String?) == 'Open').length;
            final count = pendingQuotes + openBookings;
            if (count == 0) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: onSelectedTab ? AppColors.textPrimary.withValues(alpha: 0.2) : AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: onSelectedTab ? AppColors.textPrimary : AppColors.error),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final tab = _tabs[index];
            final selected = tab == _selectedTab;
            return GestureDetector(
              onTap: () => setState(() => _selectedTab = tab),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: selected ? AppColors.primary : AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tab,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (tab == "Pending") _pendingCountBadge(selected),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _emptyState(String label) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.work_off_outlined, size: 64, color: AppColors.textMuted),
            const SizedBox(height: 16),
            Text("No $label", style: const TextStyle(color: AppColors.textSecondary, fontSize: 16)),
          ],
        ),
      );

  Widget _card({required Widget child, required String status}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: _statusColor(status)),
              Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 14), child: child)),
            ],
          ),
        ),
      );

  // subtitleIcon lets each card pick a location pin vs a calendar glyph,
  // rather than always showing plain gray text with no visual anchor.
  Widget _cardHeader(String title, String subtitle, String status, {String? price, IconData subtitleIcon = Icons.place_outlined}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _statusChip(status),
            if (price != null) Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary)),
          ],
        ),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary)),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(subtitleIcon, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Expanded(child: Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------------
  // PENDING: quotes I've sent that are still awaiting a client decision,
  // plus direct booking requests a client sent me that I haven't
  // responded to yet.
  // --------------------------------------------------------------------
  Widget _buildPendingTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchMyQuotes(_uid),
      builder: (context, quoteSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.watchBookingsForWorker(_uid),
          builder: (context, bookingSnap) {
            if (quoteSnap.connectionState == ConnectionState.waiting || bookingSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.primary));
            }

            if (quoteSnap.hasError || bookingSnap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load pending items: ${quoteSnap.error ?? bookingSnap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                ),
              );
            }

            final pendingQuotes = (quoteSnap.data?.docs ?? []).where((d) => (d.data()['status'] as String?) == 'pending').toList();
            final openBookings = (bookingSnap.data?.docs ?? []).where((d) => (d.data()['status'] as String?) == 'Open').toList();

            if (pendingQuotes.isEmpty && openBookings.isEmpty) return _emptyState("pending applications");

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (final doc in openBookings)
                  _card(
                    status: 'Pending',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardHeader(
                          "Booking Request",
                          (doc.data()['notes'] as String?)?.trim().isNotEmpty == true ? doc.data()['notes'] as String : 'A client wants to book you',
                          'Pending',
                          subtitleIcon: Icons.calendar_today_outlined,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => FirestoreService.acceptBooking(doc.id),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, padding: const EdgeInsets.symmetric(vertical: 12)),
                                child: const Text("Accept"),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => FirestoreService.declineBooking(doc.id),
                                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error), padding: const EdgeInsets.symmetric(vertical: 12)),
                                child: const Text("Decline"),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                for (final doc in pendingQuotes)
                  _card(
                    status: 'Pending',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardHeader(
                          doc.data()['jobTitle'] as String? ?? 'Job',
                          'Quote sent • awaiting client response',
                          'Pending',
                          price: 'BWP ${(doc.data()['price'] as num?)?.toStringAsFixed(0) ?? '—'}',
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // --------------------------------------------------------------------
  // ACCEPTED / IN PROGRESS / COMPLETED: jobs assigned to me via an
  // accepted quote, merged with direct bookings I've accepted — both
  // use the same status vocabulary ('Scheduled', 'In Progress',
  // 'Completed'), so they share one unified list per tab.
  // --------------------------------------------------------------------
  Widget _buildJobsTab(String status) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchJobsForWorker(_uid),
      builder: (context, jobSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.watchBookingsForWorker(_uid),
          builder: (context, bookingSnap) {
            if (jobSnap.connectionState == ConnectionState.waiting || bookingSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.primary));
            }

            if (jobSnap.hasError || bookingSnap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load $status jobs: ${jobSnap.error ?? bookingSnap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                ),
              );
            }

            final jobItems = (jobSnap.data?.docs ?? [])
                .where((d) => (d.data()['status'] as String?) == status)
                .map((d) {
              final data = d.data();
              final location = data['location'] as String?;
              return _WorkItem(
                id: d.id,
                source: 'job',
                title: data['title'] as String? ?? 'Job',
                subtitle: (location?.isNotEmpty ?? false) ? location! : 'Location not specified',
                price: (data['finalPrice'] as num?)?.toStringAsFixed(0) != null ? 'BWP ${(data['finalPrice'] as num).toStringAsFixed(0)}' : null,
                clientId: data['clientId'] as String?,
              );
            });

            final bookingItems = (bookingSnap.data?.docs ?? [])
                .where((d) => (d.data()['status'] as String?) == status)
                .map((d) {
              final data = d.data();
              final notes = (data['notes'] as String?)?.trim();
              final dateTs = data['date'] as Timestamp?;
              final dateStr = dateTs != null
                  ? '${dateTs.toDate().day.toString().padLeft(2, '0')}/${dateTs.toDate().month.toString().padLeft(2, '0')}'
                  : '';
              final timeStr = data['time'] as String? ?? '';
              final schedule = [dateStr, timeStr].where((s) => s.isNotEmpty).join(' • ');

              return _WorkItem(
                id: d.id,
                source: 'booking',
                title: (notes?.isNotEmpty ?? false) ? notes! : 'Direct Booking',
                subtitle: schedule.isNotEmpty ? schedule : 'No date set',
                price: null,
                clientId: data['clientId'] as String?,
              );
            });

            final items = [...jobItems, ...bookingItems];
            if (items.isEmpty) return _emptyState("${status.toLowerCase()} jobs");

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];

                return _card(
                  status: status,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _cardHeader(
                        item.title,
                        item.subtitle,
                        status,
                        price: item.price,
                        subtitleIcon: item.source == 'booking' ? Icons.calendar_today_outlined : Icons.place_outlined,
                      ),
                      if (status == 'Scheduled') ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _startWork(item),
                            icon: const Icon(Icons.play_arrow_outlined, size: 18),
                            label: const Text("Start Job"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                      if (status == 'In Progress') ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _markAsCompleted(item),
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text("Mark as Completed"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                      if (status == 'Completed') ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: item.clientId == null
                                ? null
                                : () async {
                                    final clientDoc = await FirestoreService.getUserData(item.clientId!);
                                    final clientName = clientDoc?['fullName'] as String? ?? 'Client';
                                    if (!context.mounted) return;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => LeaveReviewScreen(workerName: clientName, serviceType: item.title, jobOrBookingId: item.id, isRatingClient: true)),
                                    );
                                  },
                            icon: const Icon(Icons.star_outline, size: 18),
                            label: const Text("Rate Client"),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        _tabBar(),
        Expanded(
          child: switch (_selectedTab) {
            "Pending" => _buildPendingTab(),
            "Accepted" => _buildJobsTab("Scheduled"),
            "In Progress" => _buildJobsTab("In Progress"),
            _ => _buildJobsTab("Completed"),
          },
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: widget.embedded
          ? AppBar(
              backgroundColor: AppColors.surface,
              elevation: 0,
              title: const Text("My Jobs", style: TextStyle(fontWeight: FontWeight.bold)),
              automaticallyImplyLeading: false,
            )
          : AppBar(
              backgroundColor: AppColors.surface,
              elevation: 0,
              title: const Text("My Jobs", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
      body: SafeArea(child: content),
    );
  }
}