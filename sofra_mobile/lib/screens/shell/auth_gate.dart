import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../auth/login_screen.dart';
import 'main_shell.dart';

/// Korijenski ekran: prema stanju prijave bira splash (dok se provjerava sacuvana sesija), prijavu ili glavnu
/// navigaciju. Prijava i odjava mijenjaju samo [AuthProvider.status] - ovdje se ekran zamijeni sam.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.initialTab = MainTab.home});

  final MainTab initialTab;

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthProvider, AuthStatus>((a) => a.status);
    return switch (status) {
      AuthStatus.unknown => const _Splash(),
      AuthStatus.unauthenticated => const LoginScreen(),
      AuthStatus.authenticated => MainShell(initialTab: initialTab),
    };
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sofra',
              style: Theme.of(context).textTheme.displaySmall
                  ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.section),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
