import '../models/menu_item.dart';
import '../models/paged_result.dart';
import 'api_client.dart';

/// Omiljena jela prijavljenog gosta. Server uvijek koristi korisnika iz tokena; dodavanje i uklanjanje su
/// idempotentni, pa ponovljen zahtjev nije greska.
class FavoriteService {
  FavoriteService(this._api);

  final ApiClient _api;

  Future<PagedResult<MenuItem>> list(int page, int pageSize, {String? search}) => _api.getPaged(
    '/api/favorites',
    MenuItem.fromJson,
    query: {'page': page, 'pageSize': pageSize, if (search != null && search.isNotEmpty) 'search': search},
  );

  Future<void> add(int menuItemId) => _api.post('/api/favorites/$menuItemId');

  Future<void> remove(int menuItemId) => _api.delete('/api/favorites/$menuItemId');
}
