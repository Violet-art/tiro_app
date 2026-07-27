import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
import '../screens/chat_screen.dart';
import '../utils/botswana_locations.dart';

class WorkerProfile extends StatefulWidget {
  /// Real uid for this worker, when known. Required for chat and quotes
  /// to reliably reach the right person, and to load their real profile
  /// (bio, skills, portfolio, verification, rating). Optional only for
  /// backward compatibility with call sites still using mock/demo data
  /// — those fall back to the constructor's rating/reviews/role.
  final String? workerId;
  final String workerName;
  final String role;
  final double rating;
  final int reviews;

  const WorkerProfile({
    super.key,
    this.workerId,
    this.workerName = "Worker",
    this.role = "Service Provider",
    this.rating = 0,
    this.reviews = 0,
  });

  @override
  State<WorkerProfile> createState() => _WorkerProfileState();
}

class _WorkerProfileState extends State<WorkerProfile> {
  // Real profile fields (bio, skills, location, experience, rating,
  // verification) loaded from users/{workerId} — this used to all be
  // string-literal placeholders ("I am a certified professional
  // plumber...", a fixed skills list, "8 Years", always-verified) with
  // no connection to what the worker actually entered on their own
  // Account screen.
  Map<String, dynamic>? _profileData;
  bool _loadingProfile = true;

  // Portfolio photos upload to Storage under portfolio_photos/{uid}/... —
  // each users/{uid}/portfolio_photos subcollection doc holds an
  // `imageUrl` field (see addPortfolioPhoto in firestore_services.dart).
  List<String> _portfolioPhotoUrls = [];
  bool _loadingPhotos = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPortfolio();
  }

  Future<void> _loadProfile() async {
    if (widget.workerId == null) {
      setState(() => _loadingProfile = false);
      return;
    }
    try {
      final data = await FirestoreService.getWorkerProfile(widget.workerId!);
      if (mounted) setState(() { _profileData = data; _loadingProfile = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _loadPortfolio() async {
    if (widget.workerId == null) {
      setState(() => _loadingPhotos = false);
      return;
    }
    try {
      final snapshot = await FirestoreService.watchPortfolioPhotos(widget.workerId!).first;
      final urls = snapshot.docs
          .map((doc) => doc.data()['imageUrl'] as String?)
          .whereType<String>()
          .toList();
      if (mounted) setState(() { _portfolioPhotoUrls = urls; _loadingPhotos = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingPhotos = false);
    }
  }

  // ---- Derived display values -----------------------------------------
  // Fall back to the constructor defaults only when there's no workerId
  // to load a real profile for (legacy/demo call sites).
  String? get _bio => _profileData?['bio'] as String?;
  List<String> get _skills => (_profileData?['skills'] as List?)?.cast<String>() ?? [];
  String get _location => (_profileData?['location'] as String?)?.trim().isNotEmpty == true
      ? _profileData!['location'] as String
      : 'Location not set';
  int? get _experienceYears => (_profileData?['experienceYears'] as num?)?.toInt();
  int get _completedJobsCount => (_profileData?['completedJobsCount'] as num?)?.toInt() ?? 0;
  double get _avgRating => _profileData != null ? (_profileData?['avgRating'] as num?)?.toDouble() ?? 0 : widget.rating;
  int get _ratingCount => _profileData != null ? (_profileData?['ratingCount'] as num?)?.toInt() ?? 0 : widget.reviews;
  bool get _isVerified => _profileData?['verificationStatus'] == 'approved';
  String get _displayRole => (_profileData?['profession'] as String?)?.trim().isNotEmpty == true
      ? _profileData!['profession'] as String
      : widget.role;
  String? get _profilePhotoUrl {
    final url = _profileData?['profileImage'] as String?;
    return (url != null && url.isNotEmpty) ? url : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: AppColors.surface,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.surface,
                        backgroundImage: _profilePhotoUrl != null ? NetworkImage(_profilePhotoUrl!) : null,
                        child: _profilePhotoUrl == null
                            ? Text(
                                widget.workerName[0],
                                style: const TextStyle(fontSize: 40, color: AppColors.primary, fontWeight: FontWeight.bold),
                              )
                            : null,
                      ),
                      // A worker's verification status is the single most
                      // decision-relevant fact on this screen — pinning it
                      // directly on the avatar means a client sees it before
                      // reading a single word, instead of hunting for a
                      // small inline icon next to the name.
                      if (_isVerified)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                              child: const Icon(Icons.check, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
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
                  Text(
                    widget.workerName,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(_displayRole, style: const TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                      if (_isVerified) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            "Verified",
                            style: TextStyle(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(_location, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Trust stats first, in the same elevated-tile language
                  // as everywhere else in the app (earnings, quotes) — this
                  // is the storefront row a client scans before reading
                  // anything else, so rating leads rather than location.
                  Row(
                    children: [
                      Expanded(
                        child: _buildTrustStat(
                          value: _avgRating > 0 ? _avgRating.toStringAsFixed(1) : "—",
                          label: "$_ratingCount reviews",
                          icon: Icons.star,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTrustStat(
                          value: "$_completedJobsCount",
                          label: "jobs done",
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTrustStat(
                          value: _experienceYears != null ? "$_experienceYears" : "—",
                          label: "years exp.",
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Text("About Me", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  const SizedBox(height: 12),
                  if (_loadingProfile)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else
                    Text(
                      (_bio != null && _bio!.trim().isNotEmpty) ? _bio! : "This worker hasn't added a bio yet.",
                      style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
                    ),
                  const SizedBox(height: 32),
                  const Text("Skills", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  const SizedBox(height: 12),
                  _skills.isEmpty
                      ? const Text("No skills listed yet.", style: TextStyle(color: AppColors.textSecondary, fontSize: 13))
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _skills
                              .map((skill) => Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    child: Text(skill, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                  ))
                              .toList(),
                        ),
                  const SizedBox(height: 32),
                  const Text("Work Photos", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  const SizedBox(height: 12),
                  _buildPortfolioGallery(),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Reviews", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                      Text("$_ratingCount reviews", style: const TextStyle(color: AppColors.primary, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildReviewsList(),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => ChatScreen(workerId: widget.workerId, workerName: widget.workerName)),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text("Message"),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookingScreen(workerId: widget.workerId, workerName: widget.workerName),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text("Book Now"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPortfolioGallery() {
    if (_loadingPhotos) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_portfolioPhotoUrls.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            "No work photos uploaded yet",
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _portfolioPhotoUrls.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final url = _portfolioPhotoUrls[index];
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
                body: Center(child: InteractiveViewer(child: Image.network(url))),
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(url, fit: BoxFit.cover),
          ),
        );
      },
    );
  }

  /// Live reviews left about this worker. Reviews are keyed by display
  /// name throughout this app (see firestore_services.dart), so this
  /// watches by widget.workerName rather than uid — and filters out
  /// isClientReview == true docs, since those are reviews a *worker*
  /// left *about a client*, which would only collide here in the rare
  /// case of a client sharing this worker's exact name.
  Widget _buildReviewsList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirestoreService.watchReviewsAbout(widget.workerName),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }

        final reviews = (snapshot.data?.docs ?? [])
            .where((d) => d.data()['isClientReview'] != true)
            .toList();

        if (reviews.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: const Center(
              child: Text(
                "No reviews yet",
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),
          );
        }

        return Column(
          children: reviews.map((doc) {
            final data = doc.data();
            return _buildReviewCard(
              (data['fromUserName'] as String?) ?? 'Client',
              (data['rating'] as num?)?.toInt() ?? 0,
              (data['comment'] as String?) ?? '',
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildTrustStat({required String value, required String label, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: AppColors.warning, size: 15),
                const SizedBox(width: 3),
              ],
              Text(
                value,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _buildReviewCard(String name, int rating, String comment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              Row(
                children: List.generate(5, (index) => Icon(
                  index < rating ? Icons.star : Icons.star_border,
                  color: AppColors.primary,
                  size: 14,
                )),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(comment, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}