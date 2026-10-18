import 'package:flutter/material.dart';

import '../../widgets/state_views.dart';

/// PRIVREMENI ekran na koji vodi zvono: lista notifikacija (oznaci kao procitano, oznaci sve) stize u koraku
/// "Omiljena i notifikacije". Brojac na zvonu je vec ziv.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikacije')),
      body: const EmptyView(message: 'Lista notifikacija stiže u sljedećem koraku.', icon: Icons.notifications_none),
    );
  }
}
