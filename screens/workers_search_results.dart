import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../utils/category_data.dart';
import '../screens/notification_screen.dart';
import 'service_categories.dart';
import 'worker_list_screen.dart';

class FindWorkersScreen extends StatefulWidget {
  const FindWorkersScreen({super.key});

  @override
  State<FindWorkersScreen> createState() => _FindWorkersScreenState();
}

class _FindWorkersScreenState extends State<FindWorkersScreen> {
  // A curated shortlist of categories for this preview grid ("View All"
  // goes to ServiceCategoriesScreen for the full list). These are now
  // canonical CategoryData keys (e.g. 'Plumbing') rather than a separate
  // hardcoded set of filter labels ('Plumbers') — that mismatch is what
  // kept this screen from ever picking up CategoryData.categoryImages,
  // since it never referenced CategoryData at all.
  static const List<String> _featuredCategories = [
    'Plumbing',
    'Electrical',
    'Painting',
    'Carpentry',
    'Gardening',
    'Mechanics',
  ];

  final TextEditingController _searchController = TextEditingController();

  void _goToResults({String? category, String? query}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkerListScreen(category: category, searchQuery: query),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text("Find Workers", style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NotificationsScreen(embedded: false, audience: NotificationAudience.client),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search bar — submitting (or tapping the icon) takes you to
            // the results screen rather than filtering this page in place.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.onyxSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.onyxBorder),
              ),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: AppColors.textPrimary),
                textInputAction: TextInputAction.search,
                onSubmitted: (value) {
                  if (value.trim().isEmpty) return;
                  _goToResults(query: value.trim());
                },
                decoration: InputDecoration(
                  hintText: 'Search for workers or services...',
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  prefixIcon: GestureDetector(
                    onTap: () {
                      final value = _searchController.text.trim();
                      if (value.isNotEmpty) _goToResults(query: value);
                    },
                    child: const Icon(Icons.search, color: AppColors.primary),
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Browse by Service",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ServiceCategoriesScreen()),
                    );
                  },
                  child: const Text("View All", style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _featuredCategories.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1,
              ),
              itemBuilder: (context, index) {
                final category = _featuredCategories[index];
                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.onyxSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.onyxBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      // Tapping a category goes straight to the results screen
                      // listing every worker under it. Pass the actual filter
                      // label (e.g. 'Plumbers') that WorkerListScreen expects,
                      // derived from CategoryData so it always matches how
                      // workers are actually tagged.
                      onTap: () => _goToResults(category: CategoryData.filterLabelFor(category)),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _CategoryVisual(category: category),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black87],
                                ),
                              ),
                              child: Text(
                                CategoryData.filterLabelFor(category),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _goToResults(),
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
          ],
        ),
      ),
    );
  }
}

/// Full-bleed background for a category card: the real photo when one
/// has been added to CategoryData.categoryImages, filling the entire
/// card; otherwise a tinted color fill with a large centered icon so
/// categories without a photo yet still look intentional rather than
/// broken.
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
        child: Icon(CategoryData.iconFor(category), color: AppColors.primary, size: 32),
      ),
    );
  }
}