import 'package:flutter/material.dart';

/// Jedini dijalog u aplikaciji: naslov i "X" za zatvaranje gore desno su ugradjeni, pa ih nijedan dijalog
/// ne moze propustiti. Zatvaranje vraca null (isto kao odustajanje/klik van dijaloga).
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions,
    this.icon,
    this.scrollable = false,
  });

  final String title;
  final Widget content;
  final List<Widget>? actions;
  final Widget? icon;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: scrollable,
      icon: icon,
      titlePadding: EdgeInsets.fromLTRB(24, icon == null ? 16 : 8, 12, 0),
      title: Row(
        children: [
          Expanded(child: Text(title)),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Zatvori',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: content,
      actions: actions,
    );
  }
}
