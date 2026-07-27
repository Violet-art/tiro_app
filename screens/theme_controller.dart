import 'package:flutter/material.dart';
import '../services/firestore_services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// App-wide dark/light mode switch.
///
/// This didn't exist before — settings.dart saved a `darkMode` flag to
/// Firestore but nothing ever read it back into the running app, so the
/// switch was cosmetic ("A full dark theme is coming in a future
/// update."). This file is the missing piece: a single ValueNotifier
/// that MaterialApp listens to, so flipping it anywhere rebuilds the
/// whole app's theme immediately.
///
/// WIRE-UP NEEDED IN main.dart (I don't have that file, so this can't
/// be done for you automatically):
///
///   void main() async {
///     WidgetsFlutterBinding.ensureInitialized();
///     await Firebase.initializeApp();
///     await ThemeController.instance.loadSavedPreference();
///     runApp(const MyApp());
///   }
///
///   class MyApp extends StatelessWidget {
///     const MyApp({super.key});
///     @override
///     Widget build(BuildContext context) {
///       return ValueListenableBuilder<ThemeMode>(
///         valueListenable: ThemeController.instance.themeMode,
///         builder: (context, mode, _) {
///           return MaterialApp(
///             themeMode: mode,
///             theme: /* your existing light ThemeData */,
///             darkTheme: /* your dark ThemeData — see note below */,
///             home: const LandingScreen(), // or whatever you have today
///           );
///         },
///       );
///     }
///   }
///
/// NOTE ON darkTheme: if AppColors is currently a set of hardcoded
/// `static const Color` values (as used throughout every screen in this
/// app — AppColors.background, AppColors.surface, etc.), those constants
/// can't change at runtime just by flipping ThemeMode. Real dark-mode
/// support means either (a) turning AppColors into a small class that
/// reads from Theme.of(context) instead of const fields, or (b) defining
/// a second ThemeData with a dark ColorScheme and swapping every
/// `AppColors.x` reference for `Theme.of(context).colorScheme.x`. That's
/// a broader refactor than this one file — flag it if you want help
/// scoping that out next.
class ThemeController {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);

  /// Call once at startup, before runApp, so the app opens in whatever
  /// mode the signed-in user last saved instead of always dark.
  Future<void> loadSavedPreference() async {
    try {
      final data = await FirestoreService.getUserData(FirestoreService.currentUid);
      final prefs = data?['notificationPrefs'] as Map<String, dynamic>?;
      final darkMode = prefs?['darkMode'] as bool? ?? true;
      themeMode.value = darkMode ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      // Not signed in yet, or offline — default stands (dark).
    }
  }

  /// Flips the live theme immediately and persists the choice, so it's
  /// still correct next time the app opens (via loadSavedPreference).
  Future<void> setDarkMode(bool enabled) async {
    themeMode.value = enabled ? ThemeMode.dark : ThemeMode.light;
    try {
      await FirebaseFirestore.instance.collection('users').doc(FirestoreService.currentUid).set({
        'notificationPrefs': {'darkMode': enabled},
      }, SetOptions(merge: true));
    } catch (_) {
      // Live theme already applied; the next _loadPrefs()/loadSavedPreference()
      // call will just re-read whatever was last successfully saved.
    }
  }
}