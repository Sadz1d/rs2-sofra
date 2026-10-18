import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/dining_table.dart';
import '../../models/order_type.dart';
import '../../providers/cart_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/routes.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/form_message.dart';
import '../../widgets/order_totals.dart';
import '../../widgets/state_views.dart';
import 'widgets/cart_line_tile.dart';
import 'widgets/table_card.dart';

/// Korpa: tip narudzbe (za stolom / za ponijeti), sto, stavke s kolicinom, napomena za kuhinju, promo kod i iznosi
/// koje racuna server. Pri otvaranju se stavke uporede s aktuelnim menijem (nedostupno jelo, nova cijena).
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartProvider _cart = context.read<CartProvider>();
  late final _note = TextEditingController(text: _cart.note);
  final _promo = TextEditingController();
  String? _promoError;
  bool _applyingPromo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cart.refresh());
  }

  @override
  void dispose() {
    _note.dispose();
    _promo.dispose();
    super.dispose();
  }

  Future<void> _selectTable() async {
    // Rute se prave bez tipa u onGenerateRoute, pa se rezultat provjerava ovdje (null = gost je odustao).
    final result = await Navigator.of(context).pushNamed(AppRoutes.selectTable);
    if (result is DiningTable) await _cart.setTable(result);
  }

  Future<void> _applyPromo() async {
    setState(() {
      _applyingPromo = true;
      _promoError = null;
    });
    final error = await _cart.applyPromo(_promo.text);
    if (!mounted) return;
    setState(() {
      _applyingPromo = false;
      _promoError = error;
      if (error == null) _promo.clear();
    });
  }

  Future<void> _emptyCart() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Isprazniti korpu?',
      message: 'Sve stavke bit će uklonjene iz korpe.',
      confirmLabel: 'Isprazni',
      danger: true,
    );
    if (confirmed && mounted) await _cart.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Korpa'),
        actions: [if (!cart.isEmpty) TextButton(onPressed: _emptyCart, child: const Text('Isprazni'))],
      ),
      body: cart.isEmpty ? _empty(context) : _content(context, cart),
      bottomNavigationBar: cart.isEmpty ? null : _CheckoutBar(cart: cart),
    );
  }

  Widget _empty(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const EmptyView(message: 'Korpa je prazna. Dodajte jela iz menija.', icon: Icons.shopping_cart_outlined),
      const SizedBox(height: AppSpacing.section),
      FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Pogledaj meni')),
    ],
  );

  Widget _content(BuildContext context, CartProvider cart) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: AppSpacing.screen,
      children: [
        SegmentedButton<OrderType>(
          showSelectedIcon: false,
          segments: [for (final type in OrderType.values) ButtonSegment(value: type, label: Text(type.label))],
          selected: {cart.type},
          onSelectionChanged: (selection) => cart.setType(selection.first),
        ),
        const SizedBox(height: AppSpacing.gap),
        if (cart.type == OrderType.dineIn) TableCard(table: cart.table, onSelect: _selectTable) else _TakeawayInfo(),
        const SizedBox(height: AppSpacing.gap),
        if (cart.hasBlockingIssues) ...[
          _UnavailableBanner(onRemove: cart.removeUnavailable),
          const SizedBox(height: AppSpacing.gap),
        ],
        for (final line in cart.lines) ...[
          CartLineTile(
            line: line,
            issue: cart.issues[line.menuItemId],
            quoteLine: cart.quote?.lineFor(line.menuItemId),
            onQuantityChanged: (quantity) => cart.setQuantity(line, quantity),
            onRemove: () => cart.remove(line),
          ),
          const SizedBox(height: AppSpacing.gap),
        ],
        TextField(
          controller: _note,
          maxLength: CartProvider.maxOrderNoteLength,
          textCapitalization: TextCapitalization.sentences,
          onChanged: cart.setNote,
          decoration: const InputDecoration(
            hintText: 'Napomena za kuhinju (opcionalno)',
            prefixIcon: Icon(Icons.chat_bubble_outline),
            counterText: '',
          ),
        ),
        const SizedBox(height: AppSpacing.gap),
        _promoSection(cart),
        const SizedBox(height: AppSpacing.section),
        _totals(cart),
      ],
    );
  }

  Widget _promoSection(CartProvider cart) {
    final code = cart.promoCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cart.promoNotice != null) ...[FormMessage.error(cart.promoNotice!), const SizedBox(height: AppSpacing.gap)],
        if (code != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Promo kod $code je primijenjen.', style: const TextStyle(color: AppColors.success)),
                  ),
                  TextButton(onPressed: cart.removePromo, child: const Text('Ukloni')),
                ],
              ),
            ),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Promo kod',
                  controller: _promo,
                  maxLength: 30,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  enabled: !_applyingPromo,
                  serverErrors: _promoError == null ? null : [_promoError!],
                  onSubmitted: (_) => _applyPromo(),
                ),
              ),
              const SizedBox(width: AppSpacing.gap),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.dark),
                  onPressed: _applyingPromo ? null : _applyPromo,
                  child: _applyingPromo
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Primijeni'),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _totals(CartProvider cart) {
    final quote = cart.quote;
    final Widget body;
    if (quote != null) {
      body = OrderTotals(
        subtotal: quote.subtotal,
        discount: quote.discount,
        tax: quote.tax,
        total: quote.total,
        taxRatePercent: quote.taxRatePercent,
        promoCode: quote.promotionCode,
      );
    } else if (cart.quoteError != null) {
      body = Column(
        children: [
          Text(
            cart.quoteError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.danger),
          ),
          const SizedBox(height: AppSpacing.gap),
          OutlinedButton.icon(
            onPressed: cart.retryQuote,
            icon: const Icon(Icons.refresh),
            label: const Text('Pokušaj ponovo'),
          ),
        ],
      );
    } else if (cart.hasBlockingIssues) {
      body = const Text(
        'Iznos se prikazuje kad uklonite nedostupna jela.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted),
      );
    } else {
      body = const Padding(
        padding: EdgeInsets.all(AppSpacing.gap),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        // Dok se iznos osvjezava prikazuje se posljednji poznat, samo prigusen, da se prikaz ne "trese" pri svakoj promjeni.
        child: Opacity(opacity: cart.quoting && quote != null ? 0.5 : 1, child: body),
      ),
    );
  }
}

class _TakeawayInfo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap),
        child: Row(
          children: [
            const Icon(Icons.shopping_bag_outlined, color: AppColors.primary),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              child: Text(
                'Za ponijeti: narudžbu preuzimate u restoranu kad bude spremna.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnavailableBanner extends StatelessWidget {
  const _UnavailableBanner({required this.onRemove});

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormMessage.error('Neka jela u korpi više nisu dostupna. Uklonite ih da biste nastavili.'),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRemove, child: const Text('Ukloni nedostupna jela')),
      ],
    );
  }
}

/// Donja traka: "Nastavi na placanje" s iznosom koji je vratio server. Dok nastavak nije moguc, dugme je
/// onemoguceno, a razlog pise iznad njega.
class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.cart});

  final CartProvider cart;

  @override
  Widget build(BuildContext context) {
    final blocker = cart.checkoutBlocker;
    final total = cart.quote?.total;
    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.section),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (blocker != null) ...[
                Text(
                  blocker,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: blocker == null ? () => Navigator.of(context).pushNamed(AppRoutes.checkout) : null,
                child: Text(total == null ? 'Nastavi na plaćanje' : 'Nastavi na plaćanje · ${formatMoney(total)}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
