import 'package:flutter/material.dart';

/// Bijeli bocni panel sa lijevom ivicom (detalji i forme uz listu). Ima vlastiti [Material]
/// jer ListTile/Checkbox/Switch ne smiju crtati na obojenom DecoratedBox-u - inace se gube
/// njihova pozadina i efekat dodira (Flutter to prijavljuje kao assertion).
class SidePanel extends StatelessWidget {
  const SidePanel({super.key, required this.child, this.width = 380});

  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.white,
        child: DecoratedBox(
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0x1A000000)))),
          child: child,
        ),
      ),
    );
  }
}
