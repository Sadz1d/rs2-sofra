import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/providers/favorites_provider.dart';
import 'package:sofra_mobile/screens/favorites/favorites_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/favorite_service.dart';
import 'package:sofra_mobile/widgets/menu_item_card.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;

  Future<void> open(WidgetTester tester, http.Response Function(http.Request) handler) async {
    requests = [];
    final service = FavoriteService(
      ApiClient(
        tokenStore: newTokenStore(),
        client: MockClient((request) async {
          requests.add(request);
          return handler(request);
        }),
      ),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<FavoriteService>.value(value: service),
          ChangeNotifierProvider(create: (_) => FavoritesProvider(service, RecordingInteractions())),
        ],
        child: const MaterialApp(home: FavoritesScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('prikazuje omiljena jela sa srcem i brojem jela', (tester) async {
    await open(
      tester,
      (_) => jsonResponse(
        pagedJson([menuItemJson(isFavorite: true), menuItemJson(id: 2, name: 'Tufahija', isFavorite: true)]),
      ),
    );

    expect(find.byType(MenuItemCard), findsNWidgets(2));
    expect(find.text('Tufahija'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    expect(find.text('2 jela'), findsOneWidget);
    expect(requests.single.url.path, '/api/favorites');
  });

  testWidgets('bez omiljenih jela prikazuje uputu sta uraditi', (tester) async {
    await open(tester, (_) => jsonResponse(pagedJson([])));

    expect(find.textContaining('Dodirnite srce'), findsOneWidget);
    expect(find.byType(MenuItemCard), findsNothing);
  });

  testWidgets('greska servera se prikazuje s ponovnim pokusajem', (tester) async {
    var fail = true;
    await open(
      tester,
      (_) => fail
          ? jsonResponse({'message': 'Server je zauzet.'}, 500)
          : jsonResponse(pagedJson([menuItemJson(isFavorite: true)])),
    );

    expect(find.text('Server je zauzet.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();

    expect(find.byType(MenuItemCard), findsOneWidget);
  });

  testWidgets('pretraga se salje serveru, a prazan rezultat ima svoju poruku', (tester) async {
    await open(tester, (request) {
      final search = request.url.queryParameters['search'];
      return jsonResponse(pagedJson(search == null ? [menuItemJson(isFavorite: true)] : []));
    });

    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(requests.last.url.queryParameters['search'], 'pizza');
    expect(find.text('Nijedno omiljeno jelo ne odgovara pretrazi.'), findsOneWidget);
  });
}
