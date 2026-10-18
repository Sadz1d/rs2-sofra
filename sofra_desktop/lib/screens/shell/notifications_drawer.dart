import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/notification_item.dart';
import '../../providers/notification_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_view.dart';

/// Panel notifikacija koji se otvara iz zvona u topbaru. Brojac i lista se osvjezavaju uzivo
/// (SignalR push -> NotificationProvider), nikad rucnim refresh-om.
class NotificationsDrawer extends StatefulWidget {
  const NotificationsDrawer({super.key});

  @override
  State<NotificationsDrawer> createState() => _NotificationsDrawerState();
}

class _NotificationsDrawerState extends State<NotificationsDrawer> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<NotificationProvider>().loadPage(1));
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) showAppToast(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final theme = Theme.of(context);

    return Drawer(
      width: 440,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text('Notifikacije', style: theme.textTheme.titleLarge)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Zatvori',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: const Text('Samo nepročitane'),
                    selected: provider.unreadOnly,
                    onSelected: (value) => _run(() => provider.setUnreadOnly(value)),
                  ),
                  Tooltip(
                    message: provider.unreadCount == 0 ? 'Nema nepročitanih notifikacija.' : '',
                    child: TextButton.icon(
                      icon: const Icon(Icons.done_all, size: 18),
                      label: const Text('Označi sve kao pročitano'),
                      onPressed: provider.unreadCount == 0 ? null : () => _run(provider.markAllRead),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(child: _buildList(provider)),
            const Divider(height: 1),
            _PagerFooter(provider: provider),
          ],
        ),
      ),
    );
  }

  Widget _buildList(NotificationProvider provider) {
    if (provider.loading && provider.items.isEmpty) {
      return const LoadingView(message: 'Učitavanje notifikacija...');
    }
    if (provider.error != null) {
      return ErrorView(message: provider.error!, onRetry: provider.loadPage);
    }
    if (provider.items.isEmpty) {
      return EmptyView(
        message: provider.unreadOnly ? 'Nema nepročitanih notifikacija.' : 'Još nema notifikacija.',
        icon: Icons.notifications_none_outlined,
      );
    }
    return ListView.separated(
      itemCount: provider.items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) => _NotificationRow(
        item: provider.items[index],
        onMarkRead: () => _run(() => provider.markRead(provider.items[index])),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onMarkRead});

  final NotificationItem item;
  final VoidCallback onMarkRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: item.isRead ? null : AppColors.primary.withValues(alpha: 0.06),
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(item.type.icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(item.text, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(formatDateTime(item.createdAt), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (!item.isRead)
            Tooltip(
              message: 'Označi kao pročitano',
              child: IconButton(icon: const Icon(Icons.check_circle_outline, size: 20), onPressed: onMarkRead),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _PagerFooter extends StatelessWidget {
  const _PagerFooter({required this.provider});

  final NotificationProvider provider;

  @override
  Widget build(BuildContext context) {
    final totalPages = provider.totalPages == 0 ? 1 : provider.totalPages;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Ukupno: ${provider.totalCount}', style: Theme.of(context).textTheme.bodySmall),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Prethodna stranica',
                onPressed: provider.page > 1 ? () => provider.loadPage(provider.page - 1) : null,
              ),
              Text('Stranica ${provider.page} / $totalPages'),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Sljedeća stranica',
                onPressed: provider.page < totalPages ? () => provider.loadPage(provider.page + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
