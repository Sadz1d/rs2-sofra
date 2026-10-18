import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/menu_item.dart';
import '../providers/cart_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatting.dart';
import 'app_toast.dart';
import 'quantity_stepper.dart';

/// Brzo dodavanje s kartice jela: kolicina i opciona napomena, pa "Dodaj u korpu".
Future<void> showAddToCartSheet(BuildContext context, MenuItem item) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.background,
    builder: (_) => _AddToCartSheet(item: item, parentContext: context),
  );
}

class _AddToCartSheet extends StatefulWidget {
  const _AddToCartSheet({required this.item, required this.parentContext});

  final MenuItem item;

  /// Kontekst ekrana ispod sheeta - toast se prikazuje na njemu, jer sheet nestaje odmah nakon dodavanja.
  final BuildContext parentContext;

  @override
  State<_AddToCartSheet> createState() => _AddToCartSheetState();
}

class _AddToCartSheetState extends State<_AddToCartSheet> {
  final _note = TextEditingController();
  int _quantity = 1;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _add() {
    final item = widget.item;
    // Stavka je u korpi odmah, a rekapitulaciju iznosa servis trazi u pozadini - sheet ne ceka na nju.
    unawaited(context.read<CartProvider>().add(item, quantity: _quantity, note: _note.text));
    final messenger = widget.parentContext;
    Navigator.of(context).pop();
    if (messenger.mounted) showAppToast(messenger, '${item.name} je dodano u korpu.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenInset,
          0,
          AppSpacing.screenInset,
          AppSpacing.section + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(item.name, style: theme.textTheme.titleMedium)),
                const SizedBox(width: AppSpacing.gap),
                Text(
                  formatMoney(item.price),
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.section),
            TextField(
              controller: _note,
              maxLength: CartProvider.maxItemNoteLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Napomena za ovo jelo (opcionalno)',
                prefixIcon: Icon(Icons.chat_bubble_outline),
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            Row(
              children: [
                QuantityStepper(
                  quantity: _quantity,
                  onDecrease: _quantity > 1 ? () => setState(() => _quantity--) : null,
                  onIncrease: _quantity < CartProvider.maxQuantity ? () => setState(() => _quantity++) : null,
                ),
                const SizedBox(width: AppSpacing.gap),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _add,
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Dodaj u korpu'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
