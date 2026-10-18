import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Mala oznaka uz jelo (kategorija, termin posluzivanja, prehrambena oznaka). [highlighted] je za upozorenja
/// kao sto su alergeni.
class TagPill extends StatelessWidget {
  const TagPill(this.label, {super.key, this.highlighted = false, this.icon});

  final String label;
  final bool highlighted;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? AppColors.primary : AppColors.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        // Providna tamna nijansa (ne boja pozadine) da oznaka bude vidljiva i na bijeloj kartici i na bez stranici.
        color: highlighted ? AppColors.primarySoft : AppColors.dark.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
