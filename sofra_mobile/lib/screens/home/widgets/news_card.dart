import 'package:flutter/material.dart';

import '../../../models/news_item.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_network_image.dart';

/// Obavijest restorana: slika (ako je ima), naslov, datum objave i pocetak teksta.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.item});

  final NewsItem item;

  static const _imageHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.imageUrl != null)
            AppNetworkImage(url: item.imageUrl, width: double.infinity, height: _imageHeight, fallbackIcon: Icons.campaign_outlined),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.gap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(formatDate(item.publishAt), style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 6),
                Text(item.text, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
