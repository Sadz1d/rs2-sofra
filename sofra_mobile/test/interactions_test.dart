import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/interaction_type.dart';
import 'package:sofra_mobile/providers/cart_provider.dart';
import 'package:sofra_mobile/providers/favorites_provider.dart';
import 'package:sofra_mobile/screens/menu/menu_item_detail_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/cart_storage.dart';
import 'package:sofra_mobile/services/favorite_service.dart';
import 'package:sofra_mobile/services/interaction_service.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/recommendation_service.dart';
import 'package:sofra_mobile/services/review_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;

  ApiClient api() => ApiClient(
    tokenStore: newTokenStore(),
    client: MockClient((request) async {
      requests.add(request);
      return handler(request);
    }),
  );

  setUp(() {
    requests = [];
    handler = (_) => http.Response('', 202);
  });

  group('InteractionService', () {
    test('salje samo tip i jelo ili tekst pretrage, bez ikakvih drugih podataka', () async {
      final service = InteractionService(api());

      service.record(InteractionType.view, menuItemId: 7);
      service.record(InteractionType.search, searchTerm: 'cevapi');
      await pumpEventQueue();

      expect(requests.map((r) => (r.method, r.url.path)), everyElement(('POST', '/api/interactions')));
      expect(jsonDecode(requests[0].body), {'type': 0, 'menuItemId': 7});
      expect(jsonDecode(requests[1].body), {'type': 1, 'searchTerm': 'cevapi'});
    });

    test('pad servera ili mreze ne dolazi do pozivaoca - nema izuzetka ni cekanja', () async {
      handler = (_) => jsonResponse({'message': 'Greška servera.'}, 500);
      final service = InteractionService(api());

      expect(() => service.record(InteractionType.favorite, menuItemId: 3), returnsNormally);
      await pumpEventQueue();

      expect(requests, hasLength(1));
    });
  });

  group('ekrani', () {
    late RecordingInteractions interactions;

    setUp(() {
      interactions = RecordingInteractions();
    });

    testWidgets('otvaranje detalja jela belezi pregled tog jela, jednom', (tester) async {
      final client = api();
      final cart = CartProvider(orders: OrderService(client), menu: MenuService(client), storage: CartStorage());
      handler = (request) => switch (request.url.path) {
        '/api/reviews' => jsonResponse(pagedJson([])),
        final path when path.endsWith('/pairs') => jsonResponse([]),
        _ => http.Response('', 202),
      };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CartProvider>.value(value: cart),
            ChangeNotifierProvider(create: (_) => FavoritesProvider(FavoriteService(client), interactions)),
            Provider(create: (_) => ReviewService(client)),
            Provider(create: (_) => RecommendationService(client)),
            Provider<InteractionService>.value(value: interactions),
          ],
          child: MaterialApp(theme: AppTheme.light, home: MenuItemDetailScreen(item: testMenuItem())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));

      expect(interactions.calls, [(InteractionType.view, 1, null)]);
    });
  });

  group('omiljena', () {
    test('dodavanje u omiljena belezi interakciju, uklanjanje i odbijen zahtjev ne', () async {
      final interactions = RecordingInteractions();
      handler = (_) => http.Response('', 204);
      final favorites = FavoritesProvider(FavoriteService(api()), interactions);
      final item = testMenuItem();

      await favorites.toggle(item);
      expect(interactions.calls, [(InteractionType.favorite, item.id, null)]);

      await favorites.toggle(item);
      expect(interactions.calls, hasLength(1), reason: 'uklanjanje iz omiljenih nije signal');

      handler = (_) => jsonResponse({'message': 'Greška.'}, 500);
      await favorites.toggle(item);
      expect(interactions.calls, hasLength(1), reason: 'odbijeno dodavanje se ne belezi');
    });
  });
}
