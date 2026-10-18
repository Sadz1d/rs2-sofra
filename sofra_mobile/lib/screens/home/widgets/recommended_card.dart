import 'package:flutter/material.dart';

import '../../../models/menu_item.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_network_image.dart';
import '../../../widgets/rating_badge.dart';

/// Vertikalna kartica jela za horizontalnu listu na pocetnoj: slika, naziv, cijena i ocjena.
class RecommendedCard extends StatelessWidget {
  const RecommendedCard({super.key, required this.item, required this.onTap});

  final MenuItem item;
  final VoidCallback onTap;

  static const width = 200.0;
  static const _imageHeight = 120.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppNetworkImage(url: item.imageUrl, width: width, height: _imageHeight),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.gap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatMoney(item.price),
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        RatingBadge(rating: item.avgRating),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
