import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart';
import '../utils/botswana_locations.dart';
import '../utils/category_data.dart';
import 'worker_list_screen.dart';
import 'leave_review_screen.dart';
import 'client_quote.dart';
import '../services/firestore_services.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        toolbarHeight: 80,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Explore Services',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
              ),
            ),
            Row(
              children: [
                const Icon(Icons.location_on, size: 14, color: AppColors.primary),
                const SizedBox(width: 4),
                Text(
                  'Gaborone, Botswana',
                  style: TextStyle(
                    color: AppColors.textSecondary.withValues(alpha: 0.8),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service Categories — embedded directly here (instead of the
            // old Quick Actions grid + horizontal Featured Services row)
            // so browsing/searching every real category is the primary
            // thing this screen does. Shows a capped 3x2 grid with a
            // "View All" toggle to reveal the rest in place.
            const _CategoriesSection(),

            const SizedBox(height: 32),

            // Browse All Workers — a direct route to every registered
            // worker with no category filter, now sitting below the
            // category grid since categories are the primary entry point.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WorkerListScreen()),
                  );
                },
                icon: const Icon(Icons.groups_outlined),
                label: const Text("Browse All Workers"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),

            const SizedBox(height: 40),

            // Recent Jobs Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Jobs',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BookingScreen()),
                    );
                  },
                  child: const Text('View All', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Recent Jobs — streams live from Firestore using the
            // current user's uid.
            //
            // Was a raw ad-hoc `.where('clientId', ...).orderBy('createdAt', ...)`
            // query built inline here — the same shape booking_screen.dart
            // already flags as needing a Firestore composite index. When
            // that index is missing (or the query fails for any other
            // reason), `snapshot.hasError` becomes true but this only ever
            // checked `!snapshot.hasData`, so a genuine failure looked
            // identical to "no jobs yet" and silently fell through to the
            // hardcoded sample cards below — meaning a client with real,
            // completed jobs could see fake placeholder data ("Leaking
            // Pipe Repair", etc.) instead of their own history, with
            // nothing on screen indicating anything was wrong. Now routed
            // through the shared FirestoreService.watchJobsForClient query
            // (used everywhere else jobs are read) with the error surfaced
            // explicitly, and the sample cards only ever show for a
            // confirmed, error-free empty result.
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirestoreService.watchJobsForClient(FirestoreService.currentUid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                  );
                }

                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Could not load your jobs: ${snapshot.error}',
                      style: const TextStyle(color: AppColors.error, fontSize: 12),
                    ),
                  );
                }

                if (snapshot.data!.docs.isEmpty) {
                  // Confirmed empty — no jobs posted yet — show sample
                  // placeholder cards as an onboarding nudge.
                  return Column(
                    children: [
                      _RecentJobCard(
                        title: 'Leaking Pipe Repair',
                        location: 'Gaborone Block 6',
                        budget: 'BWP 350',
                        icon: Icons.plumbing_outlined,
                        status: 'Completed',
                        workerName: 'Kgosi Modise',
                      ),
                      _RecentJobCard(
                        title: 'DB Box Tripping',
                        location: 'Phakalane Phase 2',
                        budget: 'BWP 450',
                        icon: Icons.electrical_services_outlined,
                        status: 'In Progress',
                      ),
                      _RecentJobCard(
                        title: 'Yard Cleaning',
                        location: 'Tlokweng',
                        budget: 'BWP 200',
                        icon: Icons.grass_outlined,
                        status: 'Pending',
                      ),
                    ],
                  );
                }

                return Column(
                  children: snapshot.data!.docs.take(5).map((doc) {
                    final data = doc.data();
                    // Was `data['description']` — the job's free-text
                    // description was being shown as if it were a price
                    // ("BWP <description text>"). Now prefers the actual
                    // agreed/final price once a quote's been accepted or
                    // the job's completed, falling back to the client's
                    // original posted budget.
                    final price = (data['finalPrice'] as num?)?.toDouble() ??
                        (data['agreedPrice'] as num?)?.toDouble() ??
                        (data['budget'] as num?)?.toDouble();
                    return _RecentJobCard(
                      jobId: doc.id,
                      title: data['title'] as String? ?? 'Job',
                      location: data['location'] as String? ?? '',
                      budget: price != null ? 'BWP ${price.toStringAsFixed(0)}' : '—',
                      icon: Icons.work_outline,
                      status: data['status'] as String? ?? 'Pending',
                      assignedWorkerId: data['assignedWorkerId'] as String?,
                      isUrgent: data['isUrgent'] == true,
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Embedded, searchable grid of every real service category — the same
/// data source (CategoryData) and card look as ServiceCategoriesScreen,
/// just living inline on the Home tab instead of behind a "View All" tap.
///
/// Shows a capped 3x2 grid (6 categories) by default with a "View All"
/// toggle to reveal the rest in place. Searching bypasses the cap so
/// every matching category is shown regardless of the collapsed state.
class _CategoriesSection extends StatefulWidget {
  const _CategoriesSection();

  @override
  State<_CategoriesSection> createState() => _CategoriesSectionState();
}

class _CategoriesSectionState extends State<_CategoriesSection> {
  static const int _collapsedLimit = 6;

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _showAll = false;

  List<String> get _filteredCategories {
    if (_query.trim().isEmpty) return CategoryData.categories;
    final q = _query.trim().toLowerCase();
    return CategoryData.categories.where((c) => c.toLowerCase().contains(q)).toList();
  }

  bool get _isSearching => _query.trim().isNotEmpty;

  List<String> get _visibleCategories {
    final filtered = _filteredCategories;
    if (_isSearching || _showAll) return filtered;
    return filtered.take(_collapsedLimit).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredCategories;
    final hasMore = !_isSearching && filtered.length > _collapsedLimit;

    final remainingCount = filtered.length - _collapsedLimit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Browse by Service',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            if (hasMore || (_showAll && !_isSearching))
              _ViewAllChip(
                expanded: _showAll,
                remainingCount: remainingCount > 0 ? remainingCount : 0,
                onTap: () => setState(() => _showAll = !_showAll),
              ),
          ],
        ),
        const SizedBox(height: 4),
        // Friendly lead-in — makes the search feel like an invitation
        // rather than a bare input field.
        Text(
          'What do you need help with today?',
          style: TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary.withValues(alpha: 0.85),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search for a service...',
              hintStyle: const TextStyle(color: AppColors.textMuted),
              prefixIcon: const Icon(Icons.search, color: AppColors.primary),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textMuted),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        filtered.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      const Text('🔍', style: TextStyle(fontSize: 36)),
                      const SizedBox(height: 12),
                      Text(
                        'Hmm, nothing called "$_query" yet',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Try another word, or browse the list below',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              )
            : GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.82,
                ),
                itemCount: _visibleCategories.length,
                itemBuilder: (context, index) => _CategoryCard(category: _visibleCategories[index]),
              ),
      ],
    );
  }
}

/// Small pill next to "Browse by Service" showing how many more
/// categories are hidden, e.g. "+6 more". Toggles between expanded
/// and collapsed states, flipping its label and icon accordingly.
class _ViewAllChip extends StatelessWidget {
  final bool expanded;
  final int remainingCount;
  final VoidCallback onTap;

  const _ViewAllChip({
    required this.expanded,
    required this.remainingCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                expanded ? 'Show Less' : '+$remainingCount more',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                size: 16,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final String category;

  const _CategoryCard({required this.category});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => WorkerListScreen(category: CategoryData.filterLabelFor(category))),
            );
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              _CategoryVisual(category: category),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        category,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.left,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Live worker count for this category, same as
                      // ServiceCategoriesScreen, so it reflects who's
                      // actually registered rather than a hardcoded number.
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .where('role', isEqualTo: 'worker')
                            .where('category', isEqualTo: category)
                            .snapshots(),
                        builder: (context, snapshot) {
                          final count = snapshot.data?.docs.length ?? 0;
                          return Text(
                            '$count Worker${count == 1 ? '' : 's'}',
                            style: const TextStyle(fontSize: 9, color: Colors.white70, fontWeight: FontWeight.bold),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-bleed background for a category card: the real photo when one
/// has been added to CategoryData.categoryImages, otherwise a tinted
/// color fill with a large centered icon — same fallback behavior as
/// ServiceCategoriesScreen's _CategoryVisual.
class _CategoryVisual extends StatelessWidget {
  final String category;

  const _CategoryVisual({required this.category});

  @override
  Widget build(BuildContext context) {
    final imagePath = CategoryData.imageFor(category);

    if (imagePath == null) {
      return _iconFallback();
    }

    return Image.asset(
      imagePath,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _iconFallback(),
    );
  }

  Widget _iconFallback() {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.12),
      child: Center(
        child: Icon(CategoryData.iconFor(category), size: 32, color: AppColors.primary),
      ),
    );
  }
}

class _RecentJobCard extends StatelessWidget {
  final String? jobId;
  final String title;
  final String location;
  final String budget;
  final IconData icon;
  final String status;
  final String? workerName;
  // Present for real (non-sample) completed jobs so the review flow can
  // look up the actual assigned worker's current name at tap time,
  // instead of relying on a name resolved (or not resolved) earlier.
  final String? assignedWorkerId;
  final bool isUrgent;

  const _RecentJobCard({
    this.jobId,
    required this.title,
    required this.location,
    required this.budget,
    required this.icon,
    required this.status,
    this.workerName,
    this.assignedWorkerId,
    this.isUrgent = false,
  });

  Future<void> _openReviewScreen(BuildContext context) async {
    // Sample placeholder cards pass a literal workerName directly and
    // have no assignedWorkerId — use it as-is. Real jobs only carry
    // assignedWorkerId (a uid), so their actual current name has to be
    // looked up; falling back to the sample-card literal here was the
    // bug — every real completed job silently misattributed its review
    // to that placeholder name instead of the worker who did the job.
    String resolvedName = workerName ?? 'Worker';
    if (assignedWorkerId != null) {
      final data = await FirestoreService.getUserData(assignedWorkerId!);
      resolvedName = (data?['fullName'] as String?) ?? resolvedName;
    }
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LeaveReviewScreen(
          workerName: resolvedName,
          serviceType: title,
          jobOrBookingId: jobId ?? 'sample',
          isRatingClient: false,
        ),
      ),
    );
  }

  VoidCallback? _onTapFor(BuildContext context) {
    if (status == 'Completed') {
      return () => _openReviewScreen(context);
    }

    // Sample placeholder cards (shown before the client has any live jobs)
    // don't have a real jobId, so there's nothing to open a quotes list for.
    if (jobId == null) return null;

    return () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ClientQuotesScreen(jobId: jobId!, jobTitle: title),
        ),
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _onTapFor(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: AppColors.primary, size: 24),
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
                                title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                if (isUrgent)
                                  Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.error),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Icon(Icons.bolt, size: 10, color: AppColors.error),
                                        SizedBox(width: 2),
                                        Text("URGENT", style: TextStyle(color: AppColors.error, fontSize: 9, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: status == 'Completed' ? AppColors.success.withValues(alpha: 0.1) : AppColors.warning.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      color: status == 'Completed' ? AppColors.success : AppColors.warning,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.location_on, size: 12, color: AppColors.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              location,
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(width: 8),
                            const Text('•', style: TextStyle(color: AppColors.textMuted)),
                            const SizedBox(width: 8),
                            Text(
                              budget,
                              style: const TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        if (status == 'Completed') ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Tap to rate worker',
                            style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}