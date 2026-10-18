import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/lookup_option.dart';
import 'package:sofra_mobile/models/menu_filter.dart';
import 'package:sofra_mobile/models/order_status.dart';
import 'package:sofra_mobile/models/review.dart';
import 'package:sofra_mobile/screens/menu/widgets/add_to_cart_bar.dart';
import 'package:sofra_mobile/screens/menu/widgets/menu_filter_dialog.dart';
import 'package:sofra_mobile/screens/menu/widgets/review_tile.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/utils/formatting.dart';
import 'package:sofra_mobile/utils/image_url.dart';
import 'package:sofra_mobile/widgets/menu_item_card.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

  group('MenuFilter', () {
    test('toQuery salje samo ono sto je odabrano, a sortiranje uvijek', () {
      final query = const MenuFilter()
          .withSearch('cev')
          .withCategory(5)
          .withDetails(onlyAvailable: true, maxPrice: 15, allergenId: 2)
          .withSort(MenuSort.priceDesc)
          .toQuery();

      expect(query['search'], 'cev');
      expect(query['categoryId'], 5);
      expect(query['isAvailable'], true);
      expect(query['maxPrice'], 15);
      expect(query['minPrice'], isNull);
      expect(query['allergenId'], 2);
      expect(query['sortBy'], 'price');
      expect(query['sortDesc'], true);
      expect(const MenuFilter().toQuery().containsKey('isAvailable'), isFalse);
    });

    test('aktivni filteri se broje, a uklanjanje jednog ne dira ostale', () {
      final filter = const MenuFilter().withDetails(onlyAvailable: true, minPrice: 5, maxPrice: 15, allergenId: 2);
      expect(filter.activeFilterCount, 4);

      final withoutMax = filter.withoutMaxPrice();
      expect(withoutMax.maxPrice, isNull);
      expect([withoutMax.onlyAvailable, withoutMax.minPrice, withoutMax.allergenId], [true, 5, 2]);

      expect(filter.withCategory(3).withCategory(null).categoryId, isNull);
      expect(filter.withCategory(3).activeFilterCount, 4, reason: 'kategorija nije napredni filter');
    });
  });

  group('servisi', () {
    ApiClient apiWith(http.Response Function(http.Request) handler) =>
        ApiClient(tokenStore: newTokenStore(), client: MockClient((request) async => handler(request)));

    test('MenuService.items prosljedjuje filter i stranicu serveru', () async {
      late Uri uri;
      final service = MenuService(
        apiWith((request) {
          uri = request.url;
          return jsonResponse(pagedJson([menuItemJson()], totalCount: 24, pageSize: 10));
        }),
      );

      final result = await service.items(const MenuFilter(categoryId: 5, sort: MenuSort.ratingDesc), 2, 10);

      expect(uri.path, '/api/menu-items');
      expect(uri.queryParameters, containsPair('categoryId', '5'));
      expect(uri.queryParameters, containsPair('sortBy', 'rating'));
      expect(uri.queryParameters, containsPair('sortDesc', 'true'));
      expect(uri.queryParameters, containsPair('page', '2'));
      expect(uri.queryParameters, containsPair('pageSize', '10'));
      expect(result.totalCount, 24);
      expect(result.items.single.allergens.single.name, 'Gluten');
    });

    test('kategorije se traze samo aktivne i redaju po SortOrder', () async {
      late Uri uri;
      final service = MenuService(
        apiWith((request) {
          uri = request.url;
          return jsonResponse(
            pagedJson([
              {'id': 2, 'name': 'Salate', 'sortOrder': 3},
              {'id': 1, 'name': 'Predjela', 'sortOrder': 1},
            ]),
          );
        }),
      );

      final categories = await service.categories();

      expect(uri.queryParameters, containsPair('isActive', 'true'));
      expect(categories.map((c) => c.name), ['Predjela', 'Salate']);
    });

    test('OrderService.inProgress trazi od servera tacno statuse u toku', () async {
      late Uri uri;
      final service = OrderService(
        apiWith((request) {
          uri = request.url;
          return jsonResponse(
            pagedJson([
              {
                'id': 1,
                'number': 'ORD-1',
                'status': 2,
                'total': 20.5,
                'itemCount': 2,
                'createdAt': '2026-10-18T10:00:00Z',
              },
            ]),
          );
        }),
      );

      final orders = await service.inProgress();

      expect(uri.path, '/api/orders');
      // Pending..Delivered (0-4); Completed (5) i Cancelled (6) nisu u toku.
      expect(uri.queryParametersAll['status'], ['0', '1', '2', '3', '4']);
      expect(orders.single.status, OrderStatus.inPreparation);
    });
  });

  group('pomocne funkcije', () {
    test('relativna putanja slike se spaja s baznim URL-om, a apsolutna ostaje', () {
      expect(resolveImageUrl('/images/seed/menu/x.png'), '${ApiClient.baseUrl}/images/seed/menu/x.png');
      expect(resolveImageUrl('images/x.png'), '${ApiClient.baseUrl}/images/x.png');
      expect(resolveImageUrl('https://cdn.example.com/x.png'), 'https://cdn.example.com/x.png');
      expect(resolveImageUrl(null), isNull);
      expect(resolveImageUrl(''), isNull);
    });

    test('bosanski oblik imenice uz broj', () {
      String forms(int n) => pluralize(n, one: 'jelo', few: 'jela', many: 'jela');
      expect([1, 21, 101].map(forms), everyElement('jelo'));
      expect([2, 4, 5, 11, 12, 14, 24, 111].map(forms), everyElement('jela'));

      String reviews(int n) => pluralize(n, one: 'recenzija', few: 'recenzije', many: 'recenzija');
      expect([1, 2, 4, 5, 11, 12, 21, 24, 111].map(reviews), [
        'recenzija',
        'recenzije',
        'recenzije',
        'recenzija',
        'recenzija',
        'recenzija',
        'recenzija',
        'recenzije',
        'recenzija',
      ]);
    });

    test('novac i ocjena imaju zarez kao decimalni separator', () {
      expect(formatMoney(12), '12,00 KM');
      expect(formatMoney(1234.5), '1.234,50 KM');
      expect(formatRating(4.8), '4,8');
    });
  });

  group('widgeti', () {
    testWidgets('kartica jela prikazuje naziv, cijenu, ocjenu i oznaku kategorije', (tester) async {
      await tester.pumpWidget(host(MenuItemCard(item: testMenuItem(), onTap: () {})));

      expect(find.text('Ćevapi u somunu'), findsOneWidget);
      expect(find.text('12,00 KM'), findsOneWidget);
      expect(find.text('4,8'), findsOneWidget);
      expect(find.text('Roštilj'), findsOneWidget);
      expect(find.text('Nedostupno'), findsNothing);
    });

    testWidgets('nedostupno jelo je oznaceno, a jelo bez recenzija nema lazan prosjek', (tester) async {
      await tester.pumpWidget(host(MenuItemCard(item: testMenuItem(isAvailable: false, avgRating: null), onTap: () {})));

      expect(find.text('Nedostupno'), findsOneWidget);
      expect(find.text('Nema ocjena'), findsOneWidget);
    });

    testWidgets('recenzija prikazuje odgovor menadzera samo kad postoji', (tester) async {
      Review review({String? reply}) => Review.fromJson({
        'id': 1,
        'userName': 'Amina Hodžić',
        'rating': 5,
        'comment': 'Odlično!',
        'reply': reply,
        'repliedAt': reply == null ? null : '2026-10-10T10:00:00Z',
        'createdAt': '2026-10-09T10:00:00Z',
      });

      await tester.pumpWidget(host(ReviewTile(review: review())));
      expect(find.text('Odlično!'), findsOneWidget);
      expect(find.text('Odgovor restorana'), findsNothing);

      await tester.pumpWidget(host(ReviewTile(review: review(reply: 'Hvala na povjerenju.'))));
      expect(find.text('Odgovor restorana'), findsOneWidget);
      expect(find.text('Hvala na povjerenju.'), findsOneWidget);
    });

    testWidgets('dugme "Dodaj u korpu" je onemoguceno i objasnjava zasto', (tester) async {
      await tester.pumpWidget(host(AddToCartBar(item: testMenuItem())));
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
      expect(find.text('Dodaj u korpu · 12,00 KM'), findsOneWidget);

      await tester.pumpWidget(host(AddToCartBar(item: testMenuItem(isAvailable: false))));
      expect(find.text('Jelo trenutno nije dostupno.'), findsOneWidget);
    });
  });

  group('dijalog filtera', () {
    /// Otvara dijalog; rezultat zatvaranja se upisuje u `result.value`.
    Future<ValueNotifier<MenuFilter?>> open(WidgetTester tester, {MenuFilter filter = const MenuFilter()}) async {
      final result = ValueNotifier<MenuFilter?>(null);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result.value = await showMenuFilterDialog(
                  context,
                  filter: filter,
                  allergens: const [LookupOption(id: 1, name: 'Gluten')],
                  dietaryTags: const [LookupOption(id: 3, name: 'Vegetarijansko')],
                ),
                child: const Text('Otvori'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Otvori'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('cijena "do" manja od "od" daje gresku ispod polja i ne zatvara dijalog', (tester) async {
      await open(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Od'), '20');
      await tester.enterText(find.widgetWithText(TextFormField, 'Do'), '10');

      await tester.tap(find.text('Primijeni'));
      await tester.pumpAndSettle();

      expect(find.text('Najveća cijena ne može biti manja od najmanje.'), findsOneWidget);
      expect(find.text('Filteri'), findsOneWidget);
    });

    testWidgets('vrijednosti se vracaju u filteru; zarez je decimalni separator', (tester) async {
      final result = await open(tester);

      await tester.tap(find.byType(Switch));
      await tester.enterText(find.widgetWithText(TextFormField, 'Do'), '15,50');
      await tester.tap(find.byType(DropdownButtonFormField<int?>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gluten').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Primijeni'));
      await tester.pumpAndSettle();

      expect(result.value?.onlyAvailable, isTrue);
      expect(result.value?.maxPrice, 15.5);
      expect(result.value?.allergenId, 1);
      expect(result.value?.dietaryTagId, isNull);
    });

    testWidgets('"Ponisti filtere" brise napredne uslove, a pretraga i sortiranje ostaju', (tester) async {
      final result = await open(
        tester,
        filter: const MenuFilter(search: 'cev', onlyAvailable: true, minPrice: 5, sort: MenuSort.priceAsc),
      );

      await tester.tap(find.text('Poništi filtere'));
      await tester.pumpAndSettle();

      expect(result.value?.activeFilterCount, 0);
      expect(result.value?.search, 'cev');
      expect(result.value?.sort, MenuSort.priceAsc);
    });
  });
}
