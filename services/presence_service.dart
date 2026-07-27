import 'package:flutter/material.dart';
import '../services/firestore_services.dart';

/// Drives real online/offline presence off the app's own lifecycle —
/// marks the signed-in user online when the app is in the foreground,
/// and offline (with a fresh `lastSeen` stamp) the moment it's
/// backgrounded or closed. Without this, there is no source of truth for
/// "online" at all, which is why chat_screen.dart's header used to just
/// hardcode the text "Online" for every conversation.
///
/// WIRE-UP NEEDED IN main.dart (same situation as ThemeController — I
/// don't have that file, so this can't be done for you automatically):
///
///   void main() async {
///     WidgetsFlutterBinding.ensureInitialized();
///     await Firebase.initializeApp();
///     runApp(const MyApp());
///   }
///
///   class MyApp extends StatefulWidget {
///     const MyApp({super.key});
///     @override
///     State<MyApp> createState() => _MyAppState();
///   }
///
///   class _MyAppState extends State<MyApp> {
///     @override
///     void initState() {
///       super.initState();
///       PresenceService.instance.start();
///     }
///
///     @override
///     void dispose() {
///       PresenceService.instance.stop();
///       super.dispose();
///     }
///
///     @override
///     Widget build(BuildContext context) {
///       return MaterialApp(/* ... your existing setup ... */);
///     }
///   }
///
/// IMPORTANT: call `PresenceService.instance.start()` only after the user
/// is actually signed in (e.g. right after login/registration succeeds,
/// or in a listener on FirebaseAuth.instance.authStateChanges()) — before
/// that, FirestoreService.currentUid is 'guest' and there's no real user
/// doc to mark online. If your auth flow already has a top-level
/// "signed in" listener, start/stop this from there instead of from
/// initState, so presence tracking begins/ends exactly when a real
/// session does.
class PresenceService with WidgetsBindingObserver {
  PresenceService._();
  static final PresenceService instance = PresenceService._();

  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    FirestoreService.setPresence(FirestoreService.currentUid, true);
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    FirestoreService.setPresence(FirestoreService.currentUid, false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        FirestoreService.setPresence(FirestoreService.currentUid, true);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        FirestoreService.setPresence(FirestoreService.currentUid, false);
        break;
    }
  }
}