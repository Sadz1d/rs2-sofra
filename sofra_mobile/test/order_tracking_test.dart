import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/signalr_event.dart';
import 'package:sofra_mobile/providers/order_tracking_provider.dart';
import 'package:sofra_mobile/screens/orders/order_tracking_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/card_payment_gateway.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/signalr_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/utils/formatting.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/order_fixtures.dart';

class _Gateway implements CardPaymentGateway {
  _Gateway(this.isConfigured);

  @override
  final bool isConfigured;

  @override
  Future<CardPaymentResult> pay({required String clientSecret}) async => const CardPaymentCompleted();
}

void main() {
  late FakeSignalRService signalR;
  late List<http.Request> requests;

  /// Odgovori za `GET /api/orders/42`: svaki poziv skida jedan, a posljednji se ponavlja.
  late List<http.Response> orderReplies;
  late http.Response Function(http.Request request) onStatus;

  OrderService orders() => OrderService(
    ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/orders/42/status') return onStatus(request);
        return orderReplies.length > 1 ? orderReplies.removeAt(0) : orderReplies.first;
      }),
    ),
  );

  http.Response order({
    int status = 0,
    int? paymentStatus,
    bool isPaid = false,
    bool cancellable = true,
    String? confirmedAt,
    String? preparationStartedAt,
    String? cancelReason,
    String? cancelledAt,
    String? estimatedReadyAt,
  }) => jsonResponse(
    orderJson(
      status: status,
      paymentStatus: paymentStatus,
      isPaid: isPaid,
      paymentMethodName: paymentStatus == null ? null : 'Kartica',
      confirmedAt: confirmedAt,
      preparationStartedAt: preparationStartedAt,
      estimatedReadyAt: estimatedReadyAt,
      cancelReason: cancelReason,
      cancelledAt: cancelledAt,
      allowedTransitions: cancellable
          ? const [
              {'status': 6, 'label': 'Otkazana'},
            ]
          : const [],
    ),
  );

  setUp(() {
    signalR = FakeSignalRService();
    requests = [];
    orderReplies = [order()];
    onStatus = (_) => order(status: 6, cancellable: false, cancelReason: null, cancelledAt: '2026-10-18T10:10:00');
  });

  int fetches() => requests.where((r) => r.method == 'GET').length;

  Future<void> eventually(bool Function() condition) async {
    for (var i = 0; i < 100 && !condition(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  OrderTrackingProvider newTracking({Duration poll = const Duration(seconds: 3)}) =>
      OrderTrackingProvider(orderId: 42, orders: orders(), signalR: signalR, paymentPollInterval: poll);

  group('OrderTrackingProvider', () {
    test('ucitava narudzbu, a greska prvog ucitavanja se pokazuje s mogucnoscu ponavljanja', () async {
      orderReplies = [
        jsonResponse({'message': 'Narudžba ne postoji.'}, 404),
      ];
      final tracking = newTracking();

      await tracking.load();

      expect(tracking.order, isNull);
      expect(tracking.error, 'Narudžba ne postoji.');

      orderReplies = [order()];
      await tracking.load();
      expect(tracking.order!.number, 'ORD-20261018-0042');
      expect(tracking.error, isNull);
      tracking.dispose();
    });

    test('promjena statusa ove narudzbe uzivo ponovo ucitava narudzbu, tudja se ignorise', () async {
      final tracking = newTracking();
      await tracking.load();
      orderReplies = [order(status: 2, preparationStartedAt: '2026-10-18T10:07:00')];

      signalR.events.add(SignalREvent(hub: 'orders', method: 'orderStatusChanged', data: {'orderId': 99}));
      await pumpEventQueue();
      expect(fetches(), 1);

      signalR.events.add(SignalREvent(hub: 'orders', method: 'orderStatusChanged', data: {'orderId': 42}));
      await eventually(() => tracking.order!.status.index == 2);

      expect(fetches(), 2);
      expect(tracking.order!.status.label, 'U pripremi');
      tracking.dispose();
    });

    test('nakon prekida veze stanje se povlaci s API-ja pri ponovnom spajanju', () async {
      signalR.status.value = RealtimeStatus.connected;
      final tracking = newTracking();
      await tracking.load();

      signalR.status.value = RealtimeStatus.disconnected;
      expect(tracking.connectionLost, isTrue);
      orderReplies = [order(status: 3)];
      await pumpEventQueue();
      expect(fetches(), 1, reason: 'dok veze nema, nema ni zahtjeva');

      signalR.status.value = RealtimeStatus.reconnecting;
      signalR.status.value = RealtimeStatus.connected;
      await eventually(() => tracking.order!.status.index == 3);

      expect(tracking.order!.status.label, 'Spremna');
      expect(tracking.connectionLost, isFalse);
      tracking.dispose();
    });

    test('dok je placanje u obradi, narudzba se povremeno provjerava i prestaje cim stigne potvrda', () async {
      orderReplies = [order(paymentStatus: 0), order(paymentStatus: 0), order(paymentStatus: 1, isPaid: true)];
      final tracking = newTracking(poll: const Duration(milliseconds: 20));

      await tracking.load();
      await eventually(() => tracking.order!.isPaid);
      final fetchesWhenPaid = fetches();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(tracking.order!.isPaid, isTrue);
      expect(fetches(), fetchesWhenPaid, reason: 'nakon potvrde nema vise provjeravanja');
      tracking.dispose();
    });

    test('otkazivanje salje status i prikazuje otkazanu narudzbu', () async {
      final tracking = newTracking();
      await tracking.load();

      await tracking.cancel();

      expect(tracking.order!.status.label, 'Otkazana');
      expect(tracking.order!.isCancellable, isFalse);
      tracking.dispose();
    });

    test('odbijeno otkazivanje pokazuje razlog servera i osvjezava stanje', () async {
      final tracking = newTracking();
      await tracking.load();
      onStatus = (_) => jsonResponse({'message': 'Narudžba je već potvrđena.'}, 400);
      orderReplies = [order(status: 1, cancellable: false)];

      await tracking.cancel();

      expect(tracking.actionError, 'Narudžba je već potvrđena.');
      expect(tracking.order!.isCancellable, isFalse);
      tracking.dispose();
    });
  });

  group('OrderTrackingScreen', () {
    Future<void> pump(WidgetTester tester, {bool stripeConfigured = true}) async {
      // Visok ekran: ListView gradi samo vidljive stavke, a trazene akcije su na dnu ekrana.
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderService>.value(value: orders()),
            Provider<SignalRService>.value(value: signalR),
            Provider<CardPaymentGateway>.value(value: _Gateway(stripeConfigured)),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const OrderTrackingScreen(orderId: 42)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('pokazuje trenutni status, korake s vremenima, stavke i iznose sa servera', (tester) async {
      orderReplies = [
        order(
          status: 2,
          paymentStatus: 1,
          isPaid: true,
          confirmedAt: '2026-10-18T10:05:00',
          preparationStartedAt: '2026-10-18T10:07:00',
          cancellable: false,
        ),
      ];

      await pump(tester);

      expect(find.text('ORD-20261018-0042 · Sto 7'), findsOneWidget);
      expect(find.text('Plaćeno'), findsOneWidget);
      expect(find.text('Trenutni status'), findsOneWidget);
      expect(find.text('U pripremi'), findsNWidgets(2), reason: 'u kartici statusa i kao tekuci korak');
      expect(find.text(formatTime(DateTime.utc(2026, 10, 18, 10, 5))), findsOneWidget);
      expect(find.text(formatTime(DateTime.utc(2026, 10, 18, 10, 7))), findsOneWidget);
      expect(find.text('2× Ćevapi u somunu'), findsOneWidget);
      expect(find.text('Bez luka'), findsOneWidget);
      expect(find.text('20,89 KM'), findsOneWidget);
      expect(find.text('Ukupno (plaćeno: kartica)'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Otkaži narudžbu'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Otkaži narudžbu')).onPressed, isNull);
      expect(find.text('Priprema je već počela, pa se narudžba više ne može otkazati.'), findsOneWidget);
      expect(find.text('Plati karticom'), findsNothing);
    });

    testWidgets('narudzba u toku pokazuje procijenjeno vrijeme spremnosti sa servera', (tester) async {
      orderReplies = [order(status: 2, confirmedAt: '2026-10-18T10:05:00', estimatedReadyAt: '2026-10-18T10:25:00Z')];

      await pump(tester);

      expect(
        find.text('Procijenjeno vrijeme spremnosti: oko ${formatTime(DateTime.utc(2026, 10, 18, 10, 25))}'),
        findsOneWidget,
      );
    });

    testWidgets('status se mijenja uzivo, bez rucnog osvjezavanja', (tester) async {
      await pump(tester);
      expect(find.text('Na čekanju'), findsOneWidget);

      orderReplies = [order(status: 3, cancellable: false)];
      signalR.events.add(SignalREvent(hub: 'orders', method: 'orderStatusChanged', data: {'orderId': 42}));
      await tester.pumpAndSettle();

      expect(find.text('Na čekanju'), findsNothing);
      expect(find.text('Spremna'), findsNWidgets(2));
      expect(
        tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Otkaži narudžbu')).onPressed,
        isNull,
        reason: 'server vise ne nudi otkazivanje, pa je dugme onemoguceno uz objasnjenje',
      );
    });

    testWidgets('dugme za otkazivanje je aktivno samo kad ga server dozvoljava i trazi potvrdu', (tester) async {
      await pump(tester);

      await tester.tap(find.text('Otkaži narudžbu'));
      await tester.pumpAndSettle();
      expect(find.text('Otkazati narudžbu?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Otkaži narudžbu'));
      await tester.pumpAndSettle();

      expect(find.text('Narudžba je otkazana'), findsOneWidget);
      expect(find.text('Otkaži narudžbu'), findsNothing);
      expect(find.text('Narudžba ORD-20261018-0042 je otkazana.'), findsOneWidget);
    });

    testWidgets('neplacena narudzba nudi karticu, a bez Stripe kljuca je dugme onemoguceno uz razlog', (tester) async {
      await pump(tester, stripeConfigured: false);

      expect(find.text('Čeka plaćanje'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Plati karticom')).onPressed, isNull);
      expect(find.text('Kartično plaćanje nije podešeno u ovoj verziji aplikacije.'), findsOneWidget);
    });

    testWidgets('neuspjelo placanje se pokazuje i nudi ponovni pokusaj', (tester) async {
      orderReplies = [order(paymentStatus: 2)];

      await pump(tester);

      expect(find.text('Plaćanje nije uspjelo'), findsOneWidget);
      expect(find.textContaining('Možete pokušati ponovo'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Plati karticom')).onPressed, isNotNull);
    });

    testWidgets('otkazana narudzba pokazuje razlog umjesto koraka', (tester) async {
      orderReplies = [
        order(status: 6, cancellable: false, cancelReason: 'Gost je otišao.', cancelledAt: '2026-10-18T10:10:00'),
      ];

      await pump(tester);

      expect(find.text('Razlog: Gost je otišao.'), findsOneWidget);
      expect(find.text('Primljena'), findsNothing);
      expect(find.text('Plati karticom'), findsNothing);
    });

    testWidgets('greska ucitavanja ima ponovni pokusaj', (tester) async {
      orderReplies = [
        jsonResponse({'message': 'Server nije dostupan.'}, 500),
      ];
      await pump(tester);
      expect(find.text('Server nije dostupan.'), findsOneWidget);

      orderReplies = [order()];
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();

      expect(find.text('Trenutni status'), findsOneWidget);
    });
  });
}
