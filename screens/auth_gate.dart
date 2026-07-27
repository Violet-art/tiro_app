import 'package:flutter/material.dart';

import '../models/user.dart';
import '../services/auth_service.dart';

import 'home_dashboard.dart';
import 'login_screen.dart';
import 'role_selection.dart' hide UserRole;
import 'worker_home_shell.dart';

class AuthGate extends StatelessWidget {
  AuthGate({super.key});

  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: _authService.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        /// NOT LOGGED IN
        if (user == null) {
          return const LoginScreen();
        }

        /// ROLE ROUTING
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