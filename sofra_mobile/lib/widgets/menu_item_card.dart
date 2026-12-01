import 'package:flutter/material.dart';

import '../models/menu_item.dart';
import '../theme/app_theme.dart';
import '../utils/formatting.dart';
import 'add_to_cart_sheet.dart';
import 'app_network_image.dart';
import 'favorite_button.dart';
import 'rating_badge.dart';
import 'tag_pill.dart';

/// Kartica jela u listi menija: slika, naziv, ocjena, kratak opis, oznake i cijena. Nedostupno jelo je
/// vidljivo, ali zatamnjeno i oznaceno - gost zna zasto ga ne moze naruciti.
class MenuItemCard extends StatelessWidget {
  const MenuItemCard({super.key, required this.item, required this.onTap, this.allowOrdering = true});

  final MenuItem item;
  final VoidCallback onTap;

  /// False pri pregledu bez prijave: nema srca za omiljena ni dugmeta za korpu.
  final bool allowOrdering;

  static const _imageSize = 96.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: item.isAvailable ? 1 : 0.6,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    AppNetworkImage(
                      url: item.imageUrl,
                      width: _imageSize,
                      height: _imageSize,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    if (allowOrdering) Positioned(top: 4, right: 4, child: FavoriteButton(item: item, size: 36)),
                  ],
                ),
                const SizedBox(width: AppSpacing.gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Text(item.name, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          RatingBadge(rating: item.avgRating),
                        ],
                      ),
                      if (item.description != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.description!,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          TagPill(item.menuCategoryName),
                          if (!item.isAvailable) const TagPill('Nedostupno', highlighted: true),
                          for (final tag in item.dietaryTags.take(1)) TagPill(tag.name),
                        ],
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
                          if (item.isAvailable && allowOrdering)
                            IconButton.filled(
                              tooltip: 'Dodaj u korpu',
                              icon: const Icon(Icons.add),
                              // Fiksna kruzna velicina: bez nje compact gustina daje izduzen oblik.
                              style: IconButton.styleFrom(
                                padding: EdgeInsets.zero,
                                fixedSize: const Size.square(36),
                                minimumSize: const Size.square(36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => showAddToCartSheet(context, item),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
