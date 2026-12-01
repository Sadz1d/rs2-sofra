import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Naslov sekcije ekrana (ikona + naziv), npr. "Preporučeno za vas".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, required this.icon, this.onSeeAll});

  final String title;
  final IconData icon;

  /// Kad je zadan, uz naslov se prikazuje "Prikaži sve" koje otvara cijeli pregled.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        if (onSeeAll != null) TextButton(onPressed: onSeeAll, child: const Text('Prikaži sve')),
      ],
    );
  }
}
