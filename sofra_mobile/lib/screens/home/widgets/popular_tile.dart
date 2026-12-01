import 'package:flutter/material.dart';

import '../../../models/recommendation.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_network_image.dart';

/// Red liste "Popularno ove sedmice": mjesto na listi, slika, naziv, cijena i koliko puta je jelo naruceno.
class PopularTile extends StatelessWidget {
  const PopularTile({super.key, required this.popular, required this.onTap});

  final PopularItem popular;
  final VoidCallback onTap;

  static const _imageSize = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = popular.item;
    final orders = popular.orders;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${popular.rank}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.control),
                child: AppNetworkImage(url: item.imageUrl, width: _imageSize, height: _imageSize),
              ),
              const SizedBox(width: AppSpacing.gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      '$orders ${pluralize(orders, one: 'narudžba', few: 'narudžbe', many: 'narudžbi')} ove sedmice',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.gap),
              Text(formatMoney(item.price), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
