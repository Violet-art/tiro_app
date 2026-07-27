import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../screens/reviews_screen.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
import 'earnings_screen.dart';
import 'registration_screen.dart';
import 'workers_verification_screen.dart';
import 'settings.dart';
import 'home_dashboard.dart';
import 'worker_home_shell.dart';
import '../utils/category_data.dart';

class WorkerAccountProfile extends StatefulWidget {
  final bool embedded;

  const WorkerAccountProfile({super.key, this.embedded = false});

  @override
  State<WorkerAccountProfile> createState() => _WorkerAccountProfileState();
}

/// Local view-model for a single portfolio photo.
class _PortfolioPhotoItem {
  final String id;
  final String url;
  const _PortfolioPhotoItem(this.id, this.url);
}

class _WorkerAccountProfileState extends State<WorkerAccountProfile> {
  bool _workerModeActive = true;
  bool _isUploadingPhoto = false;
  final ImagePicker _portfolioPicker = ImagePicker();
  List<_PortfolioPhotoItem> _portfolioPhotos = [];
  bool _isUploadingPortfolioPhoto = false;

  // Profile photo now uploads to Firebase Storage
  // (profile_photos/{uid}/avatar.jpg) and this screen just holds the
  // resulting download URL, rendered via NetworkImage — no dart:io
  // File/FileImage and no inline base64 anywhere.
  String? _profilePhotoUrl;
  // Shown immediately after picking, before the Storage upload finishes —
  // cleared once _profilePhotoUrl is refreshed with the real URL.
  Uint8List? _optimisticPhotoBytes;

  /// The signed-in worker's real display name, loaded from their `users`
  /// doc — replaces the old static "Kgosi Modise" placeholder so the
  /// header/menu actually reflect whoever registered/is logged in.
  String? _fullName;

  // The rest of the profile fields, also loaded from the `users` doc.
  // Previously this whole card was hardcoded ("Plumber · 8 years
  // experience", "Gaborone, Botswana", a fixed 4.8/15/47, "Verified
  // Worker" always on) regardless of who was actually logged in.
  String? _phone;
  String? _profession;
  String? _category;
  String? _location;
  String? _bio;
  int? _experienceYears;
  List<String> _skills = [];
  double _avgRating = 0;
  int _completedJobsCount = 0;
  String _verificationStatus = 'unverified';
  bool _loadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadPortfolioPhotos();
    _loadProfilePhoto();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      if (!mounted || data == null) {
        if (mounted) setState(() => _loadingProfile = false);
        return;
      }
      setState(() {
        final name = (data['fullName'] as String?)?.trim();
        _fullName = (name != null && name.isNotEmpty) ? name : _fullName;
        _phone = data['phone'] as String?;
        _profession = data['profession'] as String?;
        _category = data['category'] as String?;
        _location = data['location'] as String?;
        _bio = data['bio'] as String?;
        _experienceYears = (data['experienceYears'] as num?)?.toInt();
        _skills = (data['skills'] as List?)?.cast<String>() ?? [];
        _avgRating = (data['avgRating'] as num?)?.toDouble() ?? 0;
        _completedJobsCount = (data['completedJobsCount'] as num?)?.toInt() ?? 0;
        _verificationStatus = data['verificationStatus'] as String? ?? 'unverified';
        _loadingProfile = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  /// Opens an edit sheet covering every field registration originally
  /// collected for a worker (phone, category, profession, skills,
  /// location) plus the extras only available after registration (bio,
  /// years of experience). Category → profession → skills cascades the
  /// same way registration_screen.dart does, using the same
  /// CategoryData source, so an edit here can't drift out of sync with
  /// the category value job-matching relies on (_notifyWorkersByCategory
  /// in firestore_services.dart).
  Future<void> _editProfile() async {
    final phoneController = TextEditingController(text: _phone ?? '');
    final bioController = TextEditingController(text: _bio ?? '');
    final experienceController = TextEditingController(text: _experienceYears?.toString() ?? '');
    String? selectedLocation = _location;
    String? selectedCategory = _category;
    String? selectedProfession = _profession;
    List<String> selectedSkills = List.from(_skills);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
                const SizedBox(height: 20),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(labelText: 'Service Category'),
                  dropdownColor: AppColors.surface,
                  items: CategoryData.categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(color: AppColors.textPrimary))))
                      .toList(),
                  onChanged: (v) => setSheetState(() {
                    selectedCategory = v;
                    // Changing category invalidates the previously chosen
                    // profession/skills, same as registration — otherwise
                    // a worker could end up with category "Electrician"
                    // and profession "Plumber", breaking job matching.
                    selectedProfession = null;
                    selectedSkills = [];
                  }),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedProfession,
                  decoration: const InputDecoration(labelText: 'Profession'),
                  dropdownColor: AppColors.surface,
                  items: CategoryData.professionsFor(selectedCategory)
                      .map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(color: AppColors.textPrimary))))
                      .toList(),
                  onChanged: selectedCategory == null
                      ? null
                      : (v) => setSheetState(() {
                            selectedProfession = v;
                            selectedSkills = [];
                          }),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: selectedProfession == null
                      ? null
                      : () async {
                          final skillOptions = CategoryData.skillsFor(selectedProfession);
                          final result = await showModalBottomSheet<List<String>>(
                            context: sheetContext,
                            isScrollControlled: true,
                            backgroundColor: AppColors.surface,
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                            builder: (skillsCtx) {
                              List<String> tempSelected = List.from(selectedSkills);
                              return StatefulBuilder(
                                builder: (skillsCtx, setSkillsState) => Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Select Your Skills', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                                      const SizedBox(height: 16),
                                      SizedBox(
                                        height: 350,
                                        child: ListView.builder(
                                          itemCount: skillOptions.length,
                                          itemBuilder: (context, index) {
                                            final skill = skillOptions[index];
                                            final isSelected = tempSelected.contains(skill);
                                            return CheckboxListTile(
                                              value: isSelected,
                                              onChanged: (val) => setSkillsState(() {
                                                if (val == true) {
                                                  tempSelected.add(skill);
                                                } else {
                                                  tempSelected.remove(skill);
                                                }
                                              }),
                                              title: Text(skill, style: const TextStyle(color: AppColors.textPrimary)),
                                              activeColor: AppColors.primary,
                                              controlAffinity: ListTileControlAffinity.leading,
                                              dense: true,
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () => Navigator.pop(skillsCtx, tempSelected),
                                          child: const Text('Done'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                          if (result != null) setSheetState(() => selectedSkills = result);
                        },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.build_outlined, color: AppColors.primary, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            selectedSkills.isEmpty ? 'Select skills' : selectedSkills.join(', '),
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: experienceController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Years of Experience', hintText: 'e.g. 8'),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedLocation,
                  decoration: const InputDecoration(labelText: 'Location'),
                  dropdownColor: AppColors.surface,
                  items: BotswanaLocations.all
                      .map((loc) => DropdownMenuItem(value: loc, child: Text(loc, style: const TextStyle(color: AppColors.textPrimary))))
                      .toList(),
                  onChanged: (v) => setSheetState(() => selectedLocation = v),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: bioController,
                  maxLines: 4,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'About / Experience', hintText: 'Tell clients about your background...'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(sheetContext, true),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true || !mounted) return;

    try {
      await FirestoreService.updateWorkerProfileDetails(
        uid: FirestoreService.currentUid,
        phone: phoneController.text,
        category: selectedCategory,
        profession: selectedProfession,
        bio: bioController.text.trim(),
        location: selectedLocation,
        skills: selectedSkills,
        experienceYears: int.tryParse(experienceController.text.trim()),
      );
      await _loadProfileData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated'), backgroundColor: AppColors.success),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save profile: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  /// Initials for the avatar placeholder, derived from the real name
  /// instead of a hardcoded "KM".
  String get _initials {
    final name = _fullName;
    if (name == null || name.trim().isEmpty) return "?";
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts[0][0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  Future<void> _loadProfilePhoto() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final url = data?['profileImage'] as String?;
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => _profilePhotoUrl = url);
      }
    } catch (_) {
      // Non-fatal — avatar just falls back to initials until next reload.
    }
  }

  Future<void> _loadPortfolioPhotos() async {
    try {
      // Portfolio photos live in a users/{uid}/portfolio_photos
      // subcollection now (one doc per photo) rather than an array field
      // on the user doc — .first turns the live stream into a one-time
      // fetch, matching how this screen originally loaded once on open.
      final snapshot = await FirestoreService.watchPortfolioPhotos(FirestoreService.currentUid).first;
      final photos = snapshot.docs.map((doc) {
        final url = doc.data()['imageUrl'] as String? ?? '';
        return _PortfolioPhotoItem(doc.id, url);
      }).where((p) => p.url.isNotEmpty).toList();
      if (mounted) setState(() => _portfolioPhotos = photos);
    } catch (_) {
      // Non-fatal — gallery just stays empty until next reload.
    }
  }

  Future<void> _addPortfolioPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Take Photo', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
              title: const Text('Choose from Gallery', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await _portfolioPicker.pickImage(source: source, imageQuality: 75);
    if (picked == null) return;

    setState(() => _isUploadingPortfolioPhoto = true);
    try {
      // addPortfolioPhoto now writes the photo inline as its own
      // subcollection doc and returns its doc id (not a download URL).
      // Re-fetching afterward is simpler than reconstructing the item
      // locally and keeps this screen as the single source of truth for
      // what's actually saved.
      await FirestoreService.addPortfolioPhoto(
        uid: FirestoreService.currentUid,
        file: picked,
      );
      await _loadPortfolioPhotos();
    } catch (e) {
      // e.g. AttachmentTooLargeException if the photo is over the inline
      // size cap — its toString() is already a user-facing message.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload photo: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPortfolioPhoto = false);
    }
  }

  Future<void> _removePortfolioPhoto(String photoId) async {
    final previous = _portfolioPhotos;
    setState(() => _portfolioPhotos = _portfolioPhotos.where((p) => p.id != photoId).toList());
    try {
      await FirestoreService.removePortfolioPhoto(uid: FirestoreService.currentUid, photoId: photoId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove photo: $e'), backgroundColor: AppColors.error),
        );
      }
      setState(() => _portfolioPhotos = previous); // restore on failure
    }
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final picker = ImagePicker();
    final picked = await showModalBottomSheet<XFile?>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
              title: const Text('Choose from Gallery', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () async {
                final file = await picker.pickImage(source: ImageSource.gallery);
                // ignore: use_build_context_synchronously
                Navigator.pop(sheetContext, file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Take a Photo', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () async {
                final file = await picker.pickImage(source: ImageSource.camera);
                // ignore: use_build_context_synchronously
                Navigator.pop(sheetContext, file);
              },
            ),
          ],
        ),
      ),
    );

    if (picked == null || !context.mounted) return;

    setState(() => _isUploadingPhoto = true);
    try {
      // Show the photo immediately for a responsive feel while it
      // uploads — held as optimistic bytes (MemoryImage-compatible),
      // then swapped for the real Storage download URL once the upload
      // completes. Never a dart:io File, since FileImage doesn't work on
      // Flutter Web.
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => _optimisticPhotoBytes = bytes);

      await FirestoreService.updateProfileImageFromFile(
        uid: FirestoreService.currentUid,
        file: picked,
      );
      await _loadProfilePhoto();
      if (mounted) setState(() => _optimisticPhotoBytes = null);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo upload failed: $e'), backgroundColor: AppColors.error),
        );
      }
      // Roll back the optimistic preview and re-sync with whatever's
      // actually saved.
      if (mounted) setState(() => _optimisticPhotoBytes = null);
      _loadProfilePhoto();
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _setMode(bool workerMode) async {
    if (workerMode == _workerModeActive) return;

    // Persist the role switch first — otherwise the next login reads the
    // old role from Firestore and silently reverts this.
    await FirebaseFirestore.instance.collection('users').doc(FirestoreService.currentUid).set({
      'role': workerMode ? 'worker' : 'client',
    }, SetOptions(merge: true));

    if (!mounted) return;
    setState(() => _workerModeActive = workerMode);

    if (!workerMode) {
      // Switch to Client Mode
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const HomeDashboard()),
        (route) => false,
      );
    }
    // Switching *to* worker mode from here shouldn't normally happen
    // (this screen already lives inside the worker shell), but handle it
    // the same way for consistency if it's ever reachable from elsewhere.
    else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const WorkerHomeShell()),
        (route) => false,
      );
    }
  }

  String _buildTaglineText() {
    final professionOrCategory = (_profession?.isNotEmpty == true)
        ? _profession!
        : (_category?.isNotEmpty == true ? _category! : null);
    final parts = [
      if (professionOrCategory != null) professionOrCategory,
      if (_experienceYears != null) "$_experienceYears years experience",
    ];
    return parts.isEmpty ? "Tap the pencil to add your profession & experience" : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final content = SingleChildScrollView(
      child: Column(
        children: [
          // Header card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  // fallback gradient using existing AppColors
                  Color(0xFF00A86B),
                  Color(0xFF0066CC),
                ],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        image: _optimisticPhotoBytes != null
                            ? DecorationImage(image: MemoryImage(_optimisticPhotoBytes!), fit: BoxFit.cover)
                            : (_profilePhotoUrl != null
                                ? DecorationImage(image: NetworkImage(_profilePhotoUrl!), fit: BoxFit.cover)
                                : null),
                      ),
                      child: (_optimisticPhotoBytes == null && _profilePhotoUrl == null)
                          ? Center(
                              child: Text(
                                _initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: _isUploadingPhoto ? null : () => _pickPhoto(context),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.warning,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: _isUploadingPhoto
                              ? const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.edit, size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _fullName ?? "Worker",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _loadingProfile ? null : _editProfile,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                        child: const Icon(Icons.edit, color: Colors.white, size: 14),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _buildTaglineText(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.location_on, color: Colors.white70, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      "${_location?.isNotEmpty == true ? _location! : "Location not set"}, Botswana",
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _verificationStatus == 'approved' ? Icons.verified_outlined : Icons.hourglass_empty,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        switch (_verificationStatus) {
                          'approved' => "Verified Worker",
                          'pending' => "Verification Pending",
                          'rejected' => "Verification Rejected",
                          _ => "Not Verified",
                        },
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _StatColumn(value: _avgRating.toStringAsFixed(1), label: "Rating", icon: Icons.star),
                    _StatColumn(value: "$_completedJobsCount", label: "Jobs Done"),
                  ],
                ),
                if (_bio?.isNotEmpty == true) ...[
                  const SizedBox(height: 16),
                  Text(
                    _bio!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                  ),
                ],
                if (_skills.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: _skills
                        .map((skill) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                              child: Text(skill, style: const TextStyle(color: Colors.white, fontSize: 11)),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    "ACCOUNT MODE",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _setMode(true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: _workerModeActive ? AppColors.accent : AppColors.surface,
                            border: Border.all(
                              color: _workerModeActive ? AppColors.accent : AppColors.border,
                            ),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(12),
                              bottomLeft: Radius.circular(12),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                "Worker Mode",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                _workerModeActive ? "Active" : "Switch",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _setMode(false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: !_workerModeActive ? AppColors.success : AppColors.surface,
                            border: Border.all(
                              color: !_workerModeActive ? AppColors.success : AppColors.border,
                            ),
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(12),
                              bottomRight: Radius.circular(12),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                "Client Mode",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                !_workerModeActive ? "Active" : "Switch",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Work Photos", style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 15)),
                          Text("Shown on your public profile", style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 84,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final photo in _portfolioPhotos)
                              Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(photo.url, width: 84, height: 84, fit: BoxFit.cover),
                                    ),
                                    Positioned(
                                      right: 2,
                                      top: 2,
                                      child: GestureDetector(
                                        onTap: () => _removePortfolioPhoto(photo.id),
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                          child: const Icon(Icons.close, size: 14, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            GestureDetector(
                              onTap: _isUploadingPortfolioPhoto ? null : _addPortfolioPhoto,
                              child: Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: _isUploadingPortfolioPhoto
                                    ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                                    : const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                _MenuTile(
                  icon: Icons.attach_money,
                  iconColor: AppColors.accent,
                  iconBg: AppColors.accent.withValues(alpha: 0.1),
                  label: "Earnings",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const EarningsScreen()),
                    );
                  },
                ),
                _MenuTile(
                  icon: Icons.shield_outlined,
                  iconColor: AppColors.accent,
                  iconBg: AppColors.accent.withValues(alpha: 0.1),
                  label: "Verification",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const WorkerVerificationScreen()),
                    );
                  },
                ),
                _MenuTile(
                  icon: Icons.star_outline,
                  iconColor: AppColors.accent,
                  iconBg: AppColors.accent.withValues(alpha: 0.1),
                  label: "My Reviews",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => MyReviewsScreen(workerName: _fullName ?? "Worker")),
                    );
                  },
                ),

                const SizedBox(height: 14),

                _MenuTile(
                  icon: Icons.settings_outlined,
                  iconColor: AppColors.textSecondary,
                  iconBg: AppColors.surface,
                  label: "Settings",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const SettingsScreen()),
                    );
                  },
                ),

                const SizedBox(height: 14),

                _MenuTile(
                  icon: Icons.logout,
                  iconColor: AppColors.error,
                  iconBg: AppColors.error.withValues(alpha: 0.1),
                  label: "Sign Out",
                  onTap: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/landing',
                      (route) => false,
                    );
                  },
                  isDestructive: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(bottom: !widget.embedded, child: content),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;

  const _StatColumn({required this.value, required this.label, this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 4),
            ],
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _MenuTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconBg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: isDestructive ? AppColors.error : AppColors.textPrimary,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
      ),
    );
  }
}