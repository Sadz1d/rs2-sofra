import 'package:flutter/material.dart';

import '../models/order_status.dart';
import '../models/reservation_status.dart';
import '../theme/app_theme.dart';

/// Oznaka statusa (narudzbe, rezervacije) u boji koja odgovara znacenju: u toku, uspjeh, neuspjeh, neutralno.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color, this.icon});

  factory StatusPill.order(OrderStatus status, {Key? key}) => StatusPill(
    key: key,
    label: status.label,
    color: switch (status) {
      OrderStatus.completed => AppColors.success,
      OrderStatus.cancelled => AppColors.danger,
      OrderStatus.pending => AppColors.muted,
      _ => AppColors.primary,
    },
  );

  factory StatusPill.reservation(ReservationStatus status, {Key? key}) => StatusPill(
    key: key,
    label: status.label,
    icon: switch (status) {
      ReservationStatus.confirmed => Icons.check,
      ReservationStatus.pending => Icons.schedule,
      _ => null,
    },
    color: switch (status) {
      ReservationStatus.confirmed => AppColors.success,
      ReservationStatus.rejected || ReservationStatus.cancelled => AppColors.danger,
      ReservationStatus.pending => AppColors.primary,
      ReservationStatus.completed || ReservationStatus.noShow => AppColors.muted,
    },
  );

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
