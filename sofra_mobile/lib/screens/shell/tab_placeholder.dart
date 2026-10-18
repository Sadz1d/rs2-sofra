import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/state_views.dart';

/// Privremeni sadrzaj taba ciji ekran jos nije napravljen (Faza 4, sljedeci koraci). Zamjenjuje se pravim ekranom
/// u [MainShell]; zaglavlje sa zvonom je vec zajednicko.
class TabPlaceholder extends StatelessWidget {
  const TabPlaceholder({super.key, required this.tab});

  final MainTab tab;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: AppSpacing.screen,
          child: Row(
            children: [
              Expanded(child: Text(tab.label, style: Theme.of(context).textTheme.headlineSmall)),
              const NotificationBell(),
            ],
          ),
        ),
        Expanded(
          child: EmptyView(message: 'Ekran „${tab.label}“ stiže u sljedećem koraku.', icon: tab.icon),
        ),
      ],
    );
  }
}
