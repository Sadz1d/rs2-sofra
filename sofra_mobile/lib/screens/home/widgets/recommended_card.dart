import 'package:flutter/material.dart';

import '../../../models/recommendation.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_network_image.dart';
import '../../../widgets/rating_badge.dart';

/// Vertikalna kartica preporucenog jela za horizontalnu listu na pocetnoj: slika, naziv, razlog preporuke, cijena i
/// ocjena. [onShown] se poziva kad se kartica prvi put izgradi, tj. kad je gost stvarno vidi.
class RecommendedCard extends StatefulWidget {
  const RecommendedCard({super.key, required this.recommendation, required this.onTap, required this.onShown});

  final Recommendation recommendation;
  final VoidCallback onTap;
  final VoidCallback onShown;

  static const width = 200.0;
  static const _imageHeight = 110.0;

  @override
  State<RecommendedCard> createState() => _RecommendedCardState();
}

class _RecommendedCardState extends State<RecommendedCard> {
  @override
  void initState() {
    super.initState();
    widget.onShown();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.recommendation.item;
    return SizedBox(
      width: RecommendedCard.width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppNetworkImage(url: item.imageUrl, width: RecommendedCard.width, height: RecommendedCard._imageHeight),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.gap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(
                      widget.recommendation.reason,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.primary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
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
