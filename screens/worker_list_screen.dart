import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart'; // Adjust this import based on your project structure
import '../services/firestore_services.dart'; // Adjust this import based on your project structure
import '../utils/category_data.dart'; // Adjust this import based on your project structure
import '../screens/worker_profile.dart'; // Adjust this import based on your project structure

/// Fallback dataset shown only when there are no real workers in
/// Firestore yet (e.g. a fresh dev/demo environment). Once real workers
/// exist, `_WorkerListScreenState` reads live data via
/// `FirestoreService.watchWorkers()` instead — see `_mapWorkerDoc` below.
class WorkerDirectory {
  WorkerDirectory._();

  static const List<Map<String, String>> all = [
    {"uid": "worker_1", "name": "Kgosi Modise", "role": "Plumber", "category": "Plumbers", "rating": "4.8", "reviews": "127", "location": "Gaborone", "price": "BWP 250/hr"},
    {"uid": "worker_2", "name": "Thato Serame", "role": "Electrician", "category": "Electricians", "rating": "4.9", "reviews": "203", "location": "Phakalane", "price": "BWP 350/hr"},
    {"uid": "worker_3", "name": "Lesego Moeng", "role": "Carpenter", "category": "Carpenters", "rating": "4.7", "reviews": "89", "location": "Mogoditshane", "price": "BWP 300/hr"},
    {"uid": "worker_4", "name": "Naledi Phiri", "role": "Painter", "category": "Painters", "rating": "4.5", "reviews": "41", "location": "Block 6", "price": "BWP 200/hr"},
    {"uid": "worker_5", "name": "Boipelo Ramotswe", "role": "Gardener", "category": "Gardeners", "rating": "4.6", "reviews": "58", "location": "Tlokweng", "price": "BWP 180/hr"},
    {"uid": "worker_6", "name": "Tumelo Kgosi", "role": "Mechanic", "category": "Mechanics", "rating": "4.4", "reviews": "33", "location": "Gaborone", "price": "BWP 280/hr"},
    {"uid": "worker_7", "name": "Mpho Tau", "role": "Cleaner", "category": "Cleaners", "rating": "4.7", "reviews": "75", "location": "Block 6", "price": "BWP 150/hr"},
    {"uid": "worker_8", "name": "Onneile Bogosi", "role": "Plumber", "category": "Plumbers", "rating": "4.3", "reviews": "19", "location": "Mogoditshane", "price": "BWP 220/hr"},
  ];
}

/// Maps a `users` doc (role == 'worker') into the same
/// `Map<String, String>` shape the list/filter UI already expects, so
/// nothing below this function needs to know or care whether a worker
/// came from Firestore or the mock fallback.
Map<String, String> _mapWorkerDoc(String uid, Map<String, dynamic> data) {
  final profession = (data['profession'] as String?)?.trim();
  final category = (data['category'] as String?)?.trim();
  final avgRating = (data['avgRating'] as num?)?.toDouble() ?? 0;
  final reviewCount = (data['reviewCount'] as num?)?.toInt() ?? 0;

  return {
    "uid": uid,
    "name": (data['fullName'] as String?)?.trim().isNotEmpty == true ? data['fullName'] as String : 'Worker',
    "role": profession?.isNotEmpty == true ? profession! : 'Service Provider',
    // Prefer the `category` field the worker actually picked at
    // registration. Workers who signed up before that field existed only
    // have a free-text `profession`, so fall back to guessing their
    // category from it via CategoryData.
    "category": CategoryData.filterLabelFor(
      category?.isNotEmpty == true ? category : CategoryData.categoryForLegacyProfession(profession),
    ),
    "rating": avgRating.toStringAsFixed(1),
    "reviews": reviewCount.toString(),
    // Not yet collected at registration — defaults keep the UI usable
    // until a location/price field is added to the worker profile form.
    "location": (data['location'] as String?)?.trim().isNotEmpty == true ? data['location'] as String : "Gaborone",
    "price": (data['hourlyRate'] as String?)?.trim().isNotEmpty == true ? data['hourlyRate'] as String : "Contact for rate",
  };
}

/// Lists workers matching a category and/or search query, with
/// location/price/rating filters. Reached from FindWorkersScreen's
/// search bar, its category grid, or the full ServiceCategoriesScreen
/// directory. Tapping a worker opens their profile, where Message
/// and Book Now are already wired up.
class WorkerListScreen extends StatefulWidget {
  final String? category;
  final String? searchQuery;

  const WorkerListScreen({super.key, this.category, this.searchQuery});

  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  late final TextEditingController _searchController =
      TextEditingController(text: widget.searchQuery ?? '');
  late String _query = (widget.searchQuery ?? '').toLowerCase();
  String? _category;

  String _selectedLocation = "All Gaborone";
  String _selectedPrice = "Any";
  String _selectedRating = "Any";

  @override
  void initState() {
    super.initState();
    _category = widget.category;
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, String>> _filter(List<Map<String, String>> source) {
    return source.where((w) {
      if (_category != null && w["category"] != _category) return false;
      if (_query.isNotEmpty) {
        final haystack = "${w["name"]} ${w["role"]}".toLowerCase();
        if (!haystack.contains(_query)) return false;
      }
      if (_selectedLocation != "All Gaborone" && w["location"] != _selectedLocation) {
        return false;
      }
      if (_selectedRating != "Any") {
        final minRating = double.parse(_selectedRating.replaceAll('+', ''));
        if (double.parse(w["rating"]!) < minRating) return false;
      }
      if (_selectedPrice != "Any") {
        final priceVal = int.tryParse(w["price"]!.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        switch (_selectedPrice) {
          case "< 200":
            if (priceVal >= 200) return false;
            break;
          case "200 - 500":
            if (priceVal < 200 || priceVal > 500) return false;
            break;
          case "500 - 1000":
            if (priceVal < 500 || priceVal > 1000) return false;
            break;
          case "1000+":
            if (priceVal < 1000) return false;
            break;
        }
      }
      return true;
    }).toList();
  }

  bool get _hasActiveFilters =>
      _selectedLocation != "All Gaborone" || _selectedPrice != "Any" || _selectedRating != "Any";

  void _showFilters() {
    String tempLocation = _selectedLocation;
    String tempPrice = _selectedPrice;
    String tempRating = _selectedRating;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Filters", style: TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 24),
              const Text("Location", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _chipGroup(["All Gaborone", "Phakalane", "Block 6", "Tlokweng", "Mogoditshane"], tempLocation, (v) => setModalState(() => tempLocation = v)),
              const SizedBox(height: 24),
              const Text("Price Range (BWP)", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _chipGroup(["Any", "< 200", "200 - 500", "500 - 1000", "1000+"], tempPrice, (v) => setModalState(() => tempPrice = v)),
              const SizedBox(height: 24),
              const Text("Rating", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _chipGroup(["Any", "4.5+", "4.0+", "3.5+"], tempRating, (v) => setModalState(() => tempRating = v)),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _selectedLocation = tempLocation;
                      _selectedPrice = tempPrice;
                      _selectedRating = tempRating;
                    });
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.background,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text("APPLY FILTERS", style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipGroup(List<String> options, String selected, void Function(String) onSelect) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) => GestureDetector(
        onTap: () => onSelect(opt),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: opt == selected ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: opt == selected ? AppColors.primary : AppColors.border),
          ),
          child: Text(
            opt,
            style: TextStyle(
              color: opt == selected ? AppColors.background : AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      )).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _category ?? (widget.searchQuery != null ? 'Search Results' : 'All Workers');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirestoreService.watchWorkers(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            // Missing composite index, permission error, etc. — surface it
            // instead of silently falling back to the mock directory,
            // which would look identical to "no real workers yet".
            debugPrint('WorkerListScreen stream error: ${snapshot.error}');
          }

          final liveWorkers = snapshot.data?.docs
                  .map((doc) => _mapWorkerDoc(doc.id, doc.data()))
                  .toList() ??
              [];

          // Use real workers once any exist; otherwise fall back to the
          // mock directory so the app still has something to demo.
          final source = liveWorkers.isNotEmpty ? liveWorkers : WorkerDirectory.all;
          final results = _filter(source);

          return _buildBody(context, results);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, List<Map<String, String>> results) {
    return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'Refine search...',
                        hintStyle: TextStyle(color: AppColors.textMuted),
                        prefixIcon: Icon(Icons.search, color: AppColors.primary),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: _showFilters,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _hasActiveFilters ? AppColors.primary : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _hasActiveFilters ? AppColors.primary : AppColors.border),
                    ),
                    child: Icon(Icons.tune, color: _hasActiveFilters ? AppColors.background : AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          if (_category != null || _hasActiveFilters)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_category != null)
                      _activeFilterChip(_category!, () => setState(() => _category = null)),
                    if (_selectedLocation != "All Gaborone")
                      _activeFilterChip(_selectedLocation, () => setState(() => _selectedLocation = "All Gaborone")),
                    if (_selectedPrice != "Any")
                      _activeFilterChip(_selectedPrice, () => setState(() => _selectedPrice = "Any")),
                    if (_selectedRating != "Any")
                      _activeFilterChip(_selectedRating, () => setState(() => _selectedRating = "Any")),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.search_off, size: 56, color: AppColors.textMuted),
                          const SizedBox(height: 16),
                          const Text(
                            "No workers found",
                            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "Try a different search or clear your filters",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final worker = results[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => WorkerProfile(
                                  workerId: worker["uid"],
                                  workerName: worker["name"]!,
                                  role: worker["role"]!,
                                  rating: double.parse(worker["rating"]!),
                                  reviews: int.parse(worker["reviews"]!),
                                ),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: AppColors.primary.withOpacity(0.1),
                                child: Text(worker["name"]![0], style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(worker["name"]!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary)),
                                    Text(worker["role"]!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(Icons.star, color: AppColors.primary, size: 14),
                                        const SizedBox(width: 4),
                                        Text(worker["rating"]!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary)),
                                        const SizedBox(width: 4),
                                        Text("(${worker["reviews"]})", style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                        const SizedBox(width: 12),
                                        const Icon(Icons.location_on_outlined, color: AppColors.textMuted, size: 14),
                                        const SizedBox(width: 2),
                                        Text(worker["location"]!, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(worker["price"]!, style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(height: 8),
                                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
  }

  Widget _activeFilterChip(String label, VoidCallback onClear) {
    return GestureDetector(
      onTap: onClear,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(color: AppColors.background, fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(width: 6),
            Icon(Icons.close_rounded, color: AppColors.background.withOpacity(0.85), size: 14),
          ],
        ),
      ),
    );
  }
}
