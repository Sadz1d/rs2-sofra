import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/photo_picker.dart';
import '../../services/profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/state_views.dart';
import '../../widgets/user_avatar.dart';

/// Tab "Profil": podaci gosta, izmjena podataka i slike, ulaz u omiljena jela, promjena lozinke i odjava.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProfileProvider(
        service: context.read<ProfileService>(),
        picker: context.read<PhotoPicker>(),
        auth: context.read<AuthProvider>(),
      )..load(),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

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

  Future<void> _edit(BuildContext context, ProfileProvider provider, UserProfile profile) async {
    final saved = await Navigator.of(context).pushNamed(AppRoutes.editProfile, arguments: profile);
    if (saved is UserProfile) {
      await provider.applyUpdated(saved);
      if (context.mounted) showAppToast(context, 'Podaci profila su sačuvani.');
    }
  }

  Future<void> _changePhoto(BuildContext context, ProfileProvider provider) async {
    final error = await provider.changePhoto();
    if (!context.mounted) return;
    if (error != null) {
      showAppToast(context, error, isError: true);
    } else if (!provider.uploadingPhoto && provider.profile?.imageUrl != null) {
      showAppToast(context, 'Slika profila je promijenjena.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final profile = provider.profile;
    final theme = Theme.of(context);

    return switch ((profile, provider.loading, provider.error)) {
      (null, true, _) => const LoadingView(),
      (null, _, final error?) => ErrorView(message: error, onRetry: provider.load),
      (null, _, _) => const LoadingView(),
      (final profile?, _, _) => RefreshIndicator(
        onRefresh: () => provider.load(silent: true),
        child: ListView(
          padding: AppSpacing.screen,
          children: [
            Text('Profil', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.section),
            _Header(profile: profile, uploading: provider.uploadingPhoto, onChangePhoto: () => _changePhoto(context, provider)),
            const SizedBox(height: AppSpacing.section),
            _DetailsCard(profile: profile, onEdit: () => _edit(context, provider, profile)),
            const SizedBox(height: AppSpacing.gap),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.favorite_border, color: AppColors.primary),
                    title: const Text('Omiljena jela'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.favorites),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                    title: const Text('Promijeni lozinku'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).pushNamed(AppRoutes.changePassword),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
              ),
              onPressed: () => _logout(context),
              icon: const Icon(Icons.logout),
              label: const Text('Odjavi se'),
            ),
          ],
        ),
      ),
    };
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.uploading, required this.onChangePhoto});

  final UserProfile profile;
  final bool uploading;
  final VoidCallback onChangePhoto;

  static const _avatarSize = 84.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Stack(
          children: [
            UserAvatar(imageUrl: profile.imageUrl, initials: profile.initials, size: _avatarSize),
            if (uploading)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: uploading ? null : onChangePhoto,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.photo_camera_outlined, size: 18, color: Colors.white, semanticLabel: 'Promijeni sliku'),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.section),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(profile.fullName, style: theme.textTheme.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(profile.email, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.profile, required this.onEdit});

  final UserProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Moji podaci', style: theme.textTheme.titleSmall)),
                TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Uredi')),
              ],
            ),
            _Row(icon: Icons.person_outline, label: 'Korisničko ime', value: profile.username),
            _Row(icon: Icons.phone_outlined, label: 'Telefon', value: profile.phone ?? 'Nije unesen'),
            _Row(icon: Icons.location_city_outlined, label: 'Grad', value: profile.cityName ?? 'Nije odabran'),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 120,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
