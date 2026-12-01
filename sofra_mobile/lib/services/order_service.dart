import 'dart:typed_data';

import '../models/order_detail.dart';
import '../models/order_history_filter.dart';
import '../models/order_quote.dart';
import '../models/order_request.dart';
import '../models/order_status.dart';
import '../models/order_summary.dart';
import '../models/paged_result.dart';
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

  /// Narudzbe gosta u datim statusima (jedna kartica historije), najnovija prva. Pretraga ide po broju narudzbe,
  /// a raspon datuma po vremenu kreiranja; filtriranje i stranicenje radi server.
  Future<PagedResult<OrderSummary>> history(
    List<OrderStatus> statuses,
    OrderHistoryFilter filter,
    int page,
    int pageSize,
  ) => _api.getPaged(
    '/api/orders',
    OrderSummary.fromJson,
    query: {
      'status': statuses.map((status) => status.value),
      if (filter.search.isNotEmpty) 'search': filter.search,
      'dateFrom': filter.fromUtc?.toIso8601String(),
      'dateTo': filter.toUtc?.toIso8601String(),
      'page': page,
      'pageSize': pageSize,
    },
  );

  /// PDF racun narudzbe, onako kako ga generise server.
  Future<Uint8List> receipt(int id) => _api.getBytes('/api/orders/$id/receipt');

  /// Iznosi koje je izracunao server (osnovica, popust, PDV, ukupno), bez kreiranja narudzbe. Nevazeci promo kod
  /// ili nedostupno jelo stize kao [ApiException] s razlogom.
  Future<OrderQuote> quote(OrderRequest request) async =>
      OrderQuote.fromJson(await _api.post('/api/orders/quote', body: request.toJson()) as JsonMap);

  Future<OrderDetail> create(OrderRequest request) async =>
      OrderDetail.fromJson(await _api.post('/api/orders', body: request.toJson()) as JsonMap);

  Future<OrderDetail> byId(int id) async => OrderDetail.fromJson(await _api.get('/api/orders/$id') as JsonMap);

  /// Prevodi narudzbu u "Otkazana"; server odbija ako to status ili placanje ne dozvoljavaju.
  Future<OrderDetail> cancel(int id) async => OrderDetail.fromJson(
    await _api.post('/api/orders/$id/status', body: {'status': OrderStatus.cancelled.value}) as JsonMap,
  );
}
