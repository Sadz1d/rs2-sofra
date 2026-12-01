import 'package:flutter/material.dart';

import '../../../models/review.dart';
import '../../../theme/app_theme.dart';

/// Bocni panel pregleda recenzija: prosjecna ocjena, distribucija ocjena (1-5) i najbolje ocijenjena jela.
class ReviewSummaryPanel extends StatelessWidget {
  const ReviewSummaryPanel({super.key, required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final average = summary.averageRating;
    final maxCount = summary.distribution.fold<int>(1, (max, bucket) => bucket.count > max ? bucket.count : max);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Zadovoljstvo gostiju', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    average == null ? '—' : average.toStringAsFixed(2).replaceAll('.', ','),
                    style: theme.textTheme.displaySmall,
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${summary.reviewCount} recenzija', style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Distribucija ocjena', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final bucket in summary.distribution.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(width: 22, child: Text('${bucket.rating}★')),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: bucket.count / maxCount,
                            minHeight: 10,
                            color: AppColors.primary,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          ),
                        ),
                      ),
                      SizedBox(width: 36, child: Text('${bucket.count}', textAlign: TextAlign.end)),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Text('Najbolje ocijenjena jela', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              if (summary.topItems.isEmpty)
                Text('Još nema jela s najmanje dvije recenzije.', style: theme.textTheme.bodySmall)
              else
                for (final item in summary.topItems)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 8),
                        Text(
                          '${item.averageRating.toStringAsFixed(2).replaceAll('.', ',')} (${item.reviewCount})',
                          style: theme.textTheme.bodySmall,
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
