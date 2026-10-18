import '../models/paged_result.dart';
import '../models/review.dart';
import 'api_client.dart';

class ReviewService {
  ReviewService(this._api);

  final ApiClient _api;

  /// Recenzije jednog jela, najnovije prvo (server ih tako sortira po defaultu).
  Future<PagedResult<Review>> forMenuItem(int menuItemId, int page, int pageSize) => _api.getPaged(
    '/api/reviews',
    Review.fromJson,
    query: {'menuItemId': menuItemId, 'page': page, 'pageSize': pageSize},
  );
}
