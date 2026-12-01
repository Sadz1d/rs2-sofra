import 'package:flutter/material.dart';

import '../../models/news_item.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/status_pill.dart';

/// Obavijest restorana (m13): slika (ako je ima), datum objave s oznakom "Novo", naslov i pocetak teksta. Dodir otvara
/// cijelu obavijest.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  static const _imageHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.imageUrl != null)
              AppNetworkImage(
                url: item.imageUrl,
                width: double.infinity,
                height: _imageHeight,
                fallbackIcon: Icons.campaign_outlined,
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.gap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.muted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          formatDate(item.publishAt),
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                        ),
                      ),
                      if (item.isNew()) const StatusPill(label: 'Novo', color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(item.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(item.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Text(
                    'Pročitaj više',
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
