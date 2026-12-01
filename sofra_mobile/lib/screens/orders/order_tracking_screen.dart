import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/order_detail.dart';
import '../../models/order_status.dart';
import '../../models/order_type.dart';
import '../../models/payment_status.dart';
import '../../providers/order_tracking_provider.dart';
import '../../services/card_payment_gateway.dart';
import '../../services/order_service.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/routes.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/order_totals.dart';
import '../../widgets/state_views.dart';
import 'widgets/order_timeline.dart';

/// Pracenje narudzbe (m06): trenutni status, koraci do isporuke s vremenima, stavke i iznosi, placanje i akcije koje
/// server dozvoljava. Azurira se uzivo preko SignalR-a, bez rucnog osvjezavanja.
class OrderTrackingScreen extends StatelessWidget {
  const OrderTrackingScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => OrderTrackingProvider(
        orderId: orderId,
        orders: context.read<OrderService>(),
        signalR: context.read<SignalRService>(),
      )..load(),
      child: const _TrackingView(),
    );
  }
}

class _TrackingView extends StatelessWidget {
  const _TrackingView();

  Future<void> _confirmCancel(BuildContext context, OrderTrackingProvider tracking) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Otkazati narudžbu?',
      message: 'Narudžba ${tracking.order!.number} će biti otkazana i neće se pripremati.',
      confirmLabel: 'Otkaži narudžbu',
      cancelLabel: 'Ne otkazuj',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    await tracking.cancel();
    if (context.mounted && tracking.actionError == null) {
      showAppToast(context, 'Narudžba ${tracking.order!.number} je otkazana.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracking = context.watch<OrderTrackingProvider>();
    final order = tracking.order;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Narudžba'),
        actions: [
          if (order != null) _PaymentChip(order: order),
          const SizedBox(width: AppSpacing.section),
        ],
      ),
      body: SafeArea(
        child: switch ((order, tracking.loading, tracking.error)) {
          (null, true, _) => const LoadingView(),
          (null, _, final error?) => ErrorView(message: error, onRetry: tracking.load),
          (null, _, _) => const LoadingView(),
          (final order?, _, _) => RefreshIndicator(
            onRefresh: () => tracking.load(silent: true),
            child: ListView(
              padding: AppSpacing.screen,
              children: [
                if (tracking.connectionLost) ...[const _ConnectionBanner(), const SizedBox(height: AppSpacing.gap)],
                _StatusCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _ProgressCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _ItemsCard(order: order),
                const SizedBox(height: AppSpacing.section),
                _Actions(order: order, tracking: tracking, onCancel: () => _confirmCancel(context, tracking)),
              ],
            ),
          ),
        },
      ),
    );
  }
}

class _PaymentChip extends StatelessWidget {
  const _PaymentChip({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch ((order.isPaid, order.paymentStatus)) {
      (true, _) => ('Plaćeno', AppColors.success),
      (_, PaymentStatus.pending) => ('Plaćanje u obradi', AppColors.primary),
      (_, PaymentStatus.failed) => ('Plaćanje nije uspjelo', AppColors.danger),
      _ when order.status == OrderStatus.cancelled => ('Otkazana', AppColors.muted),
      _ => ('Čeka plaćanje', AppColors.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap),
      decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.control)),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Veza uživo je prekinuta. Stanje narudžbe se osvježava čim se veza vrati.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tamna kartica s trenutnim statusom (kao na pocetnom ekranu).
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final place = order.type == OrderType.dineIn && order.tableNumber != null
        ? 'Sto ${order.tableNumber}'
        : order.type.label;
    return Card(
      color: AppColors.dark,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(AppRadius.control)),
              child: Icon(_icon(order.status), color: Colors.white),
            ),
            const SizedBox(width: AppSpacing.section),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Trenutni status', style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70)),
                  Text(order.status.label, style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
                  Text('${order.number} · $place', style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70)),
                  if (order.estimatedReadyAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Procijenjeno vrijeme spremnosti: oko ${formatTime(order.estimatedReadyAt!)}',
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _icon(OrderStatus status) => switch (status) {
    OrderStatus.pending => Icons.receipt_long,
    OrderStatus.confirmed => Icons.thumb_up_alt_outlined,
    OrderStatus.inPreparation => Icons.soup_kitchen_outlined,
    OrderStatus.ready => Icons.notifications_active_outlined,
    OrderStatus.delivered => Icons.room_service_outlined,
    OrderStatus.completed => Icons.check_circle_outline,
    OrderStatus.cancelled => Icons.cancel_outlined,
  };
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget body;
    if (order.status == OrderStatus.cancelled) {
      final cancelledAt = order.cancelledAt;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Narudžba je otkazana', style: theme.textTheme.titleSmall),
          if (cancelledAt != null)
            Text(
              '${formatDate(cancelledAt)} u ${formatTime(cancelledAt)}',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          if (order.cancelReason != null) ...[
            const SizedBox(height: 4),
            Text('Razlog: ${order.cancelReason}', style: theme.textTheme.bodyMedium),
          ],
        ],
      );
    } else {
      body = OrderTimeline(order: order);
    }

    return Card(
      child: Padding(padding: const EdgeInsets.all(AppSpacing.section), child: body),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.order});

  final OrderDetail order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final method = order.paymentMethodName?.toLowerCase();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Stavke (${order.itemCount})', style: theme.textTheme.titleSmall)),
                if (order.waiterName != null)
                  Text(
                    'Konobar: ${order.waiterName}',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gap),
            for (final line in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('${line.quantity}× ${line.name}')),
                        Text(formatMoney(line.lineTotal)),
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
              totalLabel: order.isPaid && method != null ? 'Ukupno (plaćeno: $method)' : 'Ukupno',
            ),
          ],
        ),
      ),
    );
  }
}

/// Placanje i akcije. Dugmad za promjenu statusa dolaze iskljucivo iz `allowedTransitions` koje vraca server - klijent
/// ne odlucuje sam sta je dozvoljeno.
class _Actions extends StatelessWidget {
  const _Actions({required this.order, required this.tracking, required this.onCancel});

  final OrderDetail order;
  final OrderTrackingProvider tracking;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardAvailable = context.read<CardPaymentGateway>().isConfigured;
    final showPayment = !order.isPaid && order.status != OrderStatus.cancelled;

    final paymentText = switch (order.paymentStatus) {
      PaymentStatus.pending => 'Plaćanje karticom se obrađuje. Potvrda će se pojaviti ovdje čim stigne.',
      PaymentStatus.failed => 'Plaćanje karticom nije uspjelo. Možete pokušati ponovo ili platiti gotovinom osoblju.',
      _ => 'Narudžba još nije plaćena. Platite karticom u aplikaciji ili gotovinom osoblju.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPayment) ...[
          Text(paymentText, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
          const SizedBox(height: AppSpacing.gap),
          FilledButton.icon(
            onPressed: order.canPayByCard && cardAvailable
                ? () => Navigator.of(context).pushNamed(AppRoutes.checkout, arguments: order.id).then((_) {
                    if (context.mounted) tracking.load(silent: true);
                  })
                : null,
            icon: const Icon(Icons.credit_card),
            label: const Text('Plati karticom'),
          ),
          if (!cardAvailable) ...[
            const SizedBox(height: 4),
            Text(
              'Kartično plaćanje nije podešeno u ovoj verziji aplikacije.',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: AppSpacing.gap),
        ],
        for (final transition in order.allowedTransitions)
          if (transition.status == OrderStatus.cancelled)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
              ),
              onPressed: tracking.cancelling ? null : onCancel,
              icon: tracking.cancelling
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.close),
              label: const Text('Otkaži narudžbu'),
            ),
        if (!order.allowedTransitions.any((transition) => transition.status == OrderStatus.cancelled))
          if (_cancelBlockedReason(order.status) case final reason?) ...[
            const OutlinedButton(onPressed: null, child: Text('Otkaži narudžbu')),
            const SizedBox(height: 4),
            Text(reason, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
          ],
        if (tracking.actionError != null) ...[
          const SizedBox(height: AppSpacing.gap),
          Text(tracking.actionError!, style: const TextStyle(color: AppColors.danger)),
        ],
      ],
    );
  }

  /// Zasto se narudzba vise ne moze otkazati (null kad otkazivanje nije ni predvidjeno, npr. otkazana ili zavrsena).
  static String? _cancelBlockedReason(OrderStatus status) => switch (status) {
    OrderStatus.inPreparation || OrderStatus.ready => 'Priprema je već počela, pa se narudžba više ne može otkazati.',
    OrderStatus.delivered => 'Narudžba je isporučena i ne može se otkazati.',
    _ => null,
  };
}
