import 'package:flutter/material.dart';

import '../../../models/cart_line.dart';
import '../../../models/order_quote.dart';
import '../../../providers/cart_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_network_image.dart';
import '../../../widgets/quantity_stepper.dart';

/// Jedna stavka korpe: slika, naziv, napomena, cijena i kolicina. Stavka cije se jelo vise ne moze naruciti je
/// zatamnjena s razlogom i nudi samo uklanjanje; promijenjena cijena je istaknuta uz staru i novu vrijednost.
class CartLineTile extends StatelessWidget {
  const CartLineTile({
    super.key,
    required this.line,
    required this.issue,
    required this.quoteLine,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final CartLine line;
  final CartItemIssue? issue;

  /// Red iste stavke iz rekapitulacije servera (iznos za stavku); null dok rekapitulacija nije stigla.
  final QuoteLine? quoteLine;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  static const _imageSize = 64.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocked = issue?.blocksCheckout ?? false;
    final issueText = switch (issue) {
      UnavailableIssue() => 'Trenutno nedostupno – uklonite ga iz korpe.',
      RemovedIssue() => 'Jelo više nije u ponudi – uklonite ga iz korpe.',
      PriceChangedIssue(:final from, :final to) => 'Cijena je promijenjena: ${formatMoney(from)} → ${formatMoney(to)}',
      null => null,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: blocked ? 0.5 : 1,
              child: AppNetworkImage(
                url: line.imageUrl,
                width: _imageSize,
                height: _imageSize,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
            ),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(line.name, style: theme.textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (line.note != null)
                    Text(
                      line.note!,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatMoney(line.unitPrice)} po komadu',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                  ),
                  if (issueText != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      issueText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: blocked ? AppColors.danger : AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.gap),
                  Row(
                    children: [
                      if (blocked)
                        TextButton.icon(
                          onPressed: onRemove,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Ukloni'),
                        )
                      else
                        QuantityStepper(
                          quantity: line.quantity,
                          removesAtOne: true,
                          onDecrease: () => onQuantityChanged(line.quantity - 1),
                          onIncrease: line.quantity < CartProvider.maxQuantity
                              ? () => onQuantityChanged(line.quantity + 1)
                              : null,
                        ),
                      const Spacer(),
                      if (quoteLine != null && !blocked)
                        Text(
                          formatMoney(quoteLine!.lineTotal),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                    ],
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
