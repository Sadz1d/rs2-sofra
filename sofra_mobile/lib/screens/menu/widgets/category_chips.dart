import 'package:flutter/material.dart';

import '../../../models/menu_category.dart';
import '../../../theme/app_theme.dart';

/// Horizontalni cipovi kategorija ("Sve" + kategorije iz baze). Odabrani cip je taman, kao u mockupu.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    this.showAll = true,
  });

  final List<MenuCategory> categories;
  final int? selectedId;
  final ValueChanged<int?> onSelected;

  /// Cip "Sve" na pocetku liste; pocetni ekran ga nema jer cipovi tamo samo otvaraju meni odabrane kategorije.
  final bool showAll;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
        children: [
          if (showAll) _chip('Sve', selectedId == null, () => onSelected(null)),
          for (final category in categories)
            _chip(category.name, selectedId == category.id, () => onSelected(category.id)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.dark, fontWeight: FontWeight.w500),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
