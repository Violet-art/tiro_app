import 'package:flutter/material.dart';

import '../services/firestore_services.dart';
import '../theme/colors.dart';
import 'admin_dashboard.dart';

/// Entry point for the admin dashboard.
///
/// ALWAYS navigate to `AdminGate`, never directly to
/// `AdminDashboardScreen`. Nothing in the worker or client experience
/// should link here at all — no menu item, no button, no deep link
/// target exposed anywhere in their navigation. This widget is the
/// backstop for that: even if a worker or client somehow ends up on
/// this route (a stale link, a typo'd deep link, a future dev mistake),
/// they see a plain "no access" screen instead of the dashboard.
///
/// How the check works: it reads the signed-in user's Firestore user
/// doc and looks for `isAdmin == true`. That field is never written by
/// anything in this codebase — there is no signup flow, settings
/// screen, or API call anywhere that can set it from inside the app.
/// Set it by hand in the Firestore console (or from a trusted backend /
/// Cloud Function) for the specific accounts that should have admin
/// access, e.g.:
///
///   users/{uid} -> { ..., isAdmin: true }
///
/// IMPORTANT: this is a client-side convenience check, not real
/// security. Firestore security rules must independently require
/// `isAdmin == true` (read from the requesting user's own doc) for
/// every collection the admin dashboard touches — `users` (all docs,
/// not just your own), `jobs`, `activity_logs`, and the
/// `verification_documents` / `portfolio_photos` subcollections. Without
/// matching rules, a technically savvy worker or client could still
/// read that data directly via the Firestore SDK, bypassing this
/// screen entirely.
class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirestoreService.currentUid;
    return FutureBuilder<bool>(
      future: FirestoreService.isUserAdmin(uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError || snapshot.data != true) {
          return const _AccessDenied();
        }

        return const AdminDashboardScreen();
      },
    );
  }
}

class _AccessDenied extends StatelessWidget {
  const _AccessDenied();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.lock_outline, color: AppColors.error, size: 36),
              ),
              const SizedBox(height: 20),
              const Text(
                "You don't have access to this page",
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text(
                "This area is restricted to Tiro administrators.",
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}