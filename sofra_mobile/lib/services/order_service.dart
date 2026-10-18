import '../models/order_summary.dart';
import 'api_client.dart';

class OrderService {
  OrderService(this._api);

  /// Narudzbe u toku su uvijek medju najnovijima; lista ima samo filter po jednom statusu, pa se uzima prva
  /// stranica najnovijih i iz nje biraju one koje nisu zavrsene ni otkazane.
  static const _recentCount = 10;

  final ApiClient _api;

  /// Narudzbe prijavljenog gosta koje su jos u toku, najnovija prva. Server vraca gostu iskljucivo njegove narudzbe.
  Future<List<OrderSummary>> inProgress() async {
    final page = await _api.getPaged('/api/orders', OrderSummary.fromJson, query: {'pageSize': _recentCount});
    return page.items.where((order) => order.status.isInProgress).toList();
  }
}
