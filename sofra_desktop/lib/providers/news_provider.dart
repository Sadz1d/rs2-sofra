import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/news_item.dart';
import '../services/api_client.dart';

class NewsProvider extends ChangeNotifier {
  NewsProvider({required this.apiClient});

  final ApiClient apiClient;

  bool loading = false;
  String? error;
  List<NewsItem> items = [];

  Future<void> loadAll() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final page = await apiClient.getPaged('/api/news', NewsItem.fromJson, query: {'pageSize': 100, 'sortBy': 'publishAt', 'sortDesc': true});
      items = page.items;
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju obavijesti.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> createNews({
    required String title,
    required String text,
    required DateTime publishAt,
    DateTime? expiresAt,
    required bool isPublished,
    required bool sendPush,
  }) async {
    final json = await apiClient.post('/api/news', body: {
      'title': title,
      'text': text,
      'publishAt': publishAt.toUtc().toIso8601String(),
      'expiresAt': expiresAt?.toUtc().toIso8601String(),
      'isPublished': isPublished,
      'sendPush': sendPush,
    }) as Map<String, dynamic>;
    await loadAll();
    return json['id'] as int;
  }

  Future<void> updateNews(
    int id, {
    required String title,
    required String text,
    required DateTime publishAt,
    DateTime? expiresAt,
    required bool isPublished,
    required bool sendPush,
  }) async {
    await apiClient.put('/api/news/$id', body: {
      'title': title,
      'text': text,
      'publishAt': publishAt.toUtc().toIso8601String(),
      'expiresAt': expiresAt?.toUtc().toIso8601String(),
      'isPublished': isPublished,
      'sendPush': sendPush,
    });
    await loadAll();
  }

  Future<void> deleteNews(int id) async {
    await apiClient.delete('/api/news/$id');
    await loadAll();
  }

  Future<void> uploadImage(int id, List<int> fileBytes, String filename) async {
    await apiClient.postMultipart('/api/news/$id/image', fileField: 'file', fileBytes: fileBytes, filename: filename);
    await loadAll();
  }
}
