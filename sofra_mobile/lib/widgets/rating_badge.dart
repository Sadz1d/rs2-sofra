import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatting.dart';

/// Zvjezdica s prosjecnom ocjenom (npr. "4,8"); jelo bez recenzija ima prazan prikaz umjesto lazne nule.
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating});

  final double? rating;

  @override
  Widget build(BuildContext context) {
    final value = rating;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    if (value == null) return Text('Nema ocjena', style: style);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: 2),
        Text(formatRating(value), style: style?.copyWith(color: AppColors.dark, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// Red od pet zvjezdica obojenih prema ocjeni (cijela ocjena recenzije ili zaokruzen prosjek).
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.rating, this.size = 18});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final filled = rating.round();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= filled ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: i <= filled ? AppColors.primary : AppColors.border,
          ),
      ],
    );
  }
}
