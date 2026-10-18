import '../models/news_item.dart';
import 'api_client.dart';

class NewsService {
  NewsService(this._api);

  final ApiClient _api;

  /// Najnovije aktuelne obavijesti. Gostu server vraca samo objavljene, neistekle i one ciji je termin objave
  /// stigao, najnovije prvo.
  Future<List<NewsItem>> latest({int count = 5}) async =>
      (await _api.getPaged('/api/news', NewsItem.fromJson, query: {'pageSize': count})).items;
}
