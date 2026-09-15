import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/lookup_option.dart';
import '../../models/menu_item.dart';
import '../../models/serving_period.dart';
import '../../providers/menu_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/image_url.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/paginated_table.dart';
import 'widgets/menu_item_form_dialog.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _searchController = TextEditingController();
  final _minPriceController = TextEditingController();
  final _maxPriceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MenuProvider>().loadLookups();
      context.read<MenuProvider>().loadList();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  void _applyPriceRange(MenuProvider menu) {
    menu.setFilters(
      minPrice: double.tryParse(_minPriceController.text.replaceAll(',', '.')),
      maxPrice: double.tryParse(_maxPriceController.text.replaceAll(',', '.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final menu = context.watch<MenuProvider>();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilterBar(
            searchHint: 'Pretraži jela...',
            searchController: _searchController,
            onSearchChanged: (value) => menu.setFilters(search: value),
            extraFilters: [
              _CategoryDropdown(value: menu.categoryId, categories: menu.categories),
              _AvailabilityDropdown(value: menu.isAvailable),
              _ServingPeriodDropdown(value: menu.servingPeriod),
              _AllergenDropdown(value: menu.allergenId, allergens: menu.allergens),
              _DietaryTagDropdown(value: menu.dietaryTagId, tags: menu.dietaryTags),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _minPriceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cijena od', isDense: true),
                  onSubmitted: (_) => _applyPriceRange(menu),
                ),
              ),
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _maxPriceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cijena do', isDense: true),
                  onSubmitted: (_) => _applyPriceRange(menu),
                ),
              ),
            ],
            trailing: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Novo jelo'),
              onPressed: () => showDialog<void>(context: context, builder: (_) => const MenuItemFormDialog()),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _Table(menu: menu)),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.menu});

  final MenuProvider menu;

  @override
  Widget build(BuildContext context) {
    if (menu.listError != null) {
      return ErrorView(message: menu.listError!, onRetry: () => menu.loadList());
    }

    final page = menu.page;
    if (page == null || (menu.listLoading && page.items.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }

    if (page.items.isEmpty) {
      return const EmptyView(message: 'Nema jela za odabrane filtere.', icon: Icons.restaurant_menu_outlined);
    }

    return PaginatedTable<MenuItem>(
      isLoading: menu.listLoading,
      columns: const [
        PaginatedTableColumn(label: 'Jelo'),
        PaginatedTableColumn(label: 'Kategorija'),
        PaginatedTableColumn(label: 'Cijena', numeric: true),
        PaginatedTableColumn(label: 'Periodi'),
        PaginatedTableColumn(label: 'Dostupno'),
        PaginatedTableColumn(label: 'Akcije'),
      ],
      items: page.items,
      page: page.page,
      pageSize: page.pageSize,
      totalCount: page.totalCount,
      onPageChanged: (p) => menu.setPage(p),
      rowBuilder: (item) => [
        DataCell(_ItemCell(item: item)),
        DataCell(Text(item.menuCategoryName)),
        DataCell(Text(formatMoney(item.price))),
        DataCell(Text(item.servingPeriods.label)),
        DataCell(_AvailabilityPill(isAvailable: item.isAvailable)),
        DataCell(Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () => showDialog<void>(context: context, builder: (_) => MenuItemFormDialog(existing: item)),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
              onPressed: () => _delete(context, item),
            ),
          ],
        )),
      ],
    );
  }

  Future<void> _delete(BuildContext context, MenuItem item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje jela',
      message: 'Obrisati jelo "${item.name}"? Jelo se uklanja iz ponude, ali ostaje vezano za postojeće narudžbe i recenzije.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final menuProvider = context.read<MenuProvider>();
    await menuProvider.deleteItem(item.id);
  }
}

class _ItemCell extends StatelessWidget {
  const _ItemCell({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(item.imageUrl);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 40,
            height: 40,
            child: resolvedUrl != null
                ? CachedNetworkImage(imageUrl: resolvedUrl, fit: BoxFit.cover)
                : Container(color: const Color(0xFFF0EBE3), child: const Icon(Icons.restaurant, size: 18, color: Colors.black26)),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(item.name, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({required this.isAvailable});

  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    final color = isAvailable ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(isAvailable ? 'Dostupno' : 'Nedostupno', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({required this.value, required this.categories});

  final int? value;
  final List<LookupOption> categories;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isDense: true,
        decoration: const InputDecoration(labelText: 'Kategorija'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Sve')),
          for (final category in categories) DropdownMenuItem(value: category.id, child: Text(category.name)),
        ],
        onChanged: (selected) => context.read<MenuProvider>().setFilters(categoryId: selected, clearCategory: selected == null),
      ),
    );
  }
}

class _AvailabilityDropdown extends StatelessWidget {
  const _AvailabilityDropdown({required this.value});

  final bool? value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: DropdownButtonFormField<bool?>(
        initialValue: value,
        isDense: true,
        decoration: const InputDecoration(labelText: 'Dostupnost'),
        items: const [
          DropdownMenuItem(value: null, child: Text('Sve')),
          DropdownMenuItem(value: true, child: Text('Dostupno')),
          DropdownMenuItem(value: false, child: Text('Nedostupno')),
        ],
        onChanged: (selected) => context.read<MenuProvider>().setFilters(isAvailable: selected, clearAvailable: selected == null),
      ),
    );
  }
}

class _ServingPeriodDropdown extends StatelessWidget {
  const _ServingPeriodDropdown({required this.value});

  final ServingPeriod? value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: DropdownButtonFormField<ServingPeriod?>(
        initialValue: value,
        isDense: true,
        decoration: const InputDecoration(labelText: 'Period'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Svi')),
          for (final period in ServingPeriod.values) DropdownMenuItem(value: period, child: Text(period.label)),
        ],
        onChanged: (selected) =>
            context.read<MenuProvider>().setFilters(servingPeriod: selected, clearServingPeriod: selected == null),
      ),
    );
  }
}

class _AllergenDropdown extends StatelessWidget {
  const _AllergenDropdown({required this.value, required this.allergens});

  final int? value;
  final List<LookupOption> allergens;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isDense: true,
        decoration: const InputDecoration(labelText: 'Bez alergena'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Svi')),
          for (final allergen in allergens) DropdownMenuItem(value: allergen.id, child: Text(allergen.name)),
        ],
        onChanged: (selected) => context.read<MenuProvider>().setFilters(allergenId: selected, clearAllergen: selected == null),
      ),
    );
  }
}

class _DietaryTagDropdown extends StatelessWidget {
  const _DietaryTagDropdown({required this.value, required this.tags});

  final int? value;
  final List<LookupOption> tags;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isDense: true,
        decoration: const InputDecoration(labelText: 'Oznaka'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Sve')),
          for (final tag in tags) DropdownMenuItem(value: tag.id, child: Text(tag.name)),
        ],
        onChanged: (selected) => context.read<MenuProvider>().setFilters(dietaryTagId: selected, clearDietaryTag: selected == null),
      ),
    );
  }
}
