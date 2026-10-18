import 'package:flutter/material.dart';

import '../../../models/review.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/rating_badge.dart';

/// Recenzija gosta s ocjenom i komentarom; ako je menadzer odgovorio, odgovor stoji ispod u istaknutom okviru.
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comment = review.comment;
    final reply = review.reply;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(review.userName, style: theme.textTheme.titleSmall, overflow: TextOverflow.ellipsis)),
                Text(formatDate(review.createdAt), style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
              ],
            ),
            const SizedBox(height: 4),
            StarRow(rating: review.rating.toDouble(), size: 16),
            if (comment != null && comment.isNotEmpty) ...[const SizedBox(height: 8), Text(comment)],
            if (reply != null && reply.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.gap),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.gap),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.reply, size: 16, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Odgovor restorana',
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                        ),
                        if (review.repliedAt != null) ...[
                          const Spacer(),
                          Text(
                            formatDate(review.repliedAt!),
                            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(reply),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
