import '../models/lookup_option.dart';
import '../models/menu_category.dart';
import '../models/menu_filter.dart';
import '../models/menu_item.dart';
import '../models/paged_result.dart';
import 'api_client.dart';

/// Meni i njegovi sifarnici (kategorije, alergeni, prehrambene oznake) - sve dolazi iz baze.
class MenuService {
  MenuService(this._api);

  /// Najvise sto API vraca u jednoj stranici; sifarnici su kratki, pa staju u jednu.
  static const _lookupPageSize = 100;

  final ApiClient _api;

  Future<PagedResult<MenuItem>> items(MenuFilter filter, int page, int pageSize) => _api.getPaged(
    '/api/menu-items',
    MenuItem.fromJson,
    query: {...filter.toQuery(), 'page': page, 'pageSize': pageSize},
  );

  Future<MenuItem> item(int id) async => MenuItem.fromJson(await _api.get('/api/menu-items/$id') as JsonMap);

  /// Najbolje ocijenjena dostupna jela - privremena zamjena za personalizovane preporuke (Faza 5).
  Future<List<MenuItem>> topRated({int count = 10}) async {
    final page = await items(const MenuFilter(onlyAvailable: true, sort: MenuSort.ratingDesc), 1, count);
    return page.items;
  }

  Future<List<MenuCategory>> categories() async {
    final page = await _api.getPaged(
      '/api/menu-categories',
      MenuCategory.fromJson,
      query: {'isActive': true, 'pageSize': _lookupPageSize},
    );
    return page.items..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  Future<List<LookupOption>> allergens() => _lookups('/api/allergens');

  Future<List<LookupOption>> dietaryTags() => _lookups('/api/dietary-tags');

  Future<List<LookupOption>> _lookups(String path) async =>
      (await _api.getPaged(path, LookupOption.fromJson, query: {'pageSize': _lookupPageSize})).items;
}
