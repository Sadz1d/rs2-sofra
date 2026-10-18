import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/order_request.dart';
import 'package:sofra_mobile/models/order_type.dart';
import 'package:sofra_mobile/providers/checkout_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/card_payment_gateway.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/payment_service.dart';

import 'support/fakes.dart';
import 'support/order_fixtures.dart';

class FakeGateway implements CardPaymentGateway {
  FakeGateway({this.configured = true});

  final bool configured;
  final List<CardPaymentResult> results = [];
  final List<String> secrets = [];

  @override
  bool get isConfigured => configured;

  @override
  Future<CardPaymentResult> pay({required String clientSecret}) async {
    secrets.add(clientSecret);
    return results.removeAt(0);
  }
}

void main() {
  late List<http.Request> requests;

  /// Odgovori servera po putanji; svaki odgovor je red cekanja, a posljednji se ponavlja.
  late Map<String, List<http.Response>> replies;
  late FakeGateway gateway;
  late int placedCalls;

  http.Response order({int status = 0, int? paymentStatus, bool isPaid = false, bool cancellable = true}) =>
      jsonResponse(
        orderJson(
          status: status,
          paymentStatus: paymentStatus,
          isPaid: isPaid,
          paymentMethodName: paymentStatus == null ? null : 'Kartica',
          allowedTransitions: cancellable
              ? const [
                  {'status': 6, 'label': 'Otkazana'},
                ]
              : const [],
        ),
      );

  CheckoutProvider newCheckout({OrderRequest? request, int maxPolls = 5}) {
    final api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((req) async {
        requests.add(req);
        final queue = replies[req.url.path] ?? (throw StateError('Neocekivan zahtjev: ${req.method} ${req.url.path}'));
        return queue.length > 1 ? queue.removeAt(0) : queue.first;
      }),
    );
    return CheckoutProvider(
      orders: OrderService(api),
      payments: PaymentService(api),
      gateway: gateway,
      request: request,
      onOrderPlaced: () async => placedCalls++,
      pollInterval: Duration.zero,
      maxPolls: maxPolls,
    );
  }

  const cartRequest = OrderRequest(
    type: OrderType.dineIn,
    tableCode: 'QR-TERASA-07',
    items: [OrderRequestLine(menuItemId: 1, quantity: 2)],
  );

  final intent = jsonResponse({'paymentId': 3, 'clientSecret': 'pi_1_secret_x', 'amount': 20.89, 'currency': 'bam'});

  setUp(() {
    requests = [];
    placedCalls = 0;
    gateway = FakeGateway();
    replies = {
      '/api/orders': [jsonResponse(orderJson(), 201)],
      '/api/orders/42': [order()],
      '/api/payments/intent': [intent],
      '/api/orders/42/status': [order(status: 6, cancellable: false)],
    };
  });

  int count(String path) => requests.where((r) => r.url.path == path).length;

  group('gotovina', () {
    test('narudzba se kreira iz korpe, korpa se prazni, a placanje ne ide na server', () async {
      final checkout = newCheckout(request: cartRequest)..selectMethod(PayMethod.cash);

      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.cashPlaced);
      expect(checkout.order!.number, 'ORD-20261018-0042');
      expect(placedCalls, 1);
      expect(count('/api/orders'), 1);
      expect(count('/api/payments/intent'), 0);
      expect(jsonDecode(requests.first.body)['tableCode'], 'QR-TERASA-07');
    });

    test('odbijena narudzba ostaje na izboru nacina placanja s razlogom i ne prazni korpu', () async {
      replies['/api/orders'] = [
        jsonResponse({'message': 'Sljedeća jela trenutno nisu dostupna: Ajvar.'}, 400),
      ];
      final checkout = newCheckout(request: cartRequest)..selectMethod(PayMethod.cash);

      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.choosing);
      expect(checkout.error, 'Sljedeća jela trenutno nisu dostupna: Ajvar.');
      expect(checkout.order, isNull);
      expect(placedCalls, 0);
    });
  });

  group('kartica', () {
    test('uspjeh se prikazuje tek kad server potvrdi, ne kad SDK javi da je gotovo', () async {
      replies['/api/orders/42'] = [
        order(paymentStatus: 0),
        order(paymentStatus: 0),
        order(paymentStatus: 1, isPaid: true),
      ];
      gateway.results.add(const CardPaymentCompleted());
      final checkout = newCheckout(request: cartRequest);
      final phases = <CheckoutPhase>[];
      checkout.addListener(() => phases.add(checkout.phase));

      await checkout.submit();

      expect(gateway.secrets, ['pi_1_secret_x']);
      expect(
        phases,
        containsAllInOrder([CheckoutPhase.placingOrder, CheckoutPhase.cardSheet, CheckoutPhase.confirming]),
      );
      expect(phases.indexOf(CheckoutPhase.paid), greaterThan(phases.indexOf(CheckoutPhase.confirming)));
      expect(count('/api/orders/42'), 3, reason: 'dva puta jos Pending, treci put Succeeded');
      expect(checkout.phase, CheckoutPhase.paid);
      expect(checkout.order!.isPaid, isTrue);
    });

    test('SDK javlja uspjeh, ali server kaze da je placanje Failed -> kartica nije dovrsena', () async {
      replies['/api/orders/42'] = [order(paymentStatus: 2)];
      gateway.results.add(const CardPaymentCompleted());
      final checkout = newCheckout(request: cartRequest);

      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
      expect(checkout.cardProblem, 'Banka je odbila plaćanje karticom.');
      expect(checkout.order!.isCancellable, isTrue);
    });

    test('kartica odbijena u formi: narudzba postoji, ponuda je ponovni pokusaj s istom narudzbom', () async {
      gateway.results
        ..add(const CardPaymentFailed('Your card was declined.'))
        ..add(const CardPaymentCompleted());
      replies['/api/orders/42'] = [order(paymentStatus: 2), order(paymentStatus: 1, isPaid: true)];
      final checkout = newCheckout(request: cartRequest);

      await checkout.submit();
      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
      expect(checkout.cardProblem, 'Your card was declined.');
      expect(placedCalls, 1);

      await checkout.retryCard();

      expect(checkout.phase, CheckoutPhase.paid);
      expect(count('/api/orders'), 1, reason: 'retry ne kreira novu narudzbu');
      expect(count('/api/payments/intent'), 2);
    });

    test('odustajanje od forme nije greska kartice, ali ostavlja narudzbu neplacenom s putem dalje', () async {
      gateway.results.add(const CardPaymentCanceled());
      final checkout = newCheckout(request: cartRequest);

      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
      expect(checkout.cardProblem, contains('prekinuto'));
      expect(checkout.order!.isCancellable, isTrue);
    });

    test('greska pri kreiranju placanja (npr. vec u obradi) pokazuje poruku servera i ne otvara formu', () async {
      replies['/api/payments/intent'] = [
        jsonResponse({'message': 'Plaćanje ove narudžbe je već u obradi.'}, 400),
      ];
      final checkout = newCheckout(request: cartRequest);

      await checkout.submit();

      expect(gateway.secrets, isEmpty);
      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
      expect(checkout.cardProblem, 'Plaćanje ove narudžbe je već u obradi.');
    });

    test(
      'kad potvrda kasni, ishod je nepoznat: "kasni", a ne "uspjelo" ni "neuspjelo"; provjera se moze ponoviti',
      () async {
        gateway.results.add(const CardPaymentCompleted());
        replies['/api/orders/42'] = [order(paymentStatus: 0)];
        final checkout = newCheckout(request: cartRequest, maxPolls: 3);

        await checkout.submit();
        expect(checkout.phase, CheckoutPhase.confirmationDelayed);
        expect(count('/api/orders/42'), 3);

        replies['/api/orders/42'] = [order(paymentStatus: 1, isPaid: true)];
        await checkout.checkAgain();
        expect(checkout.phase, CheckoutPhase.paid);
      },
    );

    test('privremena greska mreze pri provjeri ne prekida cekanje', () async {
      gateway.results.add(const CardPaymentCompleted());
      replies['/api/orders/42'] = [http.Response('', 500), order(paymentStatus: 1, isPaid: true)];
      final checkout = newCheckout(request: cartRequest);

      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.paid);
    });

    test('bez Stripe kljuca kartica se ne nudi i ne moze izabrati', () async {
      gateway = FakeGateway(configured: false);
      final checkout = newCheckout(request: cartRequest)..selectMethod(PayMethod.cash);

      checkout.selectMethod(PayMethod.card);

      expect(checkout.cardAvailable, isFalse);
      expect(checkout.method, PayMethod.cash);
    });
  });

  group('nakon neuspjeha', () {
    Future<CheckoutProvider> failedCard() async {
      gateway.results.add(const CardPaymentCanceled());
      replies['/api/orders/42'] = [order(paymentStatus: 2)];
      final checkout = newCheckout(request: cartRequest);
      await checkout.submit();
      return checkout;
    }

    test('gotovina umjesto kartice zavrsava u stanju "naplacuje osoblje"', () async {
      final checkout = await failedCard();

      checkout.switchToCash();

      expect(checkout.phase, CheckoutPhase.cashPlaced);
      expect(checkout.cardProblem, isNull);
    });

    test('otkazivanje narudzbe salje status Otkazana i zavrsava tok', () async {
      final checkout = await failedCard();

      await checkout.cancelOrder();

      expect(jsonDecode(requests.last.body), {'status': 6});
      expect(checkout.phase, CheckoutPhase.cancelled);
    });

    test('otkazivanje se ne salje ako server ne nudi taj prelaz (narudzba je vec potvrdjena)', () async {
      gateway.results.add(const CardPaymentCanceled());
      replies['/api/orders/42'] = [order(status: 1, paymentStatus: 2, cancellable: false)];
      final checkout = newCheckout(request: cartRequest);
      await checkout.submit();

      await checkout.cancelOrder();

      expect(checkout.order!.isCancellable, isFalse);
      expect(count('/api/orders/42/status'), 0);
      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
    });

    test('odbijeno otkazivanje ostavlja gosta na istom ekranu s razlogom', () async {
      final checkout = await failedCard();
      replies['/api/orders/42/status'] = [
        jsonResponse({'message': 'Narudžba se više ne može otkazati.'}, 400),
      ];

      await checkout.cancelOrder();

      expect(checkout.phase, CheckoutPhase.cardNotCompleted);
      expect(checkout.error, 'Narudžba se više ne može otkazati.');
    });
  });

  group('postojeca narudzba', () {
    test('placanje kartice ne kreira novu narudzbu', () async {
      gateway.results.add(const CardPaymentCompleted());
      replies['/api/orders/42'] = [order(paymentStatus: 2), order(paymentStatus: 1, isPaid: true)];
      final checkout = newCheckout();

      await checkout.loadOrder(42);
      await checkout.submit();

      expect(checkout.phase, CheckoutPhase.paid);
      expect(count('/api/orders'), 0);
      expect(placedCalls, 0);
    });

    test('zahtjev u toku se ne moze poslati dvaput', () async {
      gateway.results.add(const CardPaymentCompleted());
      replies['/api/orders/42'] = [order(paymentStatus: 1, isPaid: true)];
      final checkout = newCheckout(request: cartRequest);

      final first = checkout.submit();
      final second = checkout.submit();
      await Future.wait([first, second]);

      expect(count('/api/orders'), 1);
    });
  });
}
