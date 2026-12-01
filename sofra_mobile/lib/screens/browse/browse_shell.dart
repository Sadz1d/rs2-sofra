import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/menu_filter.dart';
import '../../providers/menu_shortcut.dart';
import '../menu/menu_screen.dart';
import '../news/news_screen.dart';

/// Pregled ponude bez prijave (neregistrovan gost): meni (najpopularnija jela prva), detalji jela s recenzijama i obavijesti
/// restorana. Narucivanje, omiljena i preporuke traze prijavu, pa ih ovdje nema - umjesto njih stoji "Prijavi se".
class BrowseShell extends StatefulWidget {
  const BrowseShell({super.key});

  @override
  State<BrowseShell> createState() => _BrowseShellState();
}

class _BrowseShellState extends State<BrowseShell> {
  final _menuShortcut = MenuShortcut();
  int _tab = 0;

  @override
  void dispose() {
    _menuShortcut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MenuShortcut>.value(
      value: _menuShortcut,
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: _tab,
            children: const [
              MenuScreen(browseOnly: true, initialSort: MenuSort.popularityDesc),
              NewsScreen(browseOnly: true),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.restaurant_menu_outlined),
              selectedIcon: Icon(Icons.restaurant_menu),
              label: 'Meni',
            ),
            NavigationDestination(
              icon: Icon(Icons.campaign_outlined),
              selectedIcon: Icon(Icons.campaign),
              label: 'Obavijesti',
            ),
          ],
        ),
      ),
    );
  }
}
