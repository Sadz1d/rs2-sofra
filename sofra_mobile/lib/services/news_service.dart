import '../models/news_item.dart';
import '../models/paged_result.dart';
import 'api_client.dart';

class NewsService {
  NewsService(this._api);

  final ApiClient _api;

  /// Aktuelne obavijesti restorana, najnovije prve; opciona pretraga po naslovu i tekstu. Server gostu vraca samo
  /// objavljene, neistekle i one ciji je termin objave stigao.
  Future<PagedResult<NewsItem>> list(int page, int pageSize, {String? search}) => _api.getPaged(
    '/api/news',
    NewsItem.fromJson,
    query: {if (search != null && search.isNotEmpty) 'search': search, 'page': page, 'pageSize': pageSize},
  );

  Future<NewsItem> byId(int id) async => NewsItem.fromJson(await _api.get('/api/news/$id') as JsonMap);

  /// Najnovije aktuelne obavijesti. Gostu server vraca samo objavljene, neistekle i one ciji je termin objave
  /// stigao, najnovije prvo.
  Future<List<NewsItem>> latest({int count = 5}) async =>
      (await _api.getPaged('/api/news', NewsItem.fromJson, query: {'pageSize': count})).items;
}
