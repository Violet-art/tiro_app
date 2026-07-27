import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../services/firestore_services.dart';
import '../screens/theme_controller.dart'; // Adjust path to wherever theme_controller.dart lives in your project
import '../screens/hidden_admin_trigger.dart'; // Adjust path to wherever hidden_admin_trigger.dart lives in your project

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _smsAlerts = true;
  bool _emailNotifications = false;
  bool _darkMode = true;
  bool _loading = true;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final prefs = data?['notificationPrefs'] as Map<String, dynamic>?;
      if (mounted) {
        setState(() {
          _pushNotifications = prefs?['push'] as bool? ?? true;
          _smsAlerts = prefs?['sms'] as bool? ?? true;
          _emailNotifications = prefs?['email'] as bool? ?? false;
          _darkMode = prefs?['darkMode'] as bool? ?? true;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _savePref(String key, bool value) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(FirestoreService.currentUid).set({
        'notificationPrefs': {key: value},
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save setting: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _changePassword() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No email on file for this account.'), backgroundColor: AppColors.error),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset email sent.'), backgroundColor: AppColors.success),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send reset email: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _pickLanguage() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Language'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('English (default)'),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('More languages are coming soon.')),
              );
            },
            child: const Text('Setswana (coming soon)'),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog(String title, String body) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your Tiro account and profile. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      final uid = FirestoreService.currentUid;
      final user = FirebaseAuth.instance.currentUser;

      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      await user?.delete();

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/landing', (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      final message = e.code == 'requires-recent-login'
          ? 'For security, please log out and back in, then try deleting your account again.'
          : 'Could not delete account: ${e.message}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.error),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete account: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: AppColors.surface,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader('NOTIFICATIONS'),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildSwitchRow(
                      'Push Notifications',
                      'Get notified on your device',
                      _pushNotifications,
                      (val) {
                        setState(() => _pushNotifications = val);
                        _savePref('push', val);
                      },
                    ),
                    const Divider(color: AppColors.border),
                    _buildSwitchRow(
                      'SMS Alerts',
                      'Receive booking updates by SMS',
                      _smsAlerts,
                      (val) {
                        setState(() => _smsAlerts = val);
                        _savePref('sms', val);
                      },
                    ),
                    const Divider(color: AppColors.border),
                    _buildSwitchRow(
                      'Email Notifications',
                      'Summaries and receipts',
                      _emailNotifications,
                      (val) {
                        setState(() => _emailNotifications = val);
                        _savePref('email', val);
                      },
                    ),
                  ]),
                  const SizedBox(height: 32),
                  _buildSectionHeader('APPEARANCE'),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildSwitchRow(
                      'Dark Mode',
                      'Switch to dark theme',
                      _darkMode,
                      (val) {
                        setState(() => _darkMode = val);
                        // Flips the live theme immediately (via the shared
                        // ThemeController's ValueNotifier, which MaterialApp
                        // listens to) and persists the choice — previously
                        // this only wrote to Firestore and nothing ever
                        // read it back into the running app.
                        ThemeController.instance.setDarkMode(val);
                      },
                    ),
                  ]),
                  const SizedBox(height: 32),
                  _buildSectionHeader('ACCOUNT'),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildNavigationRow('Change Password', 'Update your security', _changePassword),
                    const Divider(color: AppColors.border),
                    _buildNavigationRow('Language', 'English', _pickLanguage),
                  ]),
                  const SizedBox(height: 32),
                  _buildSectionHeader('SUPPORT'),
                  const SizedBox(height: 12),
                  _buildSettingsCard([
                    _buildNavigationRow(
                      'Help & Support',
                      'Get assistance',
                      () => _showInfoDialog(
                        'Help & Support',
                        'Need a hand? Reach us at support@tiroapp.com or call +267 71234567, '
                            'Monday to Saturday, 8am–6pm.',
                      ),
                    ),
                    const Divider(color: AppColors.border),
                    _buildNavigationRow(
                      'Privacy Policy',
                      'View legal guidelines',
                      () => _showInfoDialog(
                        'Privacy Policy',
                        'Tiro collects only the information needed to connect clients and workers: '
                            'your profile details, job/booking history, chat messages, and any documents '
                            'you submit for verification. We never sell your data, and verification '
                            'documents are only used to confirm your identity.',
                      ),
                    ),
                    const Divider(color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('App Version', style: TextStyle(color: AppColors.textPrimary)),
                          // Wrapped in HiddenAdminTrigger: tapping this
                          // specific text 7 times within 2 seconds opens
                          // AdminGate. Nothing here visually indicates
                          // that — it looks and behaves exactly like a
                          // plain version label to everyone else. See
                          // hidden_admin_trigger.dart for why this is
                          // safe to leave in production (AdminGate still
                          // enforces the real isAdmin check regardless of
                          // how someone arrives at it).
                          HiddenAdminTrigger(
                            child: Text('v1.0.0', style: TextStyle(color: AppColors.textMuted)),
                          ),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _isDeleting ? null : _deleteAccount,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isDeleting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error),
                            )
                          : const Text('Delete Account', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.textMuted,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSwitchRow(String title, String subtitle, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationRow(String title, String subtitle, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}