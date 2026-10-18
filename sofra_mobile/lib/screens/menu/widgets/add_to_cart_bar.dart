import 'package:flutter/material.dart';

import '../../../models/menu_item.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';

/// Mjesto za dodavanje jela u korpu na dnu detalja jela. PRIVREMENO onemoguceno: korpa se gradi u sljedecem koraku
/// (Faza 4), kad ovo dugme dobija kolicinu i stvarnu radnju. Razlog nedostupnosti je vidljiv ispod dugmeta.
class AddToCartBar extends StatelessWidget {
  const AddToCartBar({super.key, required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final reason = item.isAvailable ? 'Naručivanje stiže u sljedećem koraku.' : 'Jelo trenutno nije dostupno.';

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.gap, AppSpacing.screenInset, AppSpacing.gap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                reason,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.shopping_cart_outlined),
                label: Text('Dodaj u korpu · ${formatMoney(item.price)}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
