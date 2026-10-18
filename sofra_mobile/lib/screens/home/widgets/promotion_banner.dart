import 'package:flutter/material.dart';

import '../../../models/promotion.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';

/// Baner promocije koja trenutno vazi: naziv, iznos popusta, na sta se odnosi i kod s datumom isteka.
class PromotionBanner extends StatelessWidget {
  const PromotionBanner({super.key, required this.promotion});

  final Promotion promotion;

  String get _discount => promotion.discountType == DiscountType.percentage
      ? '${promotion.value.toStringAsFixed(0)} % popusta'
      : '${formatMoney(promotion.value)} popusta';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = promotion.menuCategoryName == null ? 'na sve' : 'na kategoriju ${promotion.menuCategoryName}';
    final minOrder = promotion.minOrderAmount;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.section),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_offer_outlined, size: 14, color: Colors.white),
                const SizedBox(width: 4),
                Text('Promocija', style: theme.textTheme.bodySmall?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            promotion.name,
            style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Text('$_discount $scope', style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white)),
          const SizedBox(height: 4),
          Text(
            'Kod ${promotion.code} vrijedi do ${formatShortDate(promotion.validTo)}'
            '${minOrder == null ? '' : ' · min. narudžba ${formatMoney(minOrder)}'}',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
