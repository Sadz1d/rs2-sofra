import 'package:flutter/material.dart';

import '../../models/news_item.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/status_pill.dart';

/// Cijela obavijest restorana: slika, datum objave, naslov i tekst.
class NewsDetailScreen extends StatelessWidget {
  const NewsDetailScreen({super.key, required this.item});

  final NewsItem item;

  static const _imageHeight = 220.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Obavijest')),
      body: SafeArea(
        child: ListView(
          children: [
            if (item.imageUrl != null)
              AppNetworkImage(
                url: item.imageUrl,
                width: double.infinity,
                height: _imageHeight,
                fallbackIcon: Icons.campaign_outlined,
              ),
            Padding(
              padding: AppSpacing.screen,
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
                  const SizedBox(height: AppSpacing.gap),
                  Text(item.title, style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.gap),
                  Text(item.text, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
