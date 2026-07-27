import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_login.dart';

/// Wrap this around some inconspicuous existing widget — the app logo
/// on a splash/login screen, the version number in Settings, etc. — to
/// turn it into a hidden entry point for admin sign-in.
///
/// Tapping the wrapped widget [tapsRequired] times within [resetAfter]
/// of each other opens `AdminLoginScreen`. This is deliberately NOT a
/// visible button/menu item, per the requirement that admin access stay
/// invisible to workers and clients.
///
/// This is safe to ship in production as-is: discovering the gesture
/// gets a non-admin nothing but a plain email/password form that then
/// rejects any account without `isAdmin: true` on its Firestore doc
/// (see AdminLoginScreen's doc comment). The gesture only saves an
/// admin from needing a special build or a debug menu — it grants no
/// access by itself, and doesn't skip authentication.
///
/// Usage (drop this into settings.dart, wrapping the existing version
/// text at the bottom of the screen):
///
///   HiddenAdminTrigger(
///     child: Text('Tiro v1.0.0', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
///   )
///
/// Or wrapped around the app logo on your splash/landing screen instead,
/// if that's a more natural fit for your navigation flow.
class HiddenAdminTrigger extends StatefulWidget {
  final Widget child;
  final int tapsRequired;
  final Duration resetAfter;

  const HiddenAdminTrigger({
    super.key,
    required this.child,
    this.tapsRequired = 7,
    this.resetAfter = const Duration(seconds: 2),
  });

  @override
  State<HiddenAdminTrigger> createState() => _HiddenAdminTriggerState();
}

class _HiddenAdminTriggerState extends State<HiddenAdminTrigger> {
  int _tapCount = 0;
  Timer? _resetTimer;

  void _registerTap() {
    _tapCount++;
    _resetTimer?.cancel();
    _resetTimer = Timer(widget.resetAfter, () => _tapCount = 0);

    if (_tapCount >= widget.tapsRequired) {
      _tapCount = 0;
      _resetTimer?.cancel();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminLoginScreen()));
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _registerTap,
      child: widget.child,
    );
  }
}