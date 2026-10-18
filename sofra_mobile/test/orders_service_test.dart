import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/models/order_request.dart';
import 'package:sofra_mobile/models/order_status.dart';
import 'package:sofra_mobile/models/order_type.dart';
import 'package:sofra_mobile/models/payment_status.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/payment_service.dart';
import 'package:sofra_mobile/services/table_service.dart';

import 'support/fakes.dart';
import 'support/order_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;

  ApiClient api() => ApiClient(
    tokenStore: newTokenStore(),
    client: MockClient((request) {
      requests.add(request);
      return handler(request);
    }),
  );

  setUp(() {
    requests = [];
    handler = (_) async => jsonResponse({});
  });

  const request = OrderRequest(
    type: OrderType.dineIn,
    tableCode: 'QR-TERASA-07',
    promoCode: 'ROSTILJ15',
    note: 'Bez soli',
    items: [OrderRequestLine(menuItemId: 1, quantity: 2, note: 'Bez luka')],
  );

  group('OrderService', () {
    test('quote salje stavke, tip, stol i promo kod, a iznose cita onako kako ih je server vratio', () async {
      handler = (_) async => jsonResponse(quoteJson(discount: 3.6, total: 24.48, promotionCode: 'ROSTILJ15'));

      final quote = await OrderService(api()).quote(request);

      expect((requests.single.method, requests.single.url.path), ('POST', '/api/orders/quote'));
      expect(jsonDecode(requests.single.body), {
        'type': 0,
        'tableCode': 'QR-TERASA-07',
        'promoCode': 'ROSTILJ15',
        'note': 'Bez soli',
        'items': [
          {'menuItemId': 1, 'quantity': 2, 'note': 'Bez luka'},
        ],
      });
      expect(quote.discount, 3.6);
      expect(quote.total, 24.48);
      expect(quote.taxRatePercent, 17.0);
      expect(quote.promotionCode, 'ROSTILJ15');
      expect(quote.lineFor(1)!.lineTotal, 24.0);
    });

    test('nevazeci promo kod stize kao ApiException sa razlogom sa servera', () async {
      handler = (_) async => jsonResponse({'message': "Promo kod 'XYZ' ne postoji."}, 400);

      await expectLater(
        OrderService(api()).quote(request),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', "Promo kod 'XYZ' ne postoji.")),
      );
    });

    test('create vraca narudzbu sa statusom, placanjem i dozvoljenim prelazima', () async {
      handler = (_) async => jsonResponse(orderJson(), 201);

      final order = await OrderService(api()).create(request);

      expect(requests.single.url.path, '/api/orders');
      expect(order.number, 'ORD-20261018-0042');
      expect(order.status, OrderStatus.pending);
      expect(order.type, OrderType.dineIn);
      expect(order.tableNumber, 7);
      expect(order.paymentStatus, isNull);
      expect(order.items.single.note, 'Bez luka');
      expect(order.isCancellable, isTrue);
      expect(order.canPayByCard, isTrue);
    });

    test('vremena bez oznake zone se citaju kao UTC', () async {
      handler = (_) async => jsonResponse(orderJson(confirmedAt: '2026-10-18T10:05:00'));

      final order = await OrderService(api()).byId(42);

      expect(order.createdAt, DateTime.utc(2026, 10, 18, 10, 4, 0, 123));
      expect(order.confirmedAt!.isUtc, isTrue);
      expect(order.reachedAt(OrderStatus.confirmed), DateTime.utc(2026, 10, 18, 10, 5));
      expect(order.reachedAt(OrderStatus.ready), isNull);
    });

    test('kartica se ne nudi za placenu i otkazanu narudzbu, a nakon odbijene kartice se nudi ponovo', () async {
      OrderService service(Map<String, dynamic> json) {
        handler = (_) async => jsonResponse(json);
        return OrderService(api());
      }

      expect((await service(orderJson(isPaid: true, paymentStatus: 1)).byId(1)).canPayByCard, isFalse);
      expect((await service(orderJson(status: 6, allowedTransitions: const [])).byId(1)).canPayByCard, isFalse);
      final failed = await service(orderJson(paymentStatus: 2)).byId(1);
      expect(failed.paymentStatus, PaymentStatus.failed);
      expect(failed.canPayByCard, isTrue);
    });

    test('cancel salje status Otkazana', () async {
      handler = (_) async =>
          jsonResponse(orderJson(status: 6, allowedTransitions: const [], cancelledAt: '2026-10-18T10:06:00'));

      final order = await OrderService(api()).cancel(42);

      expect((requests.single.method, requests.single.url.path), ('POST', '/api/orders/42/status'));
      expect(jsonDecode(requests.single.body), {'status': 6});
      expect(order.status, OrderStatus.cancelled);
      expect(order.isCancellable, isFalse);
    });
  });

  group('TableService i PaymentService', () {
    test('byCode kodira kod u putanji i vraca sto sa zonom', () async {
      handler = (_) async => jsonResponse(tableJson());

      final table = await TableService(api()).byCode(' QR-TERASA-07 ');

      expect(requests.single.url.path, '/api/tables/by-code/QR-TERASA-07');
      expect(table.label, 'Sto 7 · Terasa');
    });

    test('createIntent salje samo id narudzbe, bez iznosa', () async {
      handler = (_) async =>
          jsonResponse({'paymentId': 3, 'clientSecret': 'pi_1_secret_x', 'amount': 20.89, 'currency': 'bam'});

      final intent = await PaymentService(api()).createIntent(42);

      expect(jsonDecode(requests.single.body), {'orderId': 42});
      expect(intent.clientSecret, 'pi_1_secret_x');
      expect(intent.amount, 20.89);
    });
  });
}
