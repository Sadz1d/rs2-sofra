import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofra_mobile/models/dining_table.dart';
import 'package:sofra_mobile/models/menu_item.dart';
import 'package:sofra_mobile/models/order_type.dart';
import 'package:sofra_mobile/providers/cart_provider.dart';
import 'package:sofra_mobile/screens/cart/cart_screen.dart';
import 'package:sofra_mobile/screens/cart/select_table_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/cart_storage.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/table_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/utils/routes.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Future<http.Response> Function(http.Request request) handler;
  late CartProvider cart;
  late TableService tables;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    handler = (request) async => switch (request.url.path) {
      '/api/orders/quote' => jsonResponse(quoteJson()),
      _ => jsonResponse(menuItemJson()),
    };
    final api = ApiClient(tokenStore: newTokenStore(), client: MockClient((request) => handler(request)));
    cart = CartProvider(orders: OrderService(api), menu: MenuService(api), storage: CartStorage());
    tables = TableService(api);
  });

  Future<void> pumpCart(WidgetTester tester, {Widget home = const CartScreen()}) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          Provider<TableService>.value(value: tables),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: home,
          routes: {AppRoutes.selectTable: (_) => SelectTableScreen(scannerBuilder: (_, _) => const SizedBox())},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fillCart({OrderType type = OrderType.takeaway}) async {
    await cart.bindUser(7);
    await cart.setType(type);
    await cart.add(testMenuItem(), quantity: 2);
  }

  testWidgets('prazna korpa pokazuje prazno stanje s dugmem za povratak na meni', (tester) async {
    await cart.bindUser(7);
    await pumpCart(tester);

    expect(find.text('Korpa je prazna. Dodajte jela iz menija.'), findsOneWidget);
    expect(find.text('Pogledaj meni'), findsOneWidget);
    expect(find.text('Isprazni'), findsNothing);
  });

  testWidgets('iznosi su tacno ono sto je vratio server, a dugme nosi ukupno', (tester) async {
    handler = (request) async => request.url.path == '/api/orders/quote'
        ? jsonResponse(quoteJson(subtotal: 24.0, discount: 3.6, tax: 3.47, total: 23.87, promotionCode: 'ROSTILJ15'))
        : jsonResponse(menuItemJson());
    await fillCart();

    await pumpCart(tester);

    expect(find.text('24,00 KM'), findsWidgets);
    expect(find.text('−3,60 KM'), findsOneWidget);
    expect(find.text('Popust (ROSTILJ15)'), findsOneWidget);
    expect(find.text('PDV (17 %)'), findsOneWidget);
    expect(find.text('3,47 KM'), findsOneWidget);
    expect(find.text('Nastavi na plaćanje · 23,87 KM'), findsOneWidget);
  });

  testWidgets('za stolom bez stola je dugme onemoguceno uz razlog, a sa stolom je aktivno', (tester) async {
    await fillCart(type: OrderType.dineIn);
    await pumpCart(tester);

    expect(find.textContaining('Odaberite sto'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Nastavi na plaćanje · 28,08 KM')).onPressed,
      isNull,
    );

    await cart.setTable(DiningTable.fromJson(tableJson()));
    await tester.pumpAndSettle();

    expect(find.text('Sto 7 · Terasa'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Nastavi na plaćanje · 28,08 KM')).onPressed,
      isNotNull,
    );
  });

  testWidgets('QR otvara odabir stola, a odabrani sto se pojavljuje u korpi', (tester) async {
    await fillCart(type: OrderType.dineIn);
    await pumpCart(tester);
    handler = (request) async => switch (request.url.path) {
      '/api/orders/quote' => jsonResponse(quoteJson()),
      _ => jsonResponse(tableJson(number: 10, code: 'QR-TERASA-10')),
    };

    await tester.tap(find.text('QR'));
    await tester.pumpAndSettle();
    expect(find.text('Odaberite sto'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Kod stola'), 'QR-TERASA-10');
    await tester.tap(find.text('Potvrdi sto'));
    await tester.pumpAndSettle();

    expect(find.text('Odaberite sto'), findsNothing);
    expect(find.text('Sto 10 · Terasa'), findsOneWidget);
    expect(cart.table!.qrCode, 'QR-TERASA-10');
  });

  testWidgets('nevazeci promo kod pokazuje razlog sa servera ispod polja', (tester) async {
    await fillCart();
    await pumpCart(tester);
    handler = (request) async => request.url.path == '/api/orders/quote'
        ? jsonResponse({'message': "Promo kod 'XYZ' ne postoji."}, 400)
        : jsonResponse(menuItemJson());

    await tester.enterText(find.widgetWithText(TextFormField, 'Promo kod'), 'xyz');
    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    expect(find.text("Promo kod 'XYZ' ne postoji."), findsOneWidget);
    expect(cart.promoCode, isNull);
  });

  testWidgets('smanjenje kolicine na 1 uklanja stavku i prazni korpu', (tester) async {
    await cart.bindUser(7);
    await cart.setType(OrderType.takeaway);
    await cart.add(testMenuItem());
    await pumpCart(tester);

    await tester.tap(find.byTooltip('Ukloni iz korpe'));
    await tester.pumpAndSettle();

    expect(cart.isEmpty, isTrue);
    expect(find.text('Korpa je prazna. Dodajte jela iz menija.'), findsOneWidget);
  });

  testWidgets('pri otvaranju se pokaze nedostupno jelo i promijenjena cijena', (tester) async {
    await cart.bindUser(7);
    await cart.setType(OrderType.takeaway);
    await cart.add(testMenuItem());
    await cart.add(MenuItem.fromJson(menuItemJson(id: 2, name: 'Šopska salata')));
    handler = (request) async => switch (request.url.path) {
      '/api/orders/quote' => jsonResponse(quoteJson()),
      '/api/menu-items/1' => jsonResponse({...menuItemJson(), 'price': 13.5}),
      _ => jsonResponse(menuItemJson(id: 2, name: 'Šopska salata', isAvailable: false)),
    };

    await pumpCart(tester);

    expect(find.text('Cijena je promijenjena: 12,00 KM → 13,50 KM'), findsOneWidget);
    expect(find.text('Trenutno nedostupno – uklonite ga iz korpe.'), findsOneWidget);
    expect(find.text('Neka jela u korpi više nisu dostupna. Uklonite ih da biste nastavili.'), findsOneWidget);
    expect(find.text('Uklonite nedostupna jela iz korpe.'), findsOneWidget);

    await tester.tap(find.text('Ukloni nedostupna jela'));
    await tester.pumpAndSettle();

    expect(cart.lines.map((l) => l.name), ['Ćevapi u somunu']);
  });

  group('odabir stola', () {
    late ValueChanged<String> scanned;

    Future<void> openSelectTable(WidgetTester tester) async {
      await tester.pumpWidget(
        Provider<TableService>.value(
          value: tables,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push<DiningTable>(
                      MaterialPageRoute(
                        builder: (_) => SelectTableScreen(
                          scannerBuilder: (_, callback) {
                            scanned = callback;
                            return const Text('KAMERA');
                          },
                        ),
                      ),
                    ),
                    child: const Text('otvori'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('otvori'));
      await tester.pumpAndSettle();
    }

    testWidgets('rucni unos koda trazi sto kod servera i vraca ga', (tester) async {
      handler = (_) async => jsonResponse(tableJson(number: 10, code: 'QR-TERASA-10'));
      await openSelectTable(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'Kod stola'), ' qr-terasa-10 ');
      await tester.tap(find.text('Potvrdi sto'));
      await tester.pumpAndSettle();

      expect(find.text('Odaberite sto'), findsNothing, reason: 'ekran se zatvorio s odabranim stolom');
    });

    testWidgets('nepoznat kod pokazuje razlog sa servera ispod polja i ostaje na ekranu', (tester) async {
      handler = (_) async => jsonResponse({'message': "Sto sa QR kodom 'NEMA' ne postoji ili nije aktivan."}, 404);
      await openSelectTable(tester);

      await tester.enterText(find.widgetWithText(TextFormField, 'Kod stola'), 'NEMA');
      await tester.tap(find.text('Potvrdi sto'));
      await tester.pumpAndSettle();

      expect(find.text("Sto sa QR kodom 'NEMA' ne postoji ili nije aktivan."), findsOneWidget);
      expect(find.text('Odaberite sto'), findsOneWidget);
    });

    testWidgets('prazan unos trazi kod prije slanja', (tester) async {
      var requests = 0;
      handler = (_) async {
        requests++;
        return jsonResponse(tableJson());
      };
      await openSelectTable(tester);

      await tester.tap(find.text('Potvrdi sto'));
      await tester.pumpAndSettle();

      expect(find.text('Unesite kod stola.'), findsOneWidget);
      expect(requests, 0);
    });

    testWidgets('skenirani kod se ubacuje u polje i provjerava, a odbijeni se ne salje ponovo', (tester) async {
      var requests = 0;
      handler = (_) async {
        requests++;
        return jsonResponse({'message': 'Nepoznat kod.'}, 404);
      };
      await openSelectTable(tester);

      scanned('QR-X');
      await tester.pumpAndSettle();
      scanned('QR-X');
      scanned('QR-X');
      await tester.pumpAndSettle();

      expect(find.text('Nepoznat kod.'), findsOneWidget);
      expect(requests, 1);
      expect(find.widgetWithText(TextFormField, 'QR-X'), findsOneWidget);
    });
  });
}
