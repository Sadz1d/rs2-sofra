import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/app_notification.dart';
import '../../models/notification_type.dart';
import '../../models/signalr_event.dart';
import '../../providers/notification_provider.dart';
import '../../services/menu_service.dart';
import '../../services/news_service.dart';
import '../../services/notification_service.dart';
import '../../services/order_service.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/paged_list_view.dart';

/// Lista notifikacija gosta (m12): grupisane na "Danas" i "Ranije", s filterom nepročitanih. Dodir na notifikaciju
/// oznacava je procitanom i otvara narudzbu ili rezervaciju na koju se odnosi, a "Oznaci sve procitanim" u zaglavlju
/// oznacava sve odjednom. Lista se sama osvjezava kad stigne nova notifikacija preko SignalR-a.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationService _service = context.read<NotificationService>();
  late final NotificationProvider _counter = context.read<NotificationProvider>();
  late final PagedListController<AppNotification> _items = PagedListController(
    fetch: (page, size) => _service.list(page, size, unreadOnly: _unreadOnly),
  );
  late final StreamSubscription<SignalREvent> _pushes;

  bool _unreadOnly = false;
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _items.refresh();
    _pushes = context
        .read<SignalRService>()
        .rawEvents
        .where((event) => event.method == 'notificationReceived')
        .listen((_) => _items.refresh());
  }

  @override
  void dispose() {
    _pushes.cancel();
    _items.dispose();
    super.dispose();
  }

  void _setUnreadOnly(bool value) {
    setState(() => _unreadOnly = value);
    _items.refresh(clear: true);
  }

  Future<void> _markAllRead() async {
    setState(() => _markingAll = true);
    try {
      await _service.markAllRead();
      _items.update((_) => true, (item) => item.asRead());
      if (_unreadOnly) await _items.refresh();
      await _counter.refreshUnreadCount();
      if (mounted) showAppToast(context, 'Sve notifikacije su označene kao pročitane.');
    } on ApiException catch (e) {
      if (mounted) showAppToast(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (!notification.isRead) {
      _items.update((item) => item.id == notification.id, (item) => item.asRead());
      unawaited(_markRead(notification));
    }
    await _openTarget(notification);
  }

  Future<void> _markRead(AppNotification notification) async {
    try {
      await _service.markRead(notification.id);
      await _counter.refreshUnreadCount();
    } on ApiException catch (e) {
      // Oznaka nije sacuvana: vraca se stanje sa servera da lista i brojac ostanu tacni.
      await _items.refresh();
      if (mounted) showAppToast(context, e.message, isError: true);
    }
  }

  /// Otvara zapis na koji se notifikacija odnosi: narudzbu, rezervaciju, obavijest ili jelo koje je ocijenjeno.
  /// Promocije nemaju odrediste.
  Future<void> _openTarget(AppNotification notification) async {
    final id = notification.referenceId;
    if (id == null) return;
    final navigator = Navigator.of(context);

    switch (notification.type) {
      case NotificationType.reservation:
        await navigator.pushNamed(AppRoutes.reservationDetail, arguments: id);
      case NotificationType.news:
        try {
          final news = await context.read<NewsService>().byId(id);
          await navigator.pushNamed(AppRoutes.newsDetail, arguments: news);
        } on ApiException catch (e) {
          if (mounted) showAppToast(context, e.message, isError: true);
        }
      case NotificationType.review:
        try {
          final item = await context.read<MenuService>().item(id);
          await navigator.pushNamed(AppRoutes.menuItem, arguments: item);
        } on ApiException catch (e) {
          if (mounted) showAppToast(context, e.message, isError: true);
        }
      case NotificationType.orderStatus || NotificationType.payment:
        try {
          final order = await context.read<OrderService>().byId(id);
          // Narudzba u toku se prati uzivo, zavrsena ili otkazana ima svoj pregled.
          await navigator.pushNamed(
            order.status.isInProgress ? AppRoutes.orderTracking : AppRoutes.orderDetail,
            arguments: id,
          );
        } on ApiException catch (e) {
          if (mounted) showAppToast(context, e.message, isError: true);
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = context.select<NotificationProvider, int>((p) => p.unreadCount);
    final canMarkAll = unread > 0 && !_markingAll;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikacije'),
        actions: [
          Tooltip(
            message: unread == 0 ? 'Nema nepročitanih notifikacija.' : '',
            child: TextButton(onPressed: canMarkAll ? _markAllRead : null, child: const Text('Označi sve pročitanim')),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: PagedListView<AppNotification>(
        controller: _items,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.gap, AppSpacing.screenInset, 0),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Sve'),
                selected: !_unreadOnly,
                showCheckmark: false,
                labelStyle: TextStyle(color: _unreadOnly ? AppColors.dark : Colors.white),
                onSelected: (_) => _setUnreadOnly(false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(unread > 0 ? 'Nepročitane ($unread)' : 'Nepročitane'),
                selected: _unreadOnly,
                showCheckmark: false,
                labelStyle: TextStyle(color: _unreadOnly ? Colors.white : AppColors.dark),
                onSelected: (_) => _setUnreadOnly(true),
              ),
            ],
          ),
        ),
        itemBuilder: (context, notification, index) {
          final previous = index == 0 ? null : _items.items[index - 1];
          final showHeader = previous == null || _isToday(previous) != _isToday(notification);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showHeader)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: AppSpacing.gap),
                  child: Text(
                    _isToday(notification) ? 'DANAS' : 'RANIJE',
                    style: theme.textTheme.labelMedium?.copyWith(color: AppColors.muted, letterSpacing: 0.8),
                  ),
                ),
              _NotificationCard(notification: notification, onTap: () => _open(notification)),
            ],
          );
        },
        emptyMessage: _unreadOnly ? 'Nemate nepročitanih notifikacija.' : 'Još nemate notifikacija.',
        emptyIcon: Icons.notifications_none,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset, vertical: AppSpacing.gap),
      ),
    );
  }

  static bool _isToday(AppNotification notification) {
    final now = DateTime.now();
    final at = notification.createdAt.toLocal();
    return at.year == now.year && at.month == now.month && at.day == now.day;
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = !notification.isRead;
    return Card(
      color: unread ? AppColors.primarySoft.withValues(alpha: 0.5) : AppColors.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Icon(notification.type.icon, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpacing.gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: unread ? FontWeight.w700 : FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(notification.text, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      formatTimeAgo(notification.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (unread)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 6),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
