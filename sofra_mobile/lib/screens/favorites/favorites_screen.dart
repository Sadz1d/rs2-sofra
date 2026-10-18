import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../services/favorite_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/paged_list_controller.dart';
import '../../utils/routes.dart';
import '../../widgets/menu_item_card.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/search_field.dart';

/// Omiljena jela prijavljenog gosta: lista s beskonacnim skrolom i pretragom. Jelo ciji se red srca isprazni
/// ostaje na listi dok se ekran ne otvori ponovo, pa se uklanjanje moze odmah ponistiti.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoriteService _service = context.read<FavoriteService>();
  late final PagedListController<MenuItem> _items = PagedListController<MenuItem>(
    fetch: (page, size) => _service.list(page, size, search: _search),
  )..refresh();

  String _search = '';

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    setState(() => _search = value.trim());
    _items.refresh(clear: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Omiljena jela'),
        actions: [
          ListenableBuilder(
            listenable: _items,
            builder: (context, _) => _items.totalCount == 0 || _items.error != null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.screenInset),
                    child: Center(
                      child: Text(
                        '${_items.totalCount} ${pluralize(_items.totalCount, one: 'jelo', few: 'jela', many: 'jela')}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                      ),
                    ),
                  ),
          ),
        ],
      ),
      body: PagedListView<MenuItem>(
        controller: _items,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenInset,
            AppSpacing.gap,
            AppSpacing.screenInset,
            AppSpacing.gap,
          ),
          child: SearchField(hint: 'Pretraži omiljena jela', onChanged: _onSearch),
        ),
        itemBuilder: (context, item, _) => MenuItemCard(
          item: item,
          onTap: () => Navigator.of(context).pushNamed(AppRoutes.menuItem, arguments: item),
        ),
        emptyMessage: _search.isEmpty
            ? 'Još nemate omiljenih jela. Dodirnite srce na jelu u meniju da ga sačuvate ovdje.'
            : 'Nijedno omiljeno jelo ne odgovara pretrazi.',
        emptyIcon: _search.isEmpty ? Icons.favorite_border : Icons.search_off,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
      ),
    );
  }
}
