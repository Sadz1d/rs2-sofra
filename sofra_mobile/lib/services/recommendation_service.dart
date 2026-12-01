import '../models/recommendation.dart';
import 'api_client.dart';

/// Personalizovane preporuke, jela koja se cesto narucuju zajedno i najnarucivanija jela ove sedmice.
class RecommendationService {
  RecommendationService(this._api);

  final ApiClient _api;

  Future<List<Recommendation>> forYou({int count = 10}) async => (await _api.getPaged(
    '/api/recommendations',
    Recommendation.fromJson,
    query: {'page': 1, 'pageSize': count},
  )).items;

  Future<List<PopularItem>> popularThisWeek({int count = 5}) async =>
      _list(await _api.get('/api/menu-items/popular', query: {'count': count}), PopularItem.fromJson);

  Future<List<PairedItem>> pairs(int menuItemId) async =>
      _list(await _api.get('/api/menu-items/$menuItemId/pairs'), PairedItem.fromJson);

  List<T> _list<T>(dynamic json, T Function(JsonMap) fromJson) =>
      (json as List<dynamic>).map((e) => fromJson(e as JsonMap)).toList();
}
