import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/order_detail.dart';
import '../../models/order_status.dart';
import '../../models/order_type.dart';
import '../../models/payment_status.dart';
import '../../providers/cart_provider.dart';
import '../../providers/order_detail_provider.dart';
import '../../services/order_service.dart';
import '../../services/review_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/routes.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/order_totals.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_pill.dart';

/// Detalji zavrsene ili otkazane narudzbe (m08): podaci o narudzbi, stavke sa cijenama zamrznutim u trenutku
/// narudzbe, iznosi, vremena statusa i akcije - ponovi narudzbu, ocijeni, racun u PDF-u.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => OrderDetailProvider(
        orderId: orderId,
        orders: context.read<OrderService>(),
        reviews: context.read<ReviewService>(),
      )..load(),
      child: const _DetailView(),
    );
  }
}

class _DetailView extends StatefulWidget {
  const _DetailView();

  @override
  State<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<_DetailView> {
  bool _reordering = false;

  Future<void> _reorder(OrderDetail order) async {
    final cart = context.read<CartProvider>();
    final navigator = Navigator.of(context);
    setState(() => _reordering = true);
    try {
      final result = await cart.addFromOrder(order.items);
      if (!mounted) return;
      if (result.added == 0) {
        showAppToast(context, 'Nijedno jelo iz ove narudžbe trenutno nije dostupno.', isError: true);
      } else if (result.skipped.isEmpty) {
        showAppToast(context, 'Jela iz narudžbe ${order.number} su dodana u korpu.');
        navigator.pushNamed(AppRoutes.cart);
      } else {
        await _showSkipped(result.skipped);
        navigator.pushNamed(AppRoutes.cart);
      }
    } on ApiException catch (e) {
      if (mounted) showAppToast(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  Future<void> _showSkipped(List<String> skipped) => showDialog<void>(
    context: context,
    builder: (context) => AppDialog(
      title: 'Neka jela nisu dodana',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ostala jela su u korpi. Ova trenutno nisu dostupna pa su preskočena:'),
          const SizedBox(height: 8),
          for (final name in skipped) Text('• $name'),
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Otvori korpu'))],
    ),
  );

  Future<void> _review(OrderDetailProvider detail) async {
    final saved = await Navigator.of(context).pushNamed(AppRoutes.orderReview, arguments: detail.orderId);
    if (saved == true) await detail.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<OrderDetailProvider>();
    final order = detail.order;

    return Scaffold(
      appBar: AppBar(
        title: Text(order?.number ?? 'Narudžba'),
        actions: [if (order != null) StatusPill.order(order.status), const SizedBox(width: AppSpacing.section)],
      ),
      body: SafeArea(
        child: switch ((order, detail.loading, detail.error)) {
          (null, true, _) => const LoadingView(),
          (null, _, final error?) => ErrorView(message: error, onRetry: detail.load),
          (null, _, _) => const LoadingView(),
          (final order?, _, _) => RefreshIndicator(
            onRefresh: () => detail.load(silent: true),
            child: ListView(
              padding: AppSpacing.screen,
              children: [
                _InfoCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _ItemsCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _TimesCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _Actions(
                  order: order,
                  reviewBlocker: detail.reviewBlocker,
                  reordering: _reordering,
                  onReorder: () => _reorder(order),
                  onReview: () => _review(detail),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.order});

  final OrderDetail order;

  String get _pickup =>
      order.type == OrderType.dineIn && order.tableNumber != null ? 'Za stolom · sto ${order.tableNumber}' : order.type.label;

  String get _paymentStatus => switch (order.paymentStatus) {
    PaymentStatus.succeeded => 'Plaćeno',
    PaymentStatus.refunded => 'Povrat sredstava izvršen',
    PaymentStatus.failed || PaymentStatus.pending when order.status == OrderStatus.cancelled => 'Nije plaćeno',
    PaymentStatus.failed => 'Plaćanje nije uspjelo',
    PaymentStatus.pending => 'Plaćanje u obradi',
    null => order.status == OrderStatus.cancelled ? 'Nije plaćeno' : 'Čeka plaćanje',
  };

  Color get _paymentColor => switch (order.paymentStatus) {
    PaymentStatus.succeeded => AppColors.success,
    PaymentStatus.failed => AppColors.danger,
    _ => AppColors.dark,
  };

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          children: [
            _InfoRow(icon: Icons.calendar_today_outlined, label: 'Datum', value: formatDateTime(order.createdAt)),
            _InfoRow(icon: Icons.place_outlined, label: 'Preuzimanje', value: _pickup),
            if (order.waiterName != null)
              _InfoRow(icon: Icons.person_outline, label: 'Konobar', value: order.waiterName!),
            _InfoRow(icon: Icons.credit_card_outlined, label: 'Plaćanje', value: order.paymentMethodName ?? '—'),
            _InfoRow(icon: Icons.check, label: 'Status plaćanja', value: _paymentStatus, valueColor: _paymentColor),
            if (order.cancelReason != null)
              _InfoRow(icon: Icons.info_outline, label: 'Razlog otkazivanja', value: order.cancelReason!),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, this.valueColor});

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 120,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Stavke', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.gap),
            for (final line in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.name, style: theme.textTheme.bodyLarge),
                              Text(
                                '${line.quantity} × ${formatMoney(line.unitPrice)}',
                                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        Text(formatMoney(line.lineTotal), style: theme.textTheme.bodyLarge),
                      ],
                    ),
                    if (line.note != null)
                      Text(line.note!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
            if (order.note != null) ...[
              const SizedBox(height: 4),
              Text('Napomena: ${order.note}', style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.gap),
              child: Divider(),
            ),
            OrderTotals(
              subtotal: order.subtotal,
              discount: order.discount,
              tax: order.tax,
              total: order.total,
              promoCode: order.promotionCode,
            ),
          ],
        ),
      ),
    );
  }
}

/// Vremena u kojima je narudzba dosla u svaki status; prikazuju se samo oni koje je stvarno prosla.
class _TimesCard extends StatelessWidget {
  const _TimesCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reached = [
      for (final status in OrderStatus.values)
        if (order.reachedAt(status) case final at?) (status, at),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tok narudžbe', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.gap),
            for (final (status, at) in reached)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(status == OrderStatus.pending ? 'Primljena' : status.label),
                    ),
                    Text(formatDateTime(at), style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.order,
    required this.reviewBlocker,
    required this.reordering,
    required this.onReorder,
    required this.onReview,
  });

  final OrderDetail order;
  final String? reviewBlocker;
  final bool reordering;
  final VoidCallback onReorder;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: reordering ? null : onReorder,
                icon: reordering
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.repeat),
                label: const Text('Ponovi'),
              ),
            ),
            const SizedBox(width: AppSpacing.gap),
            Expanded(
              child: Tooltip(
                message: reviewBlocker ?? '',
                child: FilledButton.icon(
                  onPressed: reviewBlocker == null ? onReview : null,
                  icon: const Icon(Icons.star_outline),
                  label: const Text('Ocijeni'),
                ),
              ),
            ),
          ],
        ),
        if (reviewBlocker != null) ...[
          const SizedBox(height: 6),
          Text(reviewBlocker!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        ],
        const SizedBox(height: AppSpacing.gap),
        TextButton.icon(
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.orderReceipt, arguments: order),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Preuzmi račun (PDF)'),
        ),
      ],
    );
  }
}
