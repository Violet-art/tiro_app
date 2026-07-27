import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';

import 'models/user.dart';
import 'services/auth_service.dart';
import 'services/firestore_services.dart';

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import '../screens/theme_controller.dart';
import '../services/presence_service.dart';

// Screens
import 'screens/animated_login_splash.dart';
import 'screens/landing_page_screen.dart';
import 'screens/login_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/verification_screen.dart';
import 'screens/role_selection.dart' hide UserRole;

import 'screens/home_dashboard.dart';
import 'screens/worker_home_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Load whatever dark/light preference the last signed-in user saved,
  // so the app doesn't always open in dark mode regardless of what was
  // chosen in Settings. If nobody's signed in yet this just no-ops and
  // ThemeController keeps its default (dark).
  await ThemeController.instance.loadSavedPreference();

  runApp(const TiroApp());
}

class TiroApp extends StatelessWidget {
  const TiroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: ValueListenableBuilder<ThemeMode>(
        // Rebuilds the whole MaterialApp whenever Settings flips dark
        // mode, instead of the old dead-end where the switch saved a
        // Firestore flag nothing ever read back into the running app.
        valueListenable: ThemeController.instance.themeMode,
        builder: (context, mode, _) {
          return MaterialApp(
            title: 'Tiro',
            debugShowCheckedModeBanner: false,
            themeMode: mode,
            // NOTE: only `darkTheme` existed before this change — there
            // was no light ThemeData for `themeMode: ThemeMode.light` to
            // actually switch to. Using darkTheme for both keeps the app
            // compiling and visually unchanged until a real light theme
            // is added to AppTheme; swap `AppTheme.darkTheme` below for
            // `AppTheme.lightTheme` once that exists, or dark mode will
            // still look identical to light mode when toggled off.
            theme: AppTheme.darkTheme,
            darkTheme: AppTheme.darkTheme,
            home: const AuthWrapper(),

            routes: {
              '/landing': (_) => const LandingPage(),
              '/login': (_) => const LoginScreen(),
              '/register': (_) => const RegisterScreen(),
              '/verify': (_) =>
                  const VerificationScreen(phoneNumber: '+267 71234567'),
              '/choose-role': (_) => const ChooseRoleScreen(),

              '/client-home': (_) => const HomeDashboard(),
              '/worker-home': (_) => const WorkerHomeShell(),

              '/animated-splash': (_) => const AnimatedSplashScreen(),
            },
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final AuthService _authService = AuthService();

  // Tracks whose presence is currently being tracked, so start()/stop()
  // fire exactly once per sign-in/sign-out transition rather than on
  // every rebuild the StreamBuilder below triggers.
  String? _presenceTrackedUid;

  void _syncPresence(UserModel? user) {
    if (user == null) {
      if (_presenceTrackedUid != null) {
        PresenceService.instance.stop();
        _presenceTrackedUid = null;
      }
      return;
    }
    // Keyed off FirestoreService.currentUid (backed by FirebaseAuth)
    // rather than a field on UserModel — I don't have models/user.dart,
    // so this avoids assuming it exposes a `uid` getter that may not
    // exist or may be named differently.
    final uid = FirestoreService.currentUid;
    if (_presenceTrackedUid == uid) return; // already tracking this user
    PresenceService.instance.stop(); // in case a different user was tracked
    PresenceService.instance.start();
    _presenceTrackedUid = uid;
  }

  @override
  void dispose() {
    PresenceService.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: _authService.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const AnimatedSplashScreen();
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text("Error: ${snapshot.error}"),
            ),
          );
        }

        final user = snapshot.data;

        // Presence is a property of the whole signed-in session, not of
        // any one screen — sync it here, the one place that already
        // knows every sign-in/sign-out transition.
        WidgetsBinding.instance.addPostFrameCallback((_) => _syncPresence(user));

        /// NOT LOGGED IN
        if (user == null) {
          return const AnimatedSplashScreen();
        }

        /// ROLE ROUTING (CLEAN + SAFE)
        switch (user.role) {
          case UserRole.client:
            return const HomeDashboard();

          case UserRole.worker:
            return const WorkerHomeShell();

          case UserRole.pending:
            return const ChooseRoleScreen();
        }
      },
    );
  }
}