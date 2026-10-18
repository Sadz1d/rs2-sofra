import 'package:flutter/material.dart';

import '../../../models/dining_table.dart';
import '../../../theme/app_theme.dart';

/// Sto za narudzbu "za stolom": odabrani sto (ili poziv da se odabere) i dugme za skeniranje QR koda / unos koda.
class TableCard extends StatelessWidget {
  const TableCard({super.key, required this.table, required this.onSelect});

  final DiningTable? table;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = table != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Icon(selected ? Icons.table_restaurant_outlined : Icons.place_outlined, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(table?.label ?? 'Sto nije odabran', style: theme.textTheme.titleSmall),
                  Text(
                    selected ? 'Narudžba stiže na ovaj sto.' : 'Skenirajte QR kod na stolu ili unesite kod stola.',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.gap),
            OutlinedButton.icon(
              onPressed: onSelect,
              icon: const Icon(Icons.qr_code_scanner),
              label: Text(selected ? 'Promijeni' : 'QR'),
            ),
          ],
        ),
      ),
    );
  }
}
