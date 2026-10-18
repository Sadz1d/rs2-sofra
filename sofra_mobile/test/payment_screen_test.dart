import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofra_mobile/models/dining_table.dart';
import 'package:sofra_mobile/providers/cart_provider.dart';
import 'package:sofra_mobile/screens/checkout/payment_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/card_payment_gateway.dart';
import 'package:sofra_mobile/services/cart_storage.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/payment_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/utils/routes.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

class _Gateway implements CardPaymentGateway {
  _Gateway({this.configured = true});

  final bool configured;
  final List<CardPaymentResult> results = [];

  @override
  bool get isConfigured => configured;

  @override
  Future<CardPaymentResult> pay({required String clientSecret}) async => results.removeAt(0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CartProvider cart;
  late OrderService orders;
  late PaymentService payments;
  late _Gateway gateway;
  late List<http.Request> requests;
  late http.Response Function(http.Request request) orderReply;
  late http.Response Function(http.Request request) orderCreateReply;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    requests = [];
    gateway = _Gateway();
    orderCreateReply = (_) => jsonResponse(orderJson(), 201);
    orderReply = (_) => jsonResponse(orderJson(isPaid: true, paymentStatus: 1, paymentMethodName: 'Kartica'));
    final api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        return switch ((request.method, request.url.path)) {
          ('POST', '/api/orders/quote') => jsonResponse(quoteJson(total: 28.08)),
          ('POST', '/api/orders') => orderCreateReply(request),
          ('POST', '/api/payments/intent') => jsonResponse({
            'paymentId': 3,
            'clientSecret': 'pi_1_secret_x',
            'amount': 28.08,
            'currency': 'bam',
          }),
          ('GET', '/api/orders/42') => orderReply(request),
          _ => jsonResponse(menuItemJson()),
        };
      }),
    );
    orders = OrderService(api);
    payments = PaymentService(api);
    cart = CartProvider(orders: orders, menu: MenuService(api), storage: CartStorage());
    await cart.bindUser(7);
    await cart.add(testMenuItem(), quantity: 2);
    await cart.setTable(DiningTable.fromJson(tableJson()));
  });

  Future<void> pump(WidgetTester tester, {int? orderId}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          Provider<OrderService>.value(value: orders),
          Provider<PaymentService>.value(value: payments),
          Provider<CardPaymentGateway>.value(value: gateway),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pushNamed(AppRoutes.checkout, arguments: orderId),
                  child: const Text('otvori'),
                ),
              ),
            ),
          ),
          onGenerateRoute: (settings) {
            final Widget screen = switch (settings.name) {
              AppRoutes.checkout => PaymentScreen(orderId: settings.arguments as int?),
              AppRoutes.orderTracking => Scaffold(body: Text('PRACENJE ${settings.arguments}')),
              _ => const SizedBox(),
            };
            return MaterialPageRoute(builder: (_) => screen, settings: settings);
          },
        ),
      ),
    );
    await tester.tap(find.text('otvori'));
    await tester.pumpAndSettle();
  }

  int count(String method, String path) => requests.where((r) => r.method == method && r.url.path == path).length;

  testWidgets('pokazuje sazetak narudzbe s iznosom sa servera i oba nacina placanja', (tester) async {
    await pump(tester);

    expect(find.text('Narudžba · Sto 7 · Terasa'), findsOneWidget);
    expect(find.text('2 stavke · uklj. PDV i popust'), findsOneWidget);
    expect(find.text('28,08 KM'), findsOneWidget);
    expect(find.text('Kartica'), findsOneWidget);
    expect(find.text('Gotovina'), findsOneWidget);
    expect(find.text('Plati karticom · 28,08 KM'), findsOneWidget);
  });

  testWidgets('bez Stripe kljuca je kartica onemogucena uz razlog, a gotovina izabrana', (tester) async {
    gateway = _Gateway(configured: false);

    await pump(tester);

    expect(find.text('Kartično plaćanje nije podešeno u ovoj verziji aplikacije.'), findsOneWidget);
    expect(find.text('Pošalji narudžbu · 28,08 KM'), findsOneWidget);
    await tester.tap(find.text('Kartica'));
    await tester.pump();
    expect(find.text('Pošalji narudžbu · 28,08 KM'), findsOneWidget, reason: 'tap na onemoguceno ne mijenja izbor');
  });

  testWidgets('potvrda prije placanja pokazuje konacni iznos, a odustajanje ne kreira narudzbu', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Plati karticom · 28,08 KM'));
    await tester.pumpAndSettle();

    expect(find.text('Potvrdi plaćanje'), findsOneWidget);
    expect(find.textContaining('28,08 KM'), findsWidgets);
    expect(find.textContaining('Karticom će biti naplaćeno 28,08 KM'), findsOneWidget);

    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();

    expect(count('POST', '/api/orders'), 0);
    expect(cart.isEmpty, isFalse);
  });

  testWidgets('gotovina: narudzba se salje, korpa se prazni, a gost dobija objasnjenje sta slijedi', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Gotovina'));
    await tester.pump();

    await tester.tap(find.text('Pošalji narudžbu · 28,08 KM'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Iznos od 28,08 KM plaćate gotovinom osoblju'),
      findsOneWidget,
      reason: 'potvrda s iznosom',
    );
    await tester.tap(find.text('Pošalji narudžbu'));
    await tester.pumpAndSettle();

    expect(count('POST', '/api/orders'), 1);
    expect(count('POST', '/api/payments/intent'), 0);
    expect(cart.isEmpty, isTrue);
    expect(find.text('Narudžba je poslana'), findsOneWidget);
    expect(find.textContaining('plaćate gotovinom osoblju'), findsOneWidget);
    expect(find.textContaining('Konobar će naplatiti za stolom.'), findsOneWidget);

    await tester.tap(find.text('Prati narudžbu'));
    await tester.pumpAndSettle();
    expect(find.text('PRACENJE 42'), findsOneWidget);
  });

  testWidgets('kartica uspjesno placena (potvrdio server) vodi na pracenje narudzbe', (tester) async {
    gateway.results.add(const CardPaymentCompleted());
    await pump(tester);

    await tester.tap(find.text('Plati karticom · 28,08 KM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potvrdi i plati'));
    await tester.pumpAndSettle();

    expect(find.text('PRACENJE 42'), findsOneWidget);
    expect(find.textContaining('Plaćanje je potvrđeno.'), findsOneWidget);
  });

  testWidgets('odbijena kartica: gost ima ponovni pokusaj, gotovinu i otkazivanje (jer server dozvoljava)', (
    tester,
  ) async {
    gateway.results.add(const CardPaymentFailed('Your card was declined.'));
    orderReply = (_) => jsonResponse(orderJson(paymentStatus: 2, paymentMethodName: 'Kartica'));
    await pump(tester);

    await tester.tap(find.text('Plati karticom · 28,08 KM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potvrdi i plati'));
    await tester.pumpAndSettle();

    expect(find.text('Plaćanje nije dovršeno'), findsOneWidget);
    expect(find.textContaining('Your card was declined.'), findsOneWidget);
    expect(find.textContaining('još nije plaćena'), findsOneWidget);
    expect(find.text('Pokušaj ponovo'), findsOneWidget);
    expect(find.text('Plati gotovinom'), findsOneWidget);
    expect(find.text('Otkaži narudžbu'), findsOneWidget);
    expect(cart.isEmpty, isTrue, reason: 'narudzba je kreirana, korpa je prazna');
  });

  testWidgets('otkazivanje se ne nudi ako server vise ne dozvoljava prelaz u Otkazana', (tester) async {
    gateway.results.add(const CardPaymentFailed('Your card was declined.'));
    orderReply = (_) => jsonResponse(orderJson(status: 1, paymentStatus: 2, allowedTransitions: const []));
    await pump(tester);

    await tester.tap(find.text('Plati karticom · 28,08 KM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potvrdi i plati'));
    await tester.pumpAndSettle();

    expect(find.text('Otkaži narudžbu'), findsNothing);
    expect(find.text('Pokušaj ponovo'), findsOneWidget);
  });

  testWidgets('narudzba odbijena na serveru ostaje na izboru uz poruku servera, korpa ostaje', (tester) async {
    orderCreateReply = (_) => jsonResponse({'message': 'Sljedeća jela trenutno nisu dostupna: Ćevapi.'}, 400);
    await pump(tester);

    await tester.tap(find.text('Plati karticom · 28,08 KM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potvrdi i plati'));
    await tester.pumpAndSettle();

    expect(find.text('Sljedeća jela trenutno nisu dostupna: Ćevapi.'), findsOneWidget);
    expect(find.text('Plati karticom · 28,08 KM'), findsOneWidget);
    expect(cart.isEmpty, isFalse);
  });

  testWidgets('placanje postojece narudzbe pokazuje njen iznos i ne kreira novu', (tester) async {
    orderReply = (_) => jsonResponse(orderJson(paymentStatus: 2, paymentMethodName: 'Kartica'));
    gateway.results.add(const CardPaymentCompleted());
    await pump(tester, orderId: 42);

    expect(find.text('Narudžba · Sto 7'), findsOneWidget);
    expect(find.text('20,89 KM'), findsOneWidget);
    orderReply = (_) => jsonResponse(orderJson(isPaid: true, paymentStatus: 1, paymentMethodName: 'Kartica'));
    await tester.tap(find.text('Plati karticom · 20,89 KM'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potvrdi i plati'));
    await tester.pumpAndSettle();

    expect(count('POST', '/api/orders'), 0);
    expect(find.text('PRACENJE 42'), findsOneWidget);
  });
}
