import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import 'admin/admin_home.dart';
import 'auth/login_screen.dart';
import 'auth/pending_screen.dart';
import 'player/branch_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    if (auth.firebaseUser == null && !auth.loading) {
      return const LoginScreen();
    }
    final profile = auth.profile;
    if (auth.loading || profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return switch (profile.role) {
      UserRole.admin => const AdminHome(),
      UserRole.staff when profile.branchId != null => BranchScreen(
        branchId: profile.branchId!,
        isRoot: true,
      ),
      _ => PendingScreen(profile: profile),
    };
  }
}
