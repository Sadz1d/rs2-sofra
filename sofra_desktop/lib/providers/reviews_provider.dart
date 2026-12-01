import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/lookup_option.dart';
import '../models/paged_result.dart';
import '../models/review.dart';
import '../services/api_client.dart';

class ReviewsProvider extends ChangeNotifier {
  ReviewsProvider({required this.apiClient});

  final ApiClient apiClient;

  List<LookupOption> menuItems = [];

  Future<void> loadMenuItemOptions() async {
    try {
      final page = await apiClient.getAllPages('/api/menu-items', LookupOption.fromJson, query: {'sortBy': 'name'});
      menuItems = page.items;
      notifyListeners();
    } catch (_) {
      // Tiho - filter po jelu ostaje samo bez opcija ako ucitavanje ne uspije.
    }
  }

  ReviewSummary? summary;
  String? summaryError;

  Future<void> loadSummary() async {
    try {
      summary = ReviewSummary.fromJson(await apiClient.get('/api/reviews/summary') as JsonMap);
      summaryError = null;
    } catch (e) {
      summaryError = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju sažetka recenzija.';
    }
    notifyListeners();
  }

  PagedResult<Review>? page;
  bool listLoading = false;
  String? listError;

  int pageNumber = 1;
  String search = '';
  int? menuItemId;
  int? rating;
  bool? hasReply;

  Future<void> loadList() async {
    listLoading = true;
    listError = null;
    notifyListeners();
    try {
      page = await apiClient.getPaged(
        '/api/reviews',
        Review.fromJson,
        query: {
          'page': pageNumber,
          'pageSize': 10,
          if (search.isNotEmpty) 'search': search,
          if (menuItemId != null) 'menuItemId': menuItemId,
          if (rating != null) 'rating': rating,
          if (hasReply != null) 'hasReply': hasReply,
        },
      );
    } catch (e) {
      listError = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju recenzija.';
    } finally {
      listLoading = false;
      notifyListeners();
    }
  }

  void setPage(int p) {
    pageNumber = p;
    loadList();
  }

  void setFilters({
    String? search,
    int? menuItemId,
    bool clearMenuItem = false,
    int? rating,
    bool clearRating = false,
    bool? hasReply,
    bool clearHasReply = false,
  }) {
    if (search != null) this.search = search;
    if (clearMenuItem) {
      this.menuItemId = null;
    } else if (menuItemId != null) {
      this.menuItemId = menuItemId;
    }
    if (clearRating) {
      this.rating = null;
    } else if (rating != null) {
      this.rating = rating;
    }
    if (clearHasReply) {
      this.hasReply = null;
    } else if (hasReply != null) {
      this.hasReply = hasReply;
    }
    pageNumber = 1;
    loadList();
  }

  Future<void> reply(int id, String text) async {
    await apiClient.put('/api/reviews/$id/reply', body: {'reply': text});
    await loadList();
  }

  Future<void> deleteReview(int id) async {
    await apiClient.delete('/api/reviews/$id');
    await loadList();
  }
}
