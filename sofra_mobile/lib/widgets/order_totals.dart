import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatting.dart';

/// Rekapitulacija iznosa: medjuzbroj, popust, PDV i ukupno - tacno onako kako ih je izracunao server (klijent nista
/// ne racuna, samo prikazuje). Isti prikaz koristi korpa, placanje i pracenje narudzbe.
class OrderTotals extends StatelessWidget {
  const OrderTotals({
    super.key,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    this.taxRatePercent,
    this.promoCode,
    this.totalLabel = 'Ukupno',
  });

  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final double? taxRatePercent;
  final String? promoCode;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = taxRatePercent;
    final taxLabel = rate == null ? 'PDV' : 'PDV (${formatPercent(rate)} %)';
    final discountLabel = promoCode == null ? 'Popust' : 'Popust ($promoCode)';

    return Column(
      children: [
        _row(theme, 'Međuzbroj', formatMoney(subtotal)),
        if (discount > 0) _row(theme, discountLabel, '−${formatMoney(discount)}', color: AppColors.success),
        _row(theme, taxLabel, formatMoney(tax)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
        Row(
          children: [
            Expanded(child: Text(totalLabel, style: theme.textTheme.titleMedium)),
            Text(formatMoney(total), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    );
  }

  Widget _row(ThemeData theme, String label, String value, {Color? color}) {
    final style = theme.textTheme.bodyMedium?.copyWith(color: color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: style?.copyWith(color: color ?? AppColors.muted)),
          ),
          Text(value, style: style),
        ],
      ),
    );
  }
}
