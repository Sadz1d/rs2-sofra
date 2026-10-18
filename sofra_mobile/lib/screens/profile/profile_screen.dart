import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../../widgets/confirm_dialog.dart';

/// PRIVREMENI sadrzaj taba "Profil": samo ime gosta te promjena lozinke i odjava, da ih je moguce koristiti.
/// Zamjenjuje ga pravi profil gosta (pregled i izmjena podataka, slika) - stavka u docs/faze.md.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Odjava',
      message: 'Želite li se odjaviti?',
      confirmLabel: 'Odjavi me',
    );
    if (confirmed) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final theme = Theme.of(context);

    return ListView(
      padding: AppSpacing.screen,
      children: [
        Text('Profil', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.section),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(user?.fullName ?? ''),
            subtitle: Text(user?.email ?? ''),
          ),
        ),
        const SizedBox(height: AppSpacing.gap),
        Card(
          child: ListTile(
            leading: const Icon(Icons.favorite_border, color: AppColors.primary),
            title: const Text('Omiljena jela'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.favorites),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.changePassword),
          icon: const Icon(Icons.lock_outline),
          label: const Text('Promijeni lozinku'),
        ),
        const SizedBox(height: AppSpacing.gap),
        OutlinedButton.icon(
          onPressed: () => _logout(context),
          icon: const Icon(Icons.logout),
          label: const Text('Odjavi se'),
        ),
      ],
    );
  }
}
