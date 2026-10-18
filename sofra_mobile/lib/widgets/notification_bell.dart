import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/notification_provider.dart';
import '../theme/app_theme.dart';
import '../utils/routes.dart';

/// Zvono s brojacem neprocitanih (kao u zaglavlju pocetnog ekrana); brojac se uzivo azurira preko SignalR-a.
/// Dodir otvara listu notifikacija.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final unread = context.select<NotificationProvider, int>((p) => p.unreadCount);
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.notifications),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 99 ? '99+' : '$unread'),
            backgroundColor: AppColors.primary,
            child: Icon(
              Icons.notifications_none,
              semanticLabel: unread > 0 ? 'Notifikacije, $unread nepročitanih' : 'Notifikacije',
            ),
          ),
        ),
      ),
    );
  }
}
