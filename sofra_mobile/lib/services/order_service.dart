import '../models/order_status.dart';
import '../models/order_summary.dart';
import 'api_client.dart';

class OrderService {
  OrderService(this._api);

  /// Gost rijetko ima vise narudzbi u toku istovremeno; jedna stranica ih sve pokriva.
  static const _inProgressPageSize = 20;

  final ApiClient _api;

  /// Narudzbe prijavljenog gosta koje su jos u toku, najnovija prva. Server filtrira po statusima i vraca gostu
  /// iskljucivo njegove narudzbe.
  Future<List<OrderSummary>> inProgress() async {
    final page = await _api.getPaged(
      '/api/orders',
      OrderSummary.fromJson,
      query: {'status': OrderStatus.inProgress.map((status) => status.value), 'pageSize': _inProgressPageSize},
    );
    return page.items;
  }
}
