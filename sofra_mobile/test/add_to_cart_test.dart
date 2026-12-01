import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofra_mobile/models/order_type.dart';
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
import 'package:sofra_mobile/widgets/menu_item_card.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CartProvider cart;
  late ApiClient api;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        if (request.url.path == '/api/orders/quote') return jsonResponse(quoteJson());
        if (request.url.path.endsWith('/pairs')) return jsonResponse([]);
        return jsonResponse(pagedJson([]));
      }),
    );
    cart = CartProvider(orders: OrderService(api), menu: MenuService(api), storage: CartStorage());
    await cart.bindUser(7);
    await cart.setType(OrderType.takeaway);
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider(create: (_) => FavoritesProvider(FavoriteService(api), RecordingInteractions())),
          Provider(create: (_) => ReviewService(api)),
          Provider(create: (_) => RecommendationService(api)),
          Provider<InteractionService>.value(value: RecordingInteractions()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('detalji jela', () {
    testWidgets('kolicina i napomena idu u korpu, a polja se vracaju na pocetno stanje', (tester) async {
      await pump(tester, MenuItemDetailScreen(item: testMenuItem()));

      await tester.tap(find.byTooltip('Povećaj količinu'));
      await tester.tap(find.byTooltip('Povećaj količinu'));
      await tester.pump();
      await tester.enterText(find.widgetWithText(TextField, 'Napomena za ovo jelo (opcionalno)'), 'Bez luka');
      await tester.tap(find.text('Dodaj u korpu'));
      await tester.pumpAndSettle();

      expect(cart.lines.single.quantity, 3);
      expect(cart.lines.single.note, 'Bez luka');
      expect(find.text('Ćevapi u somunu je dodano u korpu.'), findsOneWidget);
      expect(find.text('Bez luka'), findsNothing, reason: 'napomena se brise nakon dodavanja');
    });

    testWidgets('nedostupno jelo nema dugme, a razlog pise u traci', (tester) async {
      await pump(tester, MenuItemDetailScreen(item: testMenuItem(isAvailable: false)));

      expect(find.text('Dodaj u korpu'), findsNothing);
      expect(find.text('Ovo jelo trenutno nije dostupno za narudžbu.'), findsOneWidget);
    });
  });

  group('kartica u meniju', () {
    testWidgets('plus otvara izbor kolicine i napomene, a "Dodaj u korpu" ubacuje stavku', (tester) async {
      await pump(
        tester,
        Scaffold(
          body: MenuItemCard(item: testMenuItem(), onTap: () {}),
        ),
      );

      await tester.tap(find.byTooltip('Dodaj u korpu'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Povećaj količinu'));
      await tester.enterText(find.widgetWithText(TextField, 'Napomena za ovo jelo (opcionalno)'), 'Bez soli');
      await tester.tap(find.widgetWithText(FilledButton, 'Dodaj u korpu'));
      await tester.pumpAndSettle();

      expect((cart.lines.single.quantity, cart.lines.single.note), (2, 'Bez soli'));
      expect(find.text('Ćevapi u somunu je dodano u korpu.'), findsOneWidget);
    });

    testWidgets('nedostupno jelo nema plus', (tester) async {
      await pump(
        tester,
        Scaffold(
          body: MenuItemCard(item: testMenuItem(isAvailable: false), onTap: () {}),
        ),
      );

      expect(find.byTooltip('Dodaj u korpu'), findsNothing);
    });
  });
}
