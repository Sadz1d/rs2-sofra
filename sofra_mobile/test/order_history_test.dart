import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/models/order_detail.dart';
import 'package:sofra_mobile/models/order_history_filter.dart';
import 'package:sofra_mobile/models/order_status.dart';
import 'package:sofra_mobile/providers/cart_provider.dart';
import 'package:sofra_mobile/providers/order_detail_provider.dart';
import 'package:sofra_mobile/screens/orders/order_detail_screen.dart';
import 'package:sofra_mobile/screens/orders/order_review_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/cart_storage.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/review_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/utils/formatting.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;

  ApiClient api() => ApiClient(
    tokenStore: newTokenStore(),
    client: MockClient((request) async {
      requests.add(request);
      final handler = routes['${request.method} ${request.url.path}'];
      return handler != null ? handler(request) : jsonResponse({'message': 'Nepoznata ruta.'}, 404);
    }),
  );

  Map<String, dynamic> reviewJson({int id = 1, int menuItemId = 1, int rating = 4, String? comment}) => {
    'id': id,
    'orderId': 42,
    'menuItemId': menuItemId,
    'userName': 'Amina Hodžić',
    'rating': rating,
    'comment': comment,
    'reply': null,
    'repliedAt': null,
    'createdAt': '2026-10-18T12:00:00Z',
  };

  setUp(() {
    requests = [];
    routes = {};
    SharedPreferences.setMockInitialValues({});
  });

  group('historija', () {
    test('upit nosi statuse, pretragu i raspon datuma kao UTC, a dani su ukljuceni u cijelosti', () async {
      routes['GET /api/orders'] = (_) => jsonResponse(pagedJson([]));
      final filter = const OrderHistoryFilter().withSearch('0042').withDetails(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 18),
      );

      await OrderService(api()).history([OrderStatus.completed, OrderStatus.cancelled], filter, 2, 20);

      final query = requests.single.url.queryParametersAll;
      expect(query['status'], ['5', '6']);
      expect(query['search'], ['0042']);
      expect(query['page'], ['2']);
      expect(DateTime.parse(query['dateFrom']!.single), DateTime(2026, 10, 1).toUtc());
      expect(
        DateTime.parse(query['dateTo']!.single),
        DateTime(2026, 10, 19).subtract(const Duration(milliseconds: 1)).toUtc(),
        reason: 'zadnji dan raspona vrijedi do kraja dana',
      );
    });

    test('bez filtera upit ne nosi pretragu ni datume', () async {
      routes['GET /api/orders'] = (_) => jsonResponse(pagedJson([]));

      await OrderService(api()).history(OrderStatus.inProgress, const OrderHistoryFilter(), 1, 20);

      final query = requests.single.url.queryParameters;
      expect(query.keys, unorderedEquals(['status', 'page', 'pageSize']));
    });

    test('racun se cita kao sirovi PDF (nije JSON), a greska servera stize kao ApiException', () async {
      final pdf = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0xFF, 0xFE]);
      routes['GET /api/orders/42/receipt'] = (_) =>
          http.Response.bytes(pdf, 200, headers: const {'content-type': 'application/pdf'});
      routes['GET /api/orders/43/receipt'] = (_) => jsonResponse({'message': 'Račun nije dostupan.'}, 404);

      expect(await OrderService(api()).receipt(42), pdf);
      await expectLater(
        OrderService(api()).receipt(43),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Račun nije dostupan.')),
      );
    });

    test('formatiranje: danas, jucer i puni datum; proteklo vrijeme', () {
      final now = DateTime(2026, 10, 18, 15, 0);
      expect(formatDayAndTime(DateTime(2026, 10, 18, 12, 4), now: now), 'Danas, 12:04');
      expect(formatDayAndTime(DateTime(2026, 10, 17, 19, 20), now: now), 'Jučer, 19:20');
      expect(formatDayAndTime(DateTime(2026, 8, 30, 19, 20), now: now), '30.08.2026. 19:20');

      expect(formatTimeAgo(DateTime(2026, 10, 18, 14, 59, 40), now: now), 'upravo sada');
      expect(formatTimeAgo(DateTime(2026, 10, 18, 14, 55), now: now), 'prije 5 min');
      expect(formatTimeAgo(DateTime(2026, 10, 18, 12, 0), now: now), 'prije 3 h');
      expect(formatTimeAgo(DateTime(2026, 10, 17, 10, 14), now: now), 'jučer, 10:14');
      expect(formatTimeAgo(DateTime(2026, 10, 15, 18, 40), now: now), '15.10. 18:40');
    });
  });

  group('ponovi narudzbu', () {
    CartProvider cart() => CartProvider(orders: OrderService(api()), menu: MenuService(api()), storage: CartStorage());

    List<OrderLine> lines(List<(int, String, int)> entries) => [
      for (final (id, name, quantity) in entries)
        OrderLine(menuItemId: id, name: name, quantity: quantity, unitPrice: 10, lineTotal: 10.0 * quantity, note: null),
    ];

    setUp(() {
      routes['POST /api/orders/quote'] = (_) => jsonResponse(quoteJson());
    });

    test('puni korpu aktuelnim jelima, a nedostupna i obrisana preskace i vraca njihove nazive', () async {
      routes['GET /api/menu-items/1'] = (_) => jsonResponse(menuItemJson());
      routes['GET /api/menu-items/2'] = (_) => jsonResponse(menuItemJson(id: 2, name: 'Tufahija', isAvailable: false));
      routes['GET /api/menu-items/3'] = (_) => jsonResponse({'message': 'Jelo ne postoji.'}, 404);
      final provider = cart();
      await provider.bindUser(7);

      final result = await provider.addFromOrder(lines([(1, 'Ćevapi u somunu', 2), (2, 'Tufahija', 1), (3, 'Pita', 1)]));

      expect(result.added, 1);
      expect(result.skipped, ['Tufahija', 'Pita']);
      expect(provider.lines.single.quantity, 2);
      expect(provider.lines.single.unitPrice, 12.0, reason: 'cijena je aktuelna iz menija');
    });

    test('kad nista nije dostupno korpa ostaje prazna', () async {
      routes['GET /api/menu-items/2'] = (_) => jsonResponse(menuItemJson(id: 2, isAvailable: false));
      final provider = cart();
      await provider.bindUser(7);

      final result = await provider.addFromOrder(lines([(2, 'Tufahija', 1)]));

      expect(result.added, 0);
      expect(provider.isEmpty, isTrue);
    });

    test('greska servera prekida ponavljanje i ne mijenja korpu', () async {
      routes['GET /api/menu-items/1'] = (_) => jsonResponse({'message': 'Greška.'}, 500);
      final provider = cart();
      await provider.bindUser(7);

      await expectLater(provider.addFromOrder(lines([(1, 'Ćevapi u somunu', 1)])), throwsA(isA<ApiException>()));
      expect(provider.isEmpty, isTrue);
    });
  });

  group('OrderDetailProvider', () {
    Future<OrderDetailProvider> load({int status = 5, List<Map<String, dynamic>> reviews = const []}) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: status));
      routes['GET /api/reviews'] = (_) => jsonResponse(pagedJson(reviews));
      final provider = OrderDetailProvider(orderId: 42, orders: OrderService(api()), reviews: ReviewService(api()));
      await provider.load();
      return provider;
    }

    test('zavrsena narudzba s neocijenjenim jelom moze se ocijeniti; upit trazi recenzije te narudzbe', () async {
      final provider = await load();

      expect(provider.reviewBlocker, isNull);
      expect(provider.unratedCount, 1);
      expect(requests.firstWhere((r) => r.url.path == '/api/reviews').url.queryParameters['orderId'], '42');
    });

    test('ocjenjivanje je blokirano uz razlog za otkazanu narudzbu i kad je sve ocijenjeno', () async {
      final cancelled = await load(status: 6);
      expect(cancelled.reviewBlocker, 'Ocjenjivanje je moguće samo za završene narudžbe.');

      final rated = await load(reviews: [reviewJson()]);
      expect(rated.reviewBlocker, 'Sva jela iz ove narudžbe su već ocijenjena.');
      expect(rated.reviewFor(1)!.rating, 4);
    });
  });

  group('ekrani', () {
    // FilledButton.icon pravi privatni podtip, pa ga byType ne pronalazi.
    FilledButton filledButton(WidgetTester tester, String label) => tester.widget<FilledButton>(
      find.ancestor(of: find.text(label), matching: find.bySubtype<FilledButton>()),
    );

    Future<void> open(WidgetTester tester, Widget screen) async {
      final provider = CartProvider(
        orders: OrderService(api()),
        menu: MenuService(api()),
        storage: CartStorage(),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderService>.value(value: OrderService(api())),
            Provider<ReviewService>.value(value: ReviewService(api())),
            ChangeNotifierProvider<CartProvider>.value(value: provider),
          ],
          child: MaterialApp(theme: AppTheme.light, home: screen),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('detalji prikazuju zamrznute cijene i nacin placanja, ocjenjivanje je moguce za zavrsenu', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 5, isPaid: true, paymentStatus: 1, paymentMethodName: 'Kartica'));
      routes['GET /api/reviews'] = (_) => jsonResponse(pagedJson([]));

      await open(tester, const OrderDetailScreen(orderId: 42));

      expect(find.text('2 × 12,00 KM'), findsOneWidget);
      expect(find.text('Kartica'), findsOneWidget);
      expect(find.text('Plaćeno'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ocijeni'), 300);
      expect(filledButton(tester, 'Ocijeni').onPressed, isNotNull);
    });

    testWidgets('otkazana narudzba: Ocijeni je onemoguceno uz vidljiv razlog', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 6, cancelReason: 'Gost je odustao'));
      routes['GET /api/reviews'] = (_) => jsonResponse(pagedJson([]));

      await open(tester, const OrderDetailScreen(orderId: 42));

      expect(find.text('Gost je odustao'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ocijeni'), 300);
      expect(filledButton(tester, 'Ocijeni').onPressed, isNull);
      expect(find.text('Ocjenjivanje je moguće samo za završene narudžbe.'), findsOneWidget);
    });

    testWidgets('ocjenjivanje: slanje je zakljucano dok nije odabrana ocjena, pa se salje jedna recenzija', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 5));
      routes['GET /api/reviews'] = (_) => jsonResponse(pagedJson([]));
      routes['POST /api/reviews'] = (_) => jsonResponse(reviewJson(rating: 4), 201);

      await open(tester, const OrderReviewScreen(orderId: 42));

      expect(find.text('Odaberite ocjenu za bar jedno jelo.'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

      await tester.tap(find.bySemanticsLabel('Ocjena 4 od 5'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Odlično');
      await tester.tap(find.widgetWithText(FilledButton, 'Pošalji ocjene'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Pošalji ocjene').last);
      await tester.pumpAndSettle();

      final post = requests.singleWhere((r) => r.method == 'POST');
      expect(jsonDecode(post.body), {'orderId': 42, 'menuItemId': 1, 'rating': 4, 'comment': 'Odlično'});
    });

    testWidgets('ocjenjivanje: greska servera se prikazuje ispod jela, a ostaje na ekranu', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 5));
      routes['GET /api/reviews'] = (_) => jsonResponse(pagedJson([]));
      routes['POST /api/reviews'] = (_) => jsonResponse({'message': 'Već ste ocijenili ovo jelo iz ove narudžbe.'}, 400);

      await open(tester, const OrderReviewScreen(orderId: 42));
      await tester.tap(find.bySemanticsLabel('Ocjena 5 od 5'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Pošalji ocjene'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Pošalji ocjene').last);
      await tester.pumpAndSettle();

      expect(find.text('Već ste ocijenili ovo jelo iz ove narudžbe.'), findsOneWidget);
      expect(find.byType(OrderReviewScreen), findsOneWidget);
    });
  });
}
