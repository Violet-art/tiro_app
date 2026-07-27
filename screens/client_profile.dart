import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/colors.dart';
import '../state/app_state.dart';
import '../services/firestore_services.dart';
import '../screens/reviews_screen.dart';
import '../utils/botswana_locations.dart';
import 'registration_screen.dart';
import 'settings.dart';
import 'worker_home_shell.dart';

class ClientProfile extends StatefulWidget {
  /// When true, this is shown as a tab inside a bottom-nav shell
  /// (no back button needed).
  final bool embedded;

  const ClientProfile({super.key, this.embedded = false});

  @override
  State<ClientProfile> createState() => _ClientProfileState();
}

class _ClientProfileState extends State<ClientProfile> {
  /// The signed-in user's real display name, loaded from their `users`
  /// doc — this replaces the old static "Tiro Member" placeholder so the
  /// header actually reflects whoever registered/is logged in.
  String? _fullName;

  // Rest of the editable profile fields — previously only the name (and
  // the avatar photo) were ever loaded here. Phone/location were set
  // once at registration and had no way to be changed after, and
  // "Gaborone, Botswana" plus the 12/8/4.7 stats below were literal
  // hardcoded text regardless of who was signed in.
  String? _phone;
  String? _location;
  int _bookingsCount = 0;
  int _completedCount = 0;
  double _avgRating = 0;
  bool _loadingProfile = true;

  // Profile photo now uploads to Firebase Storage
  // (profile_photos/{uid}/avatar.jpg) and this screen just holds the
  // resulting download URL, rendered via NetworkImage — no dart:io
  // File/FileImage and no inline base64 here anymore.
  String? _profilePhotoUrl;
  bool _isUploadingPhoto = false;
  // Shown immediately after picking, before the Storage upload finishes —
  // cleared once _profilePhotoUrl is refreshed with the real URL.
  Uint8List? _optimisticPhotoBytes;

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _loadProfileData();
    _loadProfilePhoto();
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

  Future<void> _loadProfileData() async {
    try {
      final uid = FirestoreService.currentUid;
      final data = await FirestoreService.getUserData(uid);
      if (mounted && data != null) {
        setState(() {
          _phone = data['phone'] as String?;
          _location = data['location'] as String?;
          _avgRating = (data['avgRating'] as num?)?.toDouble() ?? 0;
        });
      }

      // Bookings/Completed weren't tracked anywhere for the client stat
      // card before — derive them from the client's own bookings, same
      // source the Bookings tab uses (watchBookingsForClient).
      final bookingsSnap = await FirestoreService.watchBookingsForClient(uid).first;
      if (mounted) {
        final docs = bookingsSnap.docs;
        setState(() {
          _bookingsCount = docs.length;
          _completedCount = docs.where((d) => (d.data()['status'] as String?) == 'Completed').length;
        });
      }
    } catch (_) {
      // Non-fatal — stat card just falls back to zeros.
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  /// Opens an edit sheet for the fields a client can update themselves —
  /// name, phone, and location — the same details collected at
  /// registration. Saves via FirestoreService.updateClientProfileDetails.
  Future<void> _editProfile() async {
    final nameController = TextEditingController(text: _fullName ?? '');
    final phoneController = TextEditingController(text: _phone ?? '');
    String? selectedLocation = _location;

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
                  controller: nameController,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Phone Number'),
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
      await FirestoreService.updateClientProfileDetails(
        uid: FirestoreService.currentUid,
        fullName: nameController.text,
        phone: phoneController.text,
        location: selectedLocation,
      );
      await _loadUserName();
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

  Future<void> _loadUserName() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final name = (data?['fullName'] as String?)?.trim();
      if (mounted && name != null && name.isNotEmpty) {
        setState(() => _fullName = name);
      }
    } catch (_) {
      // Non-fatal — header just falls back to a generic label.
    }
  }

  /// Initials for the avatar placeholder, derived from the real name
  /// instead of a hardcoded "TM".
  String get _initials {
    final name = _fullName;
    if (name == null || name.trim().isEmpty) return "?";
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts[0][0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  Future<void> _switchToWorker(BuildContext context) async {
    // Persist the role switch first — otherwise the next login reads the
    // old role from Firestore and silently bounces the user back here.
    await FirestoreService.updateUserRole(FirestoreService.currentUid, 'worker');
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const WorkerHomeShell()),
      (route) => false,
    );
  }

  void _signOut(BuildContext context) {
    Navigator.pushNamedAndRemoveUntil(context, '/landing', (route) => false);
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
                final XFile? xfile = await picker.pickImage(source: ImageSource.gallery);
                // ignore: use_build_context_synchronously
                Navigator.pop(sheetContext, xfile);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
              title: const Text('Take a Photo', style: TextStyle(color: AppColors.textPrimary)),
              onTap: () async {
                final XFile? xfile = await picker.pickImage(source: ImageSource.camera);
                // ignore: use_build_context_synchronously
                Navigator.pop(sheetContext, xfile);
              },
            ),
          ],
        ),
      ),
    );

    if (picked == null || !context.mounted) return;

    setState(() => _isUploadingPhoto = true);
    try {
      // Show it immediately for a responsive feel — held as bytes in this
      // widget's own state (MemoryImage-compatible) rather than a dart:io
      // File, since that path broke on web (FileImage needs a real
      // filesystem). This is just an optimistic preview; the real,
      // persisted image is the Storage download URL loaded below.
      final bytes = await picked.readAsBytes();
      if (mounted) setState(() => _optimisticPhotoBytes = bytes);

      // ...then actually upload it to Storage and refresh with the real
      // download URL, so it's not lost on next app launch and so other
      // screens (e.g. a worker viewing this client) can see it too.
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final content = SingleChildScrollView(
      child: Column(
        children: [
          // HEADER
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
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
                        color: AppColors.background.withValues(alpha: 0.25),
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
                              child: _isUploadingPhoto
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : Text(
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
                      top: 0,
                      child: GestureDetector(
                        onTap: () => _pickPhoto(context),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: AppColors.warning,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.edit, size: 14, color: Colors.white),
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
                      _fullName ?? "Tiro Member",
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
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
                const SizedBox(height: 4),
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
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatItem(label: "Bookings", value: "$_bookingsCount"),
                      const _Divider(),
                      _StatItem(label: "Completed", value: "$_completedCount"),
                      const _Divider(),
                      _StatItem(label: "Avg Rating", value: _avgRating > 0 ? _avgRating.toStringAsFixed(1) : "—"),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // BODY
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
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(12),
                            bottomLeft: Radius.circular(12),
                          ),
                        ),
                        child: const Column(
                          children: [
                            Text("Client Mode", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            Text("Active", style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchToWorker(context),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            border: Border.all(color: AppColors.border),
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(12),
                              bottomRight: Radius.circular(12),
                            ),
                          ),
                          child: const Column(
                            children: [
                              Text("Worker Mode", style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.bold)),
                              Text("Switch", style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                _menuTile(
                  context,
                  icon: Icons.calendar_today_outlined,
                  label: "My Bookings",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BookingScreen(),
                    ),
                  ),
                ),
                _menuTile(
                  context,
                  icon: Icons.star_outline,
                  label: "My Reviews",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => MyReviewsScreen(workerName: _fullName ?? state.workerName)),
                  ),
                ),
                _menuTile(
                  context,
                  icon: Icons.settings_outlined,
                  label: "Settings",
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SettingsScreen()),
                  ),
                ),

                const SizedBox(height: 16),

                GestureDetector(
                  onTap: () => _signOut(context),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.logout, color: AppColors.error),
                        SizedBox(width: 10),
                        Text("Sign Out", style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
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

  Widget _menuTile(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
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
          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: Colors.white24);
  }
}