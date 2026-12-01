import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/interaction_type.dart';
import 'package:sofra_mobile/models/signalr_event.dart';
import 'package:sofra_mobile/providers/home_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/news_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/promotion_service.dart';
import 'package:sofra_mobile/services/recommendation_service.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSignalRService signalR;
  late RecordingInteractions interactions;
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
    interactions = RecordingInteractions();
    return HomeProvider(
      menu: MenuService(api),
      recommendations: RecommendationService(api),
      interactions: interactions,
      promotions: PromotionService(api),
      news: NewsService(api),
      orders: OrderService(api),
      signalR: signalR,
    );
  }

  Map<String, dynamic> order(int status) =>
      orderSummaryJson(id: 9, number: 'ORD-9', status: status, total: 30.0, itemCount: 3);

  http.Response healthy(http.Request request) => switch (request.url.path) {
    '/api/orders' => jsonResponse(pagedJson([order(1)])),
    '/api/promotions' => jsonResponse(pagedJson([])),
    '/api/menu-categories' => jsonResponse(
      pagedJson([
        {'id': 5, 'name': 'Roštilj', 'description': null, 'imageUrl': null, 'sortOrder': 1, 'isActive': true},
      ]),
    ),
    '/api/recommendations' => jsonResponse(
      pagedJson([
        {'item': menuItemJson(), 'reason': 'Popularno kod gostiju', 'reasonType': 0, 'score': 0.8, 'isColdStart': true},
      ]),
    ),
    '/api/menu-items/popular' => jsonResponse([
      {'item': menuItemJson(id: 2, name: 'Baklava'), 'orders': 4, 'rank': 1},
    ]),
    _ => jsonResponse(pagedJson([])),
  };

  test('loadAll ucitava sve sekcije; preporuke i popularno dolaze sa servera', () async {
    final home = provider(healthy);

    await home.loadAll();

    expect(home.activeOrders.items?.single.number, 'ORD-9');
    expect(home.promotions.items, isEmpty);
    expect(home.recommended.items?.single.item.name, 'Ćevapi u somunu');
    expect(home.recommended.items?.single.reason, 'Popularno kod gostiju');
    expect(home.popular.items?.single.item.name, 'Baklava');
    expect(home.popular.items?.single.rank, 1);
    expect(home.news.items, isEmpty);
    expect(home.categories.items?.single.name, 'Roštilj');

    final recommendationRequest = requests.firstWhere((r) => r.url.path == '/api/recommendations');
    expect(recommendationRequest.url.queryParameters, containsPair('pageSize', '10'));
    final promoRequest = requests.firstWhere((r) => r.url.path == '/api/promotions');
    expect(promoRequest.url.queryParameters, containsPair('isCurrentlyValid', 'true'));
  });

  test('prikaz preporuke se belezi jednom po jelu, a klik svaki put', () async {
    final home = provider(healthy);
    await home.loadRecommended();

    home.recommendationShown(1);
    home.recommendationShown(1);
    home.recommendationClicked(1);

    expect(interactions.calls, [
      (InteractionType.recommendationShown, 1, null),
      (InteractionType.recommendationClicked, 1, null),
    ]);

    await home.loadRecommended();
    home.recommendationShown(1);
    expect(interactions.calls.where((c) => c.$1 == InteractionType.recommendationShown), hasLength(2));
  });

  test('greska jedne sekcije ne ruši ostale', () async {
    final home = provider(
      (request) =>
          request.url.path == '/api/news' ? jsonResponse({'message': 'Greška servera.'}, 500) : healthy(request),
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
