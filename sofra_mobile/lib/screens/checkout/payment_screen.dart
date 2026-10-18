import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order_type.dart';
import '../../providers/cart_provider.dart';
import '../../providers/checkout_provider.dart';
import '../../services/card_payment_gateway.dart';
import '../../services/order_service.dart';
import '../../services/payment_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/routes.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/form_message.dart';
import '../../widgets/state_views.dart';
import 'widgets/payment_method_tile.dart';
import 'widgets/payment_outcome_view.dart';

/// Sazetak onoga sto se placa; hvata se prije kreiranja narudzbe, jer se korpa tada isprazni.
class _Summary {
  const _Summary({required this.title, required this.subtitle, required this.total});

  final String title;
  final String subtitle;
  final double total;
}

/// Placanje (m05): izbor kartica/gotovina, potvrda s konacnim iznosom, pa kreiranje narudzbe i placanje. Bez
/// [orderId] naruceuje se sadrzaj korpe; s njim se placa vec kreirana narudzba (npr. kad kartica nije prosla).
class PaymentScreen extends StatelessWidget {
  const PaymentScreen({super.key, this.orderId});

  final int? orderId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) {
        final cart = context.read<CartProvider>();
        final checkout = CheckoutProvider(
          orders: context.read<OrderService>(),
          payments: context.read<PaymentService>(),
          gateway: context.read<CardPaymentGateway>(),
          request: orderId == null ? cart.buildRequest() : null,
          onOrderPlaced: cart.clear,
        );
        if (orderId != null) checkout.loadOrder(orderId!);
        return checkout;
      },
      child: _PaymentView(orderId: orderId),
    );
  }
}

class _PaymentView extends StatefulWidget {
  const _PaymentView({required this.orderId});

  final int? orderId;

  @override
  State<_PaymentView> createState() => _PaymentViewState();
}

class _PaymentViewState extends State<_PaymentView> {
  late final CheckoutProvider _checkout = context.read<CheckoutProvider>();
  late final _Summary? _cartSummary = widget.orderId == null ? _summaryFromCart(context.read<CartProvider>()) : null;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    _checkout.addListener(_onChanged);
  }

  @override
  void dispose() {
    _checkout.removeListener(_onChanged);
    super.dispose();
  }

  static _Summary? _summaryFromCart(CartProvider cart) {
    final total = cart.quote?.total;
    if (total == null) return null;
    final table = cart.table;
    final count = cart.itemCount;
    return _Summary(
      title: cart.type == OrderType.dineIn && table != null
          ? 'Narudžba · ${table.label}'
          : 'Narudžba · ${cart.type.label}',
      subtitle: '$count ${pluralize(count, one: 'stavka', few: 'stavke', many: 'stavki')} · uklj. PDV i popust',
      total: total,
    );
  }

  _Summary? _summary() {
    final order = _checkout.order;
    if (order == null) return _cartSummary;
    final count = order.items.length;
    return _Summary(
      title: order.tableNumber != null ? 'Narudžba · Sto ${order.tableNumber}' : 'Narudžba · ${order.type.label}',
      subtitle: '$count ${pluralize(count, one: 'stavka', few: 'stavke', many: 'stavki')} · uklj. PDV i popust',
      total: order.total,
    );
  }

  /// Placeno karticom: odmah na pracenje narudzbe, s potvrdom.
  void _onChanged() {
    if (_checkout.phase == CheckoutPhase.paid && !_left && mounted) {
      _left = true;
      showAppToast(context, 'Plaćanje je potvrđeno. Narudžba ${_checkout.order!.number} je poslana u restoran.');
      _openTracking();
    }
  }

  void _openTracking() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.orderTracking, (route) => route.isFirst, arguments: _checkout.order!.id);
  }

  void _goHome() => Navigator.of(context).popUntil((route) => route.isFirst);

  Future<void> _confirmAndSubmit(double total) async {
    final card = _checkout.method == PayMethod.card;
    final amount = formatMoney(total);
    final confirmed = await showConfirmDialog(
      context,
      title: card ? 'Potvrdi plaćanje' : 'Potvrdi narudžbu',
      message: card
          ? 'Karticom će biti naplaćeno $amount. Narudžba se odmah šalje u restoran, a podatke kartice unosite u sljedećem koraku.'
          : 'Narudžba se odmah šalje u restoran. Iznos od $amount plaćate gotovinom osoblju.',
      confirmLabel: card ? 'Potvrdi i plati' : 'Pošalji narudžbu',
    );
    if (confirmed && mounted) await _checkout.submit();
  }

  Future<void> _confirmCancel() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Otkazati narudžbu?',
      message: 'Narudžba ${_checkout.order!.number} će biti otkazana i neće se pripremati.',
      confirmLabel: 'Otkaži narudžbu',
      cancelLabel: 'Ne otkazuj',
      danger: true,
    );
    if (confirmed && mounted) await _checkout.cancelOrder();
  }

  @override
  Widget build(BuildContext context) {
    final checkout = context.watch<CheckoutProvider>();
    final phase = checkout.phase;

    return PopScope(
      canPop: phase == CheckoutPhase.choosing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || checkout.busy) return;
        if (phase == CheckoutPhase.cancelled) {
          _goHome();
        } else if (checkout.order != null) {
          _openTracking();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Plaćanje'),
          automaticallyImplyLeading: false,
          leading: checkout.busy ? null : const BackButton(),
        ),
        body: SafeArea(child: _body(context, checkout)),
      ),
    );
  }

  Widget _body(BuildContext context, CheckoutProvider checkout) {
    return switch (checkout.phase) {
      CheckoutPhase.choosing => _choosing(context, checkout),
      CheckoutPhase.placingOrder => const LoadingView(message: 'Šaljemo narudžbu…'),
      CheckoutPhase.startingCard => const LoadingView(message: 'Pripremamo plaćanje…'),
      CheckoutPhase.cardSheet => const LoadingView(message: 'Unesite podatke kartice…'),
      CheckoutPhase.confirming => const PaymentOutcomeView.processing(),
      CheckoutPhase.paid => const PaymentOutcomeView.processing(
        title: 'Plaćanje je potvrđeno',
        message: 'Otvaramo praćenje narudžbe…',
      ),
      CheckoutPhase.cashPlaced => PaymentOutcomeView.cash(
        total: checkout.order!.total,
        orderNumber: checkout.order!.number,
        dineIn: checkout.order!.type == OrderType.dineIn,
        onTrack: _openTracking,
      ),
      CheckoutPhase.cardNotCompleted => PaymentOutcomeView.cardProblem(
        orderNumber: checkout.order!.number,
        problem: checkout.cardProblem ?? 'Plaćanje karticom nije dovršeno.',
        error: checkout.error,
        onRetry: checkout.retryCard,
        onCash: checkout.switchToCash,
        onCancelOrder: checkout.order!.isCancellable ? _confirmCancel : null,
        onTrack: _openTracking,
      ),
      CheckoutPhase.confirmationDelayed => PaymentOutcomeView.delayed(
        onCheckAgain: checkout.checkAgain,
        onTrack: _openTracking,
      ),
      CheckoutPhase.cancelled => PaymentOutcomeView.cancelled(orderNumber: checkout.order!.number, onDone: _goHome),
    };
  }

  Widget _choosing(BuildContext context, CheckoutProvider checkout) {
    final summary = _summary();
    if (summary == null) {
      final error = checkout.error;
      return error != null
          ? ErrorView(message: error, onRetry: () => checkout.loadOrder(widget.orderId!))
          : const LoadingView();
    }

    final theme = Theme.of(context);
    final card = checkout.method == PayMethod.card;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.section),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(summary.title, style: theme.textTheme.titleSmall),
                            Text(summary.subtitle, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                          ],
                        ),
                      ),
                      Text(
                        formatMoney(summary.total),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              Text('Način plaćanja', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.gap),
              PaymentMethodTile(
                icon: Icons.credit_card,
                title: PayMethod.card.label,
                subtitle: checkout.cardAvailable
                    ? PayMethod.card.description
                    : 'Kartično plaćanje nije podešeno u ovoj verziji aplikacije.',
                selected: card,
                enabled: checkout.cardAvailable,
                onTap: () => checkout.selectMethod(PayMethod.card),
              ),
              const SizedBox(height: AppSpacing.gap),
              PaymentMethodTile(
                icon: Icons.payments_outlined,
                title: PayMethod.cash.label,
                subtitle: PayMethod.cash.description,
                selected: !card,
                onTap: () => checkout.selectMethod(PayMethod.cash),
              ),
              const SizedBox(height: AppSpacing.section),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 18, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      card
                          ? 'Iznos se obračunava na serveru. Plaćanje karticom se potvrđuje tek nakon Stripe verifikacije.'
                          : 'Iznos se obračunava na serveru. Gotovinu naplaćuje osoblje restorana.',
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ),
                ],
              ),
              if (checkout.error != null) ...[
                const SizedBox(height: AppSpacing.section),
                FormMessage.error(checkout.error!),
              ],
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          elevation: 8,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _confirmAndSubmit(summary.total),
                icon: Icon(card ? Icons.lock_outline : Icons.check),
                label: Text(
                  card
                      ? 'Plati karticom · ${formatMoney(summary.total)}'
                      : 'Pošalji narudžbu · ${formatMoney(summary.total)}',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
