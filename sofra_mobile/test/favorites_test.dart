import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/providers/favorites_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/favorite_service.dart';
import 'package:sofra_mobile/widgets/favorite_button.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;

  FavoriteService service() => FavoriteService(
    ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    ),
  );

  setUp(() {
    requests = [];
    handler = (_) async => http.Response('', 204);
  });

  group('FavoriteService', () {
    test('list salje stranicu i pretragu, a add/remove idu na putanju jela', () async {
      handler = (_) async => jsonResponse(pagedJson([menuItemJson(isFavorite: true)], pageSize: 10));
      final favorites = service();

      final page = await favorites.list(2, 10, search: 'cev');
      await favorites.add(7);
      await favorites.remove(7);

      expect(requests[0].url.path, '/api/favorites');
      expect(requests[0].url.queryParameters, {'page': '2', 'pageSize': '10', 'search': 'cev'});
      expect(page.items.single.isFavorite, isTrue);
      expect((requests[1].method, requests[1].url.path), ('POST', '/api/favorites/7'));
      expect((requests[2].method, requests[2].url.path), ('DELETE', '/api/favorites/7'));
    });
  });

  group('FavoritesProvider', () {
    test('srce se mijenja odmah, prije odgovora servera, i ostaje ako server prihvati', () async {
      final reply = Completer<http.Response>();
      handler = (_) => reply.future;
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem();

      final result = favorites.toggle(item);
      expect(favorites.isFavorite(item), isTrue, reason: 'optimisticno, server jos nije odgovorio');

      reply.complete(http.Response('', 204));
      expect(await result, isNull);
      expect(favorites.isFavorite(item), isTrue);
      expect((requests.single.method, requests.single.url.path), ('POST', '/api/favorites/1'));
    });

    test('ako server odbije, srce se vraca i vraca se poruka sa serverovim razlogom', () async {
      handler = (_) async => jsonResponse({'message': 'Jelo ne postoji.'}, 404);
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem();

      final error = await favorites.toggle(item);

      expect(favorites.isFavorite(item), isFalse);
      expect(error, allOf(contains('Ćevapi u somunu'), contains('Jelo ne postoji.')));
    });

    test('jelo koje je vec omiljeno se uklanja, a greska vraca srce na puno', () async {
      handler = (_) async => http.Response('', 500);
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem(isFavorite: true);

      expect(await favorites.toggle(item), isNotNull);

      expect(requests.single.method, 'DELETE');
      expect(favorites.isFavorite(item), isTrue);
    });

    test('dodir dok je zahtjev za isto jelo u toku se ignorise', () async {
      final reply = Completer<http.Response>();
      handler = (_) => reply.future;
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem();

      final first = favorites.toggle(item);
      expect(await favorites.toggle(item), isNull);
      reply.complete(http.Response('', 204));
      await first;

      expect(requests, hasLength(1));
      expect(favorites.isFavorite(item), isTrue);
    });

    test('reset brise stanja prethodnog gosta', () async {
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem();
      await favorites.toggle(item);

      favorites.reset();

      expect(favorites.isFavorite(item), isFalse);
    });
  });

  group('FavoriteButton', () {
    Widget host(FavoritesProvider favorites, Widget child) => ChangeNotifierProvider.value(
      value: favorites,
      child: MaterialApp(home: Scaffold(body: Center(child: child))),
    );

    testWidgets('dodir odmah mijenja srce i tooltip', (tester) async {
      final reply = Completer<http.Response>();
      handler = (_) => reply.future;
      final item = testMenuItem();
      await tester.pumpWidget(host(FavoritesProvider(service(), RecordingInteractions()), FavoriteButton(item: item)));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.byTooltip('Dodaj u omiljena'), findsOneWidget);

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byTooltip('Ukloni iz omiljenih'), findsOneWidget);

      reply.complete(http.Response('', 204));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('kad server odbije, srce se vraca i prikazuje se poruka', (tester) async {
      handler = (_) async => jsonResponse({'message': 'Jelo ne postoji.'}, 404);
      await tester.pumpWidget(host(FavoritesProvider(service(), RecordingInteractions()), FavoriteButton(item: testMenuItem())));

      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.textContaining('Jelo ne postoji.'), findsOneWidget);
    });

    testWidgets('dva ekrana s istim jelom dijele stanje srca', (tester) async {
      final favorites = FavoritesProvider(service(), RecordingInteractions());
      final item = testMenuItem();
      await tester.pumpWidget(
        host(favorites, Column(children: [FavoriteButton(item: item), FavoriteButton(item: item, size: 32)])),
      );

      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    });
  });
}
