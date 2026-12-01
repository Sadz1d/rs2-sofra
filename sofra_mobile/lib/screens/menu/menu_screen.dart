import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/browse_item_args.dart';
import '../../models/lookup_option.dart';
import '../../models/menu_category.dart';
import '../../models/interaction_type.dart';
import '../../models/menu_filter.dart';
import '../../models/menu_item.dart';
import '../../providers/menu_shortcut.dart';
import '../../services/interaction_service.dart';
import '../../services/menu_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/menu_item_card.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/search_field.dart';
import 'widgets/category_chips.dart';
import 'widgets/menu_filter_dialog.dart';

/// Tab "Meni": jela s beskonacnim skrolom, pretragom, kategorijama (cipovi iz baze), naprednim filterima i
/// sortiranjem. Svaka promjena filtera ponovo ucitava listu od prve stranice.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, this.browseOnly = false, this.initialSort = MenuSort.nameAsc});

  /// Pregled bez prijave: nema korpe, notifikacija, omiljenih ni biljezenja pretrage, a umjesto njih stoji "Prijavi se".
  final bool browseOnly;
  final MenuSort initialSort;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  /// Mora se poklapati sa Validators/RecordInteractionRequestValidator.MinSearchTermLength na serveru.
  static const minRecordedSearchLength = 2;

  late final MenuService _menu = context.read<MenuService>();
  late final PagedListController<MenuItem> _items = PagedListController<MenuItem>(
    fetch: (page, size) => _menu.items(_filter, page, size),
  );

  late MenuFilter _filter = MenuFilter(sort: widget.initialSort);
  List<MenuCategory> _categories = const [];
  List<LookupOption> _allergens = const [];
  List<LookupOption> _dietaryTags = const [];
  bool _catalogLoaded = false;
  String? _catalogError;

  /// Mijenja se kad pocetni ekran postavi pretragu, da polje za pretragu pokaze novi tekst.
  int _searchEpoch = 0;
  late final MenuShortcut _shortcut = context.read<MenuShortcut>();

  @override
  void initState() {
    super.initState();
    _items.refresh();
    _loadCatalog();
    _shortcut.addListener(_applyShortcut);
  }

  @override
  void dispose() {
    _shortcut.removeListener(_applyShortcut);
    _items.dispose();
    super.dispose();
  }

  /// Pretraga ili kategorija s pocetnog ekrana zamjenjuje trenutni filter.
  void _applyShortcut() {
    final filter = _shortcut.takePending();
    if (filter == null) return;
    _searchEpoch++;
    _apply(filter);
    if (filter.search.length >= minRecordedSearchLength) {
      context.read<InteractionService>().record(InteractionType.search, searchTerm: filter.search);
    }
  }

  Future<void> _loadCatalog() async {
    setState(() => _catalogError = null);
    try {
      final results = await Future.wait<Object>([_menu.categories(), _menu.allergens(), _menu.dietaryTags()]);
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<MenuCategory>;
        _allergens = results[1] as List<LookupOption>;
        _dietaryTags = results[2] as List<LookupOption>;
        _catalogLoaded = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _catalogError = e.message);
    }
  }

  /// Zavrsena pretraga (nakon pauze u kucanju) ide u preporuke kao signal; prekratak ili obrisan tekst se ne belezi.
  void _onSearch(String value) {
    _apply(_filter.withSearch(value));
    if (!widget.browseOnly && value.trim().length >= minRecordedSearchLength) {
      context.read<InteractionService>().record(InteractionType.search, searchTerm: value.trim());
    }
  }

  void _apply(MenuFilter filter) {
    setState(() => _filter = filter);
    _items.refresh(clear: true);
  }

  Future<void> _openFilters() async {
    final result = await showMenuFilterDialog(
      context,
      filter: _filter,
      allergens: _allergens,
      dietaryTags: _dietaryTags,
    );
    if (result != null) _apply(result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: AppSpacing.screen,
          child: Row(
            children: [
              Expanded(child: Text('Meni', style: Theme.of(context).textTheme.headlineSmall)),
              if (widget.browseOnly)
                FilledButton(
                  onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                  child: const Text('Prijavi se'),
                )
              else ...[
                const CartButton(),
                const SizedBox(width: 8),
                const NotificationBell(),
              ],
            ],
          ),
        ),
        Expanded(
          child: PagedListView<MenuItem>(
            controller: _items,
            header: _controls(),
            itemBuilder: (context, item, _) => MenuItemCard(
              item: item,
              allowOrdering: !widget.browseOnly,
              onTap: () => Navigator.of(context).pushNamed(
                AppRoutes.menuItem,
                arguments: widget.browseOnly ? BrowseItemArgs(item) : item,
              ),
            ),
            emptyMessage: 'Nijedno jelo ne odgovara odabranim filterima.',
            emptyIcon: Icons.search_off,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
          child: SearchField(
            key: ValueKey(_searchEpoch),
            hint: 'Pretraži jela',
            initialText: _filter.search,
            onChanged: _onSearch,
          ),
        ),
        const SizedBox(height: AppSpacing.gap),
        if (_catalogError != null)
          _CatalogError(message: _catalogError!, onRetry: _loadCatalog)
        else
          CategoryChips(
            categories: _categories,
            selectedId: _filter.categoryId,
            onSelected: (id) => _apply(_filter.withCategory(id)),
          ),
        const SizedBox(height: AppSpacing.gap),
        _FilterRow(
          filter: _filter,
          allergens: _allergens,
          dietaryTags: _dietaryTags,
          onOpen: _catalogLoaded ? _openFilters : null,
          onChanged: _apply,
        ),
        const SizedBox(height: AppSpacing.gap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _ResultCount(controller: _items, categories: _categories, categoryId: _filter.categoryId)),
              const SizedBox(width: AppSpacing.gap),
              SizedBox(
                width: 200,
                child: AppDropdown<MenuSort>(
                  label: 'Sortiraj',
                  dense: true,
                  value: _filter.sort,
                  options: [for (final sort in MenuSort.values) DropdownOption(sort, sort.label)],
                  onChanged: (sort) {
                    if (sort != null) _apply(_filter.withSort(sort));
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.filter,
    required this.allergens,
    required this.dietaryTags,
    required this.onOpen,
    required this.onChanged,
  });

  final MenuFilter filter;
  final List<LookupOption> allergens;
  final List<LookupOption> dietaryTags;

  /// Null dok sifarnici (alergeni, oznake) nisu ucitani - dijalog bez njih ne bi imao sta ponuditi.
  final VoidCallback? onOpen;
  final ValueChanged<MenuFilter> onChanged;

  String _nameOf(List<LookupOption> lookups, int id) => lookups.where((l) => l.id == id).firstOrNull?.name ?? '';

  @override
  Widget build(BuildContext context) {
    final count = filter.activeFilterCount;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
        children: [
          OutlinedButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.tune, size: 18),
            label: Text(count == 0 ? 'Filteri' : 'Filteri ($count)'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: const StadiumBorder(),
            ),
          ),
          if (filter.onlyAvailable) _chip('Samo dostupna', () => onChanged(filter.withoutAvailability())),
          if (filter.minPrice != null)
            _chip('Od ${formatMoney(filter.minPrice!)}', () => onChanged(filter.withoutMinPrice())),
          if (filter.maxPrice != null)
            _chip('Do ${formatMoney(filter.maxPrice!)}', () => onChanged(filter.withoutMaxPrice())),
          if (filter.allergenId != null)
            _chip('Bez: ${_nameOf(allergens, filter.allergenId!)}', () => onChanged(filter.withoutAllergen())),
          if (filter.dietaryTagId != null)
            _chip(_nameOf(dietaryTags, filter.dietaryTagId!), () => onChanged(filter.withoutDietaryTag())),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onRemove) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InputChip(
        label: Text(label),
        onDeleted: onRemove,
        deleteButtonTooltipMessage: 'Ukloni filter',
        backgroundColor: AppColors.primary,
        labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        deleteIconColor: Colors.white,
        side: BorderSide.none,
      ),
    );
  }
}

class _ResultCount extends StatelessWidget {
  const _ResultCount({required this.controller, required this.categories, required this.categoryId});

  final PagedListController<MenuItem> controller;
  final List<MenuCategory> categories;
  final int? categoryId;

  @override
  Widget build(BuildContext context) {
    final category = categories.where((c) => c.id == categoryId).firstOrNull;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.loading && controller.items.isEmpty) return const SizedBox.shrink();
        final count = controller.totalCount;
        final label = '$count ${pluralize(count, one: 'jelo', few: 'jela', many: 'jela')}';
        return Text(
          category == null ? label : '$label · ${category.name}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.danger)),
          ),
          TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
        ],
      ),
    );
  }
}
