import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/colors.dart';
import '../repositories/auth_repository.dart';
import '../services/firestore_services.dart';
import '../screens/settings.dart';
import '../screens/worker_home_shell.dart';
import '../utils/botswana_locations.dart';


class UserProfile extends StatefulWidget {
  const UserProfile({super.key});

  @override
  State<UserProfile> createState() => _UserProfileState();
}

class _UserProfileState extends State<UserProfile> {
  final AuthRepository _authRepository = AuthRepository();
  late Future<UserData?> _userDataFuture;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  void _loadUserData() {
    final user = _authRepository.currentUser;
    _userDataFuture = user != null ? _authRepository.getUserData(user.uid) : Future.value(null);
  }

  Future<void> _switchToWorkerMode(BuildContext context) async {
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

  Future<void> _editPersonalInfo(BuildContext context, UserData? userData) async {
    final nameController = TextEditingController(text: userData?.fullName ?? '');
    final phoneController = TextEditingController(text: userData?.phone ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Personal Information', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            const SizedBox(height: 20),
            TextField(
              controller: nameController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !context.mounted) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(FirestoreService.currentUid).set({
        'fullName': nameController.text.trim(),
        'phone': phoneController.text.trim(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      setState(_loadUserData); // refresh the header + fields with the saved values
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.'), backgroundColor: AppColors.success),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save changes: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _logout(BuildContext context) async {
    await _authRepository.logout();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/landing', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Account', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        backgroundColor: AppColors.background,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: AppColors.primary),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
            },
          ),
        ],
      ),
      body: FutureBuilder<UserData?>(
        future: _userDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }

          final userData = snapshot.data;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.surface,
                        backgroundImage: userData?.profileImage != null ? NetworkImage(userData!.profileImage!) : null,
                        child: userData?.profileImage == null ? const Icon(Icons.person, size: 50, color: AppColors.textSecondary) : null,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt, size: 16, color: AppColors.background),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  userData?.fullName ?? 'Guest User',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  userData?.email ?? 'Sign in to sync data',
                  style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 40),
                _buildSectionHeader('GENERAL'),
                _ProfileTile(
                  icon: Icons.person_outline,
                  label: 'Personal Information',
                  onTap: () => _editPersonalInfo(context, userData),
                ),
                _ProfileTile(
                  icon: Icons.history,
                  label: 'Booking History',
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingScreen(showHistoryOnly: true)));
                  },
                ),
                _ProfileTile(
                  icon: Icons.payment,
                  label: 'Payment Methods',
                  onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Payment Methods'),
                      content: const Text(
                        'Card and mobile money linking is coming soon. For now, payment is arranged '
                        'directly with your worker or client once a job is complete.',
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                    ),
                  ),
                ),
                _ProfileTile(
                  icon: Icons.settings_outlined,
                  label: 'App Settings',
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                  },
                ),
                const SizedBox(height: 24),
                _buildSectionHeader('MODE'),
                _ProfileTile(
                  icon: Icons.sync,
                  label: 'Switch to Worker Mode',
                  color: AppColors.primary,
                  onTap: () => _switchToWorkerMode(context),
                ),
                const SizedBox(height: 24),
                _buildSectionHeader('DANGER ZONE'),
                _ProfileTile(
                  icon: Icons.logout,
                  label: 'Sign Out',
                  color: AppColors.error,
                  onTap: () => _logout(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 12),
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _ProfileTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: Icon(icon, color: color ?? AppColors.primary, size: 22),
        title: Text(
          label,
          style: TextStyle(
            color: color ?? AppColors.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 15,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
