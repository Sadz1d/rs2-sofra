import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/signalr_event.dart';
import 'package:sofra_mobile/providers/home_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/news_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/promotion_service.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSignalRService signalR;
  late List<http.Request> requests;

  HomeProvider provider(http.Response Function(http.Request) handler) {
    requests = [];
    final api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        return handler(request);
      }),
    );
    signalR = FakeSignalRService();
    return HomeProvider(
      menu: MenuService(api),
      promotions: PromotionService(api),
      news: NewsService(api),
      orders: OrderService(api),
      signalR: signalR,
    );
  }

  Map<String, dynamic> order(int status) => {
    'id': 9,
    'number': 'ORD-9',
    'status': status,
    'total': 30.0,
    'itemCount': 3,
    'createdAt': '2026-10-18T10:00:00Z',
  };

  http.Response healthy(http.Request request) => switch (request.url.path) {
    '/api/orders' => jsonResponse(pagedJson([order(1)])),
    '/api/promotions' => jsonResponse(pagedJson([])),
    '/api/menu-items' => jsonResponse(pagedJson([menuItemJson()])),
    _ => jsonResponse(pagedJson([])),
  };

  test('loadAll ucitava sve sekcije; preporuke su najbolje ocijenjena dostupna jela', () async {
    final home = provider(healthy);

    await home.loadAll();

    expect(home.activeOrders.items?.single.number, 'ORD-9');
    expect(home.promotions.items, isEmpty);
    expect(home.recommended.items?.single.name, 'Ćevapi u somunu');
    expect(home.news.items, isEmpty);

    final menuRequest = requests.firstWhere((r) => r.url.path == '/api/menu-items');
    expect(menuRequest.url.queryParameters, containsPair('sortBy', 'rating'));
    expect(menuRequest.url.queryParameters, containsPair('sortDesc', 'true'));
    expect(menuRequest.url.queryParameters, containsPair('isAvailable', 'true'));
    final promoRequest = requests.firstWhere((r) => r.url.path == '/api/promotions');
    expect(promoRequest.url.queryParameters, containsPair('isCurrentlyValid', 'true'));
  });

  test('greska jedne sekcije ne ruši ostale', () async {
    final home = provider(
      (request) => request.url.path == '/api/news'
          ? jsonResponse({'message': 'Greška servera.'}, 500)
          : healthy(request),
    );

    await home.loadAll();

    expect(home.news.error, isNotNull);
    expect(home.news.hasData, isFalse);
    expect(home.recommended.items, isNotEmpty);
    expect(home.activeOrders.items, isNotEmpty);
  });

  test('greska pri osvjezavanju ne brise vec prikazane podatke', () async {
    var fail = false;
    final home = provider((request) => fail ? jsonResponse({'message': 'Greška servera.'}, 500) : healthy(request));
    await home.loadRecommended();

    fail = true;
    await home.loadRecommended();

    expect(home.recommended.items, isNotEmpty);
    expect(home.recommended.error, isNotNull);
  });

  test('promjena statusa narudzbe sa huba ponovo ucitava narudzbe, drugi dogadjaji ne', () async {
    final home = provider(healthy);
    await home.loadOrders();
    final before = requests.length;

    signalR.events.add(SignalREvent(hub: 'notifications', method: 'notificationReceived', data: null));
    await Future<void>.delayed(Duration.zero);
    expect(requests.length, before);

    signalR.events.add(SignalREvent(hub: 'orders', method: 'orderStatusChanged', data: null));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(requests.length, before + 1);
    expect(requests.last.url.path, '/api/orders');

    home.dispose();
  });
}
