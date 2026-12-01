import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/menu_shortcut.dart';
import '../../utils/routes.dart';
import '../home/home_screen.dart';
import '../menu/menu_screen.dart';
import '../orders/order_history_screen.dart';
import '../profile/profile_screen.dart';
import '../reservations/my_reservations_screen.dart';

/// Glavni ekran prijavljenog gosta: donja navigacija (pocetna, meni, rezervacije, narudzbe, profil). Tabovi
/// ostaju ziv u [IndexedStack]-u, pa se pri prebacivanju ne gubi skrol ni stanje ekrana.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = MainTab.home});

  final MainTab initialTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late MainTab _current = widget.initialTab;
  final _menuShortcut = MenuShortcut();

  @override
  void initState() {
    super.initState();
    _menuShortcut.addListener(_showMenuTab);
  }

  @override
  void dispose() {
    _menuShortcut.dispose();
    super.dispose();
  }

  void _showMenuTab() => setState(() => _current = MainTab.menu);

  Widget _screenFor(MainTab tab) => switch (tab) {
    MainTab.home => const HomeScreen(),
    MainTab.menu => const MenuScreen(),
    MainTab.reservations => const MyReservationsScreen(),
    MainTab.orders => const OrderHistoryScreen(),
    MainTab.profile => const ProfileScreen(),
  };

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MenuShortcut>.value(
      value: _menuShortcut,
      child: _scaffold(),
    );
  }

  Widget _scaffold() {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _current.index, children: [for (final tab in MainTab.values) _screenFor(tab)]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _current.index,
        onDestinationSelected: (index) => setState(() => _current = MainTab.values[index]),
        destinations: [
          for (final tab in MainTab.values)
            NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: tab.label),
        ],
      ),
    );
  }
}
