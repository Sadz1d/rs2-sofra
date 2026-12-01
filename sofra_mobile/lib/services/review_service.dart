import '../models/paged_result.dart';
import '../models/review.dart';
import 'api_client.dart';

class ReviewService {
  ReviewService(this._api);

  /// Najvise sto API vraca u jednoj stranici; narudzba ima manje stavki od toga.
  static const _orderPageSize = 100;

  final ApiClient _api;

  /// Recenzije jednog jela, najnovije prvo (server ih tako sortira po defaultu).
  Future<PagedResult<Review>> forMenuItem(int menuItemId, int page, int pageSize) => _api.getPaged(
    '/api/reviews',
    Review.fromJson,
    query: {'menuItemId': menuItemId, 'page': page, 'pageSize': pageSize},
  );

  /// Sve recenzije date uz jednu narudzbu - iz toga se vidi koja su jela iz nje vec ocijenjena.
  Future<List<Review>> forOrder(int orderId) async {
    final page = await _api.getPaged(
      '/api/reviews',
      Review.fromJson,
      query: {'orderId': orderId, 'pageSize': _orderPageSize},
    );
    return page.items;
  }

  /// Ocjena (1-5) jela iz zavrsene narudzbe. Server dozvoljava jednu ocjenu po jelu po narudzbi.
  Future<Review> create({required int orderId, required int menuItemId, required int rating, String? comment}) async =>
      Review.fromJson(
        await _api.post(
              '/api/reviews',
              body: {
                'orderId': orderId,
                'menuItemId': menuItemId,
                'rating': rating,
                if (comment != null && comment.isNotEmpty) 'comment': comment,
              },
            )
            as JsonMap,
      );
}
