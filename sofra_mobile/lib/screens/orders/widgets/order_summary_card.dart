import 'package:flutter/material.dart';

import '../../../models/order_status.dart';
import '../../../models/order_summary.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/status_pill.dart';

/// Kartica narudzbe u historiji: broj, status, kada i gdje je naruceno, broj stavki i iznos.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({super.key, required this.order, required this.onTap});

  final OrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemsLabel = '${order.itemCount} ${pluralize(order.itemCount, one: 'stavka', few: 'stavke', many: 'stavki')}';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.control)),
                child: Icon(_icon(order.status), color: AppColors.primary),
              ),
              const SizedBox(width: AppSpacing.gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(order.number, style: theme.textTheme.titleSmall, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        StatusPill.order(order.status),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDayAndTime(order.createdAt)} · ${order.placeLabel}',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$itemsLabel · ${formatMoney(order.total)}',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(OrderStatus status) => switch (status) {
    OrderStatus.completed => Icons.check_circle_outline,
    OrderStatus.cancelled => Icons.cancel_outlined,
    OrderStatus.inPreparation => Icons.soup_kitchen_outlined,
    _ => Icons.receipt_long_outlined,
  };
}
