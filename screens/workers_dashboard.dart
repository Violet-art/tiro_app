import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../screens/notification_screen.dart';
import 'submit_quote_screen.dart';
import 'earnings_screen.dart';
import 'workers_job.dart';
import '../services/firestore_services.dart' hide NotificationAudience;
import '../services/location_service.dart';
import '../utils/geo_utils.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'reviews_screen.dart';
import '../utils/time_ago.dart';


class WorkerDashboard extends StatefulWidget {
  const WorkerDashboard({super.key});

  @override
  State<WorkerDashboard> createState() => _WorkerDashboardState();
}

class _WorkerDashboardState extends State<WorkerDashboard> {
  String availability = "available";

  /// The signed-in worker's real display name, loaded from their `users`
  /// doc — replaces the old static "Kgosi Modise!" greeting.
  String? _fullName;

  // Worker's own current position, used to sort the open-jobs feed by
  // distance. Best-effort: if the worker never grants location
  // permission (or it fails for any reason), this just stays null and
  // the feed falls back to newest-first, same as before this feature
  // existed — location is never a hard requirement to browse jobs.
  double? _myLat;
  double? _myLon;

  @override
  void initState() {
    super.initState();
    _loadFullName();
    _loadMyLocation();
  }

  Future<void> _loadMyLocation() async {
    final position = await LocationService.getCurrentPosition();
    if (position == null || !mounted) return;
    setState(() {
      _myLat = position.latitude;
      _myLon = position.longitude;
    });
  }

  Future<void> _loadFullName() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final name = (data?['fullName'] as String?)?.trim();
      if (mounted && name != null && name.isNotEmpty) {
        setState(() => _fullName = name);
      }
    } catch (_) {
      // Non-fatal — greeting just falls back to a generic label.
    }
  }

  final Map<String, Map<String, Object>> statusConfig = {
    "available": {"text": "Available", "color": AppColors.success},
    "busy": {"text": "Busy", "color": AppColors.warning},
    "offline": {"text": "Offline", "color": AppColors.textSecondary},
  };

  void cycleAvailability() {
    setState(() {
      if (availability == "available") {
        availability = "busy";
      } else if (availability == "busy") {
        availability = "offline";
      } else {
        availability = "available";
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = statusConfig[availability]!;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Worker Console",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Welcome back, ${_fullName ?? 'Worker'}!",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => NotificationsScreen(embedded: false, audience: NotificationAudience.worker)),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (status["color"] as Color).withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.circle,
                                size: 12,
                                color: status["color"] as Color,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Current Status",
                                  style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  status["text"] as String,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: cycleAvailability,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white38),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                "UPDATE",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => await Future.delayed(const Duration(seconds: 1)),
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    // Stat cards (2x2 grid) — see _StatsGrid below.
                    _StatsGrid(fullName: _fullName),

                    const SizedBox(height: 32),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "New Requests",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const MyJobsScreen(embedded: false)),
                            );
                          },
                          child: const Text("View All", style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    StreamBuilder<Set<String>>(
                      stream: FirestoreService.watchHiddenJobIds(FirestoreService.currentUid),
                      builder: (context, hiddenSnapshot) {
                        final hiddenIds = hiddenSnapshot.data ?? const <String>{};

                        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: FirestoreService.watchOpenJobs(),
                          builder: (context, snapshot) {
                            List<_JobRequest> requests = [];

                            if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                              requests = snapshot.data!.docs
                                  .where((doc) => !hiddenIds.contains(doc.id))
                                  .map((doc) {
                                final data = doc.data();
                                final jobLat = (data['latitude'] as num?)?.toDouble();
                                final jobLon = (data['longitude'] as num?)?.toDouble();
                                String? distanceLabel;
                                double? distanceKm;
                                if (_myLat != null && _myLon != null && jobLat != null && jobLon != null) {
                                  distanceKm = GeoUtils.distanceKm(lat1: _myLat!, lon1: _myLon!, lat2: jobLat, lon2: jobLon);
                                  distanceLabel = GeoUtils.format(distanceKm);
                                }
                                final budgetValue = (data['budget'] as num?)?.toDouble();
                                final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
                                final expiresAt = (data['expiresAt'] as Timestamp?)?.toDate();
                                return _JobRequest(
                                  fields: {
                                    "id": doc.id,
                                    "client": "Client",
                                    "service": data["title"] as String? ?? "Job",
                                    "location": data["location"] as String? ?? "",
                                    "budget": budgetValue != null ? "BWP ${budgetValue.toStringAsFixed(0)}" : "Not specified",
                                    if (distanceLabel != null) "distance": distanceLabel,
                                  },
                                  distanceKm: distanceKm,
                                  createdAt: createdAt,
                                  expiresAt: expiresAt,
                                );
                              }).toList();

                              requests.sort((a, b) {
                                final da = a.distanceKm;
                                final db = b.distanceKm;
                                if (da == null && db == null) return 0;
                                if (da == null) return 1;
                                if (db == null) return -1;
                                return da.compareTo(db);
                              });
                            }

                            if (requests.isEmpty) {
                              return Container(
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: AppColors.onyxSurface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.onyxBorder),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.inbox_outlined, size: 48, color: AppColors.textMuted),
                                    const SizedBox(height: 16),
                                    const Text(
                                      "No new requests at the moment",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              );
                            }

                            return Column(
                              children: requests.map((req) => _RequestCard(
                                    request: req.fields,
                                    distanceLabel: req.fields["distance"],
                                    createdAt: req.createdAt,
                                    expiresAt: req.expiresAt,
                                    onQuote: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => SubmitQuoteScreen(
                                            jobTitle: req.fields["service"]!,
                                            jobId: req.fields["id"] ?? '',
                                            budgetHint: req.fields["budget"],
                                          ),
                                        ),
                                      );
                                    },
                                    onDecline: () {
                                      final id = req.fields["id"];
                                      if (id != null) {
                                        FirestoreService.hideJobForWorker(
                                          FirestoreService.currentUid,
                                          id,
                                        );
                                      }
                                    },
                                    // Removes the card from just this worker's
                                    // feed — the job itself is untouched, so
                                    // other workers still see and can quote on
                                    // it. Only offered for real Firestore jobs.
                                    onDismiss: req.fields["id"] == null
                                        ? null
                                        : () => FirestoreService.hideJobForWorker(
                                              FirestoreService.currentUid,
                                              req.fields["id"]!,
                                            ),
                                  )).toList(),
                            );
                          },
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    // Earnings Summary Link
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EarningsScreen()),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.onyxSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.onyxBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.bar_chart, color: AppColors.primary),
                            ),
                            const SizedBox(width: 16),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Earnings Overview",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    "View detailed payment history",
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The 2x2 stat grid at the top of the dashboard. Rating and lifetime
/// completed-job count come straight off the worker's `users` doc
/// (`avgRating`, `completedJobsCount` — maintained by addReview and
/// markJobCompleted/markBookingCompleted respectively). Active-job count
/// and this-month earnings are tallied client-side from the same
/// jobs+bookings streams the earnings screen and My Jobs tab use, so all
/// three screens agree on what "active" and "completed" mean.
class _StatsGrid extends StatelessWidget {
  final String? fullName;

  const _StatsGrid({this.fullName});

  @override
  Widget build(BuildContext context) {
    final uid = FirestoreService.currentUid;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchUser(uid),
      builder: (context, userSnap) {
        final userData = userSnap.data?.data();
        final avgRating = (userData?['avgRating'] as num?)?.toDouble() ?? 0;
        final completedCount = (userData?['completedJobsCount'] as num?)?.toInt() ?? 0;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.watchJobsForWorker(uid),
          builder: (context, jobsSnap) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirestoreService.watchBookingsForWorker(uid),
              builder: (context, bookingsSnap) {
                int activeCount = 0;
                double thisMonthTotal = 0;
                final now = DateTime.now();

                void tally(QuerySnapshot<Map<String, dynamic>>? snap) {
                  for (final doc in snap?.docs ?? const []) {
                    final data = doc.data();
                    final status = data['status'] as String?;
                    if (status == 'Scheduled' || status == 'In Progress') {
                      activeCount++;
                    } else if (status == 'Completed') {
                      final completedAt = (data['completedAt'] as Timestamp?)?.toDate();
                      final finalPrice = (data['finalPrice'] as num?)?.toDouble() ?? 0;
                      if (completedAt != null && completedAt.year == now.year && completedAt.month == now.month) {
                        thisMonthTotal += finalPrice;
                      }
                    }
                  }
                }

                tally(jobsSnap.data);
                tally(bookingsSnap.data);

                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: 1.5,
                  children: [
                    _StatCard(
                      icon: Icons.work_outline,
                      color: AppColors.accent,
                      value: "$activeCount",
                      label: "Active Jobs",
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MyJobsScreen(embedded: false)),
                        );
                      },
                    ),
                    _StatCard(
                      icon: Icons.check_circle_outline,
                      color: AppColors.success,
                      value: "$completedCount",
                      label: "Completed",
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MyJobsScreen(embedded: false)),
                        );
                      },
                    ),
                    _StatCard(
                      icon: Icons.account_balance_wallet_outlined,
                      color: AppColors.primary,
                      value: "BWP ${thisMonthTotal.toStringAsFixed(0)}",
                      label: "This Month",
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EarningsScreen()),
                        );
                      },
                    ),
                    _StatCard(
                      icon: Icons.star_outline,
                      color: AppColors.warning,
                      value: avgRating > 0 ? avgRating.toStringAsFixed(1) : "—",
                      label: "Rating",
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => MyReviewsScreen(workerName: fullName ?? "Worker")),
                        );
                      },
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _JobRequest {
  final Map<String, String> fields;
  final double? distanceKm;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  const _JobRequest({
    required this.fields,
    this.distanceKm,
    this.createdAt,
    this.expiresAt,
  });
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback onTap;

  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.onyxSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.onyxBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final Map<String, String> request;
  final String? distanceLabel;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final VoidCallback onQuote;
  final VoidCallback onDecline;
  // Null only if we somehow don't have a real job id to hide.
  final VoidCallback? onDismiss;

  const _RequestCard({
    required this.request,
    this.distanceLabel,
    this.createdAt,
    this.expiresAt,
    required this.onQuote,
    required this.onDecline,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final expiry = expiryFor(expiresAt);
    final isExpired = expiry.state == JobExpiryState.expired;
    final postedLabel = postedAgo(createdAt);

    Color expiryColor;
    switch (expiry.state) {
      case JobExpiryState.expired:
        expiryColor = AppColors.error;
        break;
      case JobExpiryState.soon:
        expiryColor = AppColors.warning;
        break;
      case JobExpiryState.fresh:
        expiryColor = AppColors.success;
        break;
      case JobExpiryState.unknown:
        expiryColor = AppColors.textMuted;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.onyxSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.onyxBorder),
      ),
      child: Opacity(
        opacity: isExpired ? 0.6 : 1,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    request["service"]!,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (onDismiss != null)
                  InkWell(
                    onTap: onDismiss,
                    borderRadius: BorderRadius.circular(14),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.close, size: 18, color: AppColors.textMuted),
                    ),
                  ),
              ],
            ),
            if (postedLabel.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                postedLabel,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
            if (expiry.label.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: expiryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  expiry.label,
                  style: TextStyle(color: expiryColor, fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  request["client"]!,
                  style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.location_on_outlined, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  request["location"]!,
                  style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                ),
                if (distanceLabel != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      distanceLabel!,
                      style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              "Budget: ${request["budget"]}",
              style: const TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 20),
            if (isExpired)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textMuted,
                    side: const BorderSide(color: AppColors.onyxBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text("No longer accepting quotes", style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onDecline,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text("DECLINE", style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onQuote,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onyx,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text("SEND QUOTE", style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
          ],
          ),
        ),
      ),
    );
  }
}