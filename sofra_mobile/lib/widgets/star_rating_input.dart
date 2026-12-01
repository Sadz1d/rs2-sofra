import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Unos ocjene 1-5 dodirom na zvjezdicu. Bez [onChanged] je samo prikaz (vec data ocjena).
class StarRatingInput extends StatelessWidget {
  const StarRatingInput({super.key, required this.value, this.onChanged, this.size = 32});

  /// 0 = jos nije ocijenjeno.
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          InkResponse(
            onTap: onChanged == null ? null : () => onChanged!(star),
            radius: size * 0.7,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Icon(
                star <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: star <= value ? AppColors.primary : AppColors.border,
                semanticLabel: 'Ocjena $star od 5',
              ),
            ),
          ),
      ],
    );
  }
}
