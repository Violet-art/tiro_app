import 'package:flutter/material.dart';
import '../theme/colors.dart';
import 'worker_home_shell.dart';
import 'home_dashboard.dart';
import '../services/firestore_services.dart';

enum UserRole { worker, client, pending }

/// Lets an already-registered user switch between Worker and Client mode.
/// Reached from Profile Settings — NOT part of the signup flow, since
/// RegisterScreen already collects the initial role.
class ChooseRoleScreen extends StatelessWidget {
  /// The user's role before opening this screen, used to highlight the
  /// current selection. Pass null if unknown.
  final UserRole? currentRole;

  const ChooseRoleScreen({super.key, this.currentRole});

  Future<void> _confirmAndSwitch(BuildContext context, UserRole role) async {
    if (role == currentRole) {
      Navigator.pop(context);
      return;
    }

    final roleLabel = role == UserRole.worker ? 'Worker' : 'Client';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Switch to $roleLabel mode?'),
        content: Text(
          role == UserRole.worker
              ? 'You\'ll see job opportunities and manage your worker profile instead of your client dashboard.'
              : 'You\'ll see your client dashboard for posting jobs and hiring, instead of worker tools.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Switch'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!context.mounted) return;

    await _selectRole(context, role);
  }

  Future<void> _selectRole(BuildContext context, UserRole role) async {
    await FirestoreService.updateUserRole(
      FirestoreService.currentUid,
      role == UserRole.worker ? 'worker' : 'client',
    );

    if (!context.mounted) return;

    // Clear the stack so the user lands cleanly on their new home shell
    // instead of stacking it on top of the old one (or on this screen).
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => role == UserRole.worker
            ? const WorkerHomeShell()
            : const HomeDashboard(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'Switch Role',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 4),
              Text(
                'Choose how you want to use Tiro',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You can switch back anytime from your profile settings',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 32),
              _RoleCard(
                icon: Icons.work_outline,
                title: 'Worker Mode',
                subtitle: 'Offer your skills and find job opportunities',
                color: AppColors.primary,
                isCurrent: currentRole == UserRole.worker,
                onTap: () => _confirmAndSwitch(context, UserRole.worker),
              ),
              const SizedBox(height: 20),
              _RoleCard(
                icon: Icons.people_outline,
                title: 'Client Mode',
                subtitle: 'Find and hire trusted workers for your needs',
                color: AppColors.accent,
                isCurrent: currentRole == UserRole.client,
                onTap: () => _confirmAndSwitch(context, UserRole.client),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool isCurrent;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.isCurrent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
          decoration: isCurrent
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white, width: 2),
                )
              : null,
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 40),
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (isCurrent) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.check_circle,
                        color: Colors.white, size: 18),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isCurrent ? 'Current mode' : subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}