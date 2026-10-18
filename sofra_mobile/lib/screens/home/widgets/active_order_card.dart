import 'package:flutter/material.dart';

import '../../../models/order_status.dart';
import '../../../models/order_summary.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';

/// Kartica narudzbe u toku: broj, status s trakom napretka (od zaprimljene do isporucene), iznos i broj stavki.
class ActiveOrderCard extends StatelessWidget {
  const ActiveOrderCard({super.key, required this.order, required this.onTap});

  final OrderSummary order;

  /// Otvara pracenje te narudzbe.
  final VoidCallback onTap;

  /// Koraci koje narudzba prolazi dok je u toku; traka napretka pokazuje na kojem je.
  static const _steps = [
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.inPreparation,
    OrderStatus.ready,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = (_steps.indexOf(order.status) + 1) / _steps.length;
    final itemsLabel = '${order.itemCount} ${pluralize(order.itemCount, one: 'stavka', few: 'stavke', many: 'stavki')}';

    return Card(
      color: AppColors.dark,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.section),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long, color: Colors.white),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(
                    child: Text(
                      'Narudžba u toku',
                      style: theme.textTheme.titleSmall?.copyWith(color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      order.status.label,
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: Colors.white24,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.gap),
              Text(
                '${order.number} · $itemsLabel · ${formatMoney(order.total)}',
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
