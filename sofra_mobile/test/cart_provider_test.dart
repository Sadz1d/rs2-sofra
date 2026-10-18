import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofra_mobile/models/dining_table.dart';
import 'package:sofra_mobile/models/menu_item.dart';
import 'package:sofra_mobile/models/order_type.dart';
import 'package:sofra_mobile/providers/cart_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/cart_storage.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> quoteRequests;
  late Future<http.Response> Function(http.Request request) onQuote;
  late Map<int, Future<http.Response> Function()> menuItems;

  CartProvider newCart() {
    final api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) {
        final path = request.url.path;
        if (path == '/api/orders/quote') {
          quoteRequests.add(request);
          return onQuote(request);
        }
        final id = int.tryParse(path.split('/').last);
        final reply = menuItems[id];
        return reply != null ? reply() : Future.value(jsonResponse({'message': 'Jelo ne postoji.'}, 404));
      }),
    );
    return CartProvider(orders: OrderService(api), menu: MenuService(api), storage: CartStorage());
  }

  Map<String, dynamic> lastQuoteBody() => jsonDecode(quoteRequests.last.body) as Map<String, dynamic>;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    quoteRequests = [];
    onQuote = (_) async => jsonResponse(quoteJson());
    menuItems = {};
  });

  final cevapi = testMenuItem();

  group('stavke', () {
    test('isto jelo s istom napomenom se spaja, a s drugom napomenom je zasebna stavka', () async {
      final cart = newCart();
      await cart.bindUser(7);

      await cart.add(cevapi, quantity: 2, note: ' Bez luka ');
      await cart.add(cevapi, note: 'Bez luka');
      await cart.add(cevapi);

      expect(cart.lines.map((l) => (l.quantity, l.note)), [(3, 'Bez luka'), (1, null)]);
      expect(cart.itemCount, 4);
    });

    test('rekapitulacija se trazi uz svaku promjenu i ne sadrzi cijene', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.setType(OrderType.takeaway);

      await cart.add(cevapi, quantity: 2);
      await cart.setQuantity(cart.lines.single, 3);

      expect(quoteRequests, hasLength(2));
      expect(lastQuoteBody()['items'], [
        {'menuItemId': 1, 'quantity': 3, 'note': null},
      ]);
      expect(quoteRequests.last.body, isNot(contains('price')));
      expect(cart.quote!.total, 28.08);
    });

    test('kolicina 0 uklanja stavku, a prazna korpa nema rekapitulaciju', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);

      await cart.setQuantity(cart.lines.single, 0);

      expect(cart.isEmpty, isTrue);
      expect(cart.quote, isNull);
      expect(cart.checkoutBlocker, 'Korpa je prazna.');
    });

    test('nedostupno jelo se ne moze dodati', () async {
      final cart = newCart();
      await cart.bindUser(7);

      await cart.add(testMenuItem(isAvailable: false));

      expect(cart.isEmpty, isTrue);
    });
  });

  group('cuvanje', () {
    test('korpa prezivljava restart: stavke, tip, sto i napomena se vracaju', () async {
      final first = newCart();
      await first.bindUser(7);
      await first.add(cevapi, quantity: 2, note: 'Bez luka');
      await first.setTable(DiningTable.fromJson(tableJson()));
      first.setNote('Bez soli');
      await pumpEventQueue();

      final second = newCart();
      await second.bindUser(7);

      expect(second.lines.single.quantity, 2);
      expect(second.lines.single.note, 'Bez luka');
      expect(second.table!.label, 'Sto 7 · Terasa');
      expect(second.note, 'Bez soli');
    });

    test('korpa je vezana za gosta: drugi gost na istom uredjaju je ne vidi, odjava prazni memoriju', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      await pumpEventQueue();

      await cart.bindUser(null);
      expect(cart.isEmpty, isTrue);
      await cart.bindUser(8);
      expect(cart.isEmpty, isTrue);
      await cart.bindUser(7);
      expect(cart.lines, hasLength(1));
    });
  });

  group('provjera pri otvaranju', () {
    test('promijenjena cijena se pokaze, a stavka dobija novu cijenu', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      menuItems[1] = () async => jsonResponse({...menuItemJson(), 'price': 13.5});

      await cart.refresh();

      final issue = cart.issues[1] as PriceChangedIssue;
      expect((issue.from, issue.to), (12.0, 13.5));
      expect(cart.lines.single.unitPrice, 13.5);
      expect(cart.hasBlockingIssues, isFalse);
    });

    test('nedostupno i uklonjeno jelo blokiraju nastavak i izuzimaju se iz rekapitulacije', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.setType(OrderType.takeaway);
      await cart.add(cevapi);
      await cart.add(MenuItem.fromJson(menuItemJson(id: 2, name: 'Ajvar')));
      menuItems[1] = () async => jsonResponse(menuItemJson(isAvailable: false));
      // jelo 2 nije u menuItems -> server vraca 404

      await cart.refresh();

      expect(cart.issues[1], isA<UnavailableIssue>());
      expect(cart.issues[2], isA<RemovedIssue>());
      expect(cart.checkoutBlocker, 'Uklonite nedostupna jela iz korpe.');
      expect(quoteRequests, hasLength(2), reason: 'dvije stavke dodane, a nakon provjere nema sta da se racuna');

      await cart.removeUnavailable();

      expect(cart.isEmpty, isTrue);
      expect(cart.issues, isEmpty);
    });

    test('privremena greska mreze pri provjeri ne proglasava jelo nedostupnim', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      menuItems[1] = () async => http.Response('', 500);

      await cart.refresh();

      expect(cart.issues, isEmpty);
      expect(cart.lines, hasLength(1));
    });
  });

  group('promo kod', () {
    test('nevazeci kod vraca razlog sa servera i ne mijenja korpu', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      onQuote = (_) async => jsonResponse({'message': "Promo kod 'XYZ' ne postoji."}, 400);

      final error = await cart.applyPromo('XYZ');

      expect(error, "Promo kod 'XYZ' ne postoji.");
      expect(cart.promoCode, isNull);
    });

    test('vazeci kod se pamti, salje uz sljedece rekapitulacije i prikazuje popust sa servera', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      onQuote = (_) async => jsonResponse(quoteJson(discount: 3.6, total: 24.48, promotionCode: 'ROSTILJ15'));

      expect(await cart.applyPromo(' ROSTILJ15 '), isNull);
      await cart.setQuantity(cart.lines.single, 2);

      expect(cart.promoCode, 'ROSTILJ15');
      expect(lastQuoteBody()['promoCode'], 'ROSTILJ15');
      expect(cart.quote!.discount, 3.6);
    });

    test('kod koji prestane vaziti nakon promjene korpe se uklanja uz razlog, a iznos se racuna bez njega', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.add(cevapi);
      onQuote = (_) async => jsonResponse(quoteJson(discount: 3.6, promotionCode: 'ROSTILJ15'));
      await cart.applyPromo('ROSTILJ15');
      onQuote = (request) async => (jsonDecode(request.body) as Map)['promoCode'] != null
          ? jsonResponse({'message': 'Minimalan iznos narudžbe za promo kod je 20,00 KM.'}, 400)
          : jsonResponse(quoteJson());

      await cart.setQuantity(cart.lines.single, 1);

      expect(cart.promoCode, isNull);
      expect(cart.promoNotice, contains('Minimalan iznos narudžbe'));
      expect(cart.quote!.discount, 0);
      expect(cart.quoteError, isNull);
    });
  });

  group('nastavak na placanje', () {
    test('za stolom traži sto, a rekapitulacija se u međuvremenu računa kao za ponijeti', () async {
      final cart = newCart();
      await cart.bindUser(7);

      await cart.add(cevapi);

      expect(lastQuoteBody()['type'], OrderType.takeaway.value);
      expect(cart.checkoutBlocker, contains('Odaberite sto'));
      expect(cart.buildRequest(), isNull);

      await cart.setTable(DiningTable.fromJson(tableJson()));

      expect(lastQuoteBody()['type'], OrderType.dineIn.value);
      expect(lastQuoteBody()['tableCode'], 'QR-TERASA-07');
      expect(cart.checkoutBlocker, isNull);
      expect(cart.buildRequest()!.tableCode, 'QR-TERASA-07');
    });

    test('za ponijeti ne treba sto i ne salje ga', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.setTable(DiningTable.fromJson(tableJson()));
      await cart.setType(OrderType.takeaway);

      await cart.add(cevapi);

      expect(cart.checkoutBlocker, isNull);
      expect(cart.buildRequest()!.tableCode, isNull);
    });

    test('greska servera pri racunanju iznosa blokira nastavak i moze se ponoviti', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.setType(OrderType.takeaway);
      onQuote = (_) async => http.Response('', 500);

      await cart.add(cevapi);
      expect(cart.quoteError, isNotNull);
      expect(cart.checkoutBlocker, 'Iznos se trenutno ne može izračunati.');

      onQuote = (_) async => jsonResponse(quoteJson());
      await cart.retryQuote();
      expect(cart.quoteError, isNull);
      expect(cart.checkoutBlocker, isNull);
    });

    test('kasniji odgovor ne smije biti pregazen sporijim ranijim', () async {
      final cart = newCart();
      await cart.bindUser(7);
      await cart.setType(OrderType.takeaway);
      final slow = Completer<http.Response>();
      onQuote = (_) => slow.future;
      final first = cart.add(cevapi);
      await pumpEventQueue();

      onQuote = (_) async => jsonResponse(quoteJson(total: 99.0));
      await cart.setQuantity(cart.lines.single, 2);
      slow.complete(jsonResponse(quoteJson(total: 1.0)));
      await first;

      expect(cart.quote!.total, 99.0);
    });
  });
}
