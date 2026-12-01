import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/recommendation.dart';
import 'package:sofra_mobile/screens/home/widgets/popular_tile.dart';
import 'package:sofra_mobile/screens/home/widgets/recommended_card.dart';
import 'package:sofra_mobile/screens/menu/menu_item_detail_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/interaction_service.dart';
import 'package:sofra_mobile/services/recommendation_service.dart';
import 'package:sofra_mobile/services/review_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/providers/favorites_provider.dart';
import 'package:sofra_mobile/services/favorite_service.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Uri> requested;
  late ApiClient api;

  setUp(() {
    requested = [];
    api = ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        requested.add(request.url);
        if (request.url.path.endsWith('/pairs')) {
          return jsonResponse([
            {
              'item': menuItemJson(id: 2, name: 'Baklava'),
              'pairCount': 6,
              'strength': 0.2,
              'relevance': 0.1,
              'reason': 'Gosti često uzimaju i Baklava',
            },
          ]);
        }
        return jsonResponse(pagedJson([]));
      }),
    );
  });

  group('RecommendationService', () {
    test('forYou trazi prvu stranicu i cita razlog i hladni start', () async {
      final service = RecommendationService(
        ApiClient(
          tokenStore: newTokenStore(),
          client: MockClient(
            (request) async => jsonResponse(
              pagedJson([
                {
                  'item': menuItemJson(),
                  'reason': 'Jer ste naručivali slična jela',
                  'reasonType': 7,
                  'score': 0.7,
                  'isColdStart': false,
                },
              ]),
            ),
          ),
        ),
      );

      final result = await service.forYou(count: 6);

      expect(result.single.reason, 'Jer ste naručivali slična jela');
      expect(result.single.isColdStart, isFalse);
      expect(result.single.item.name, 'Ćevapi u somunu');
    });

    test('pairs cita jelo i broj zajednickih narudzbi', () async {
      final pairs = await RecommendationService(api).pairs(1);

      expect(requested.single.path, '/api/menu-items/1/pairs');
      expect((pairs.single.item.name, pairs.single.pairCount), ('Baklava', 6));
    });
  });

  group('kartice', () {
    testWidgets('kartica preporuke prikazuje razlog ispod naziva i javlja da je prikazana', (tester) async {
      var shown = 0;
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: RecommendedCard(
              recommendation: Recommendation(item: testMenuItem(), reason: 'Popularno kod gostiju', isColdStart: true),
              onShown: () => shown++,
              onTap: () => tapped++,
            ),
          ),
        ),
      );

      expect(find.text('Popularno kod gostiju'), findsOneWidget);
      expect(shown, 1);

      await tester.tap(find.text('Ćevapi u somunu'));
      expect(tapped, 1);
    });

    testWidgets('popularno ove sedmice prikazuje mjesto i broj narudzbi', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PopularTile(
              popular: PopularItem(item: testMenuItem(), orders: 5, rank: 1),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('1'), findsOneWidget);
      expect(find.text('5 narudžbi ove sedmice'), findsOneWidget);
    });
  });

  group('detalji jela', () {
    Future<void> pump(WidgetTester tester, {String? reason}) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => FavoritesProvider(FavoriteService(api), RecordingInteractions())),
            Provider(create: (_) => ReviewService(api)),
            Provider(create: (_) => RecommendationService(api)),
            Provider<InteractionService>.value(value: RecordingInteractions()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: MenuItemDetailScreen(item: testMenuItem(), recommendationReason: reason),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('prikazuje "Često se naručuje uz" i razlog preporuke kad dolazi iz preporuka', (tester) async {
      await pump(tester, reason: 'Visoko ocijenjeno – gosti ga ocjenjuju s 4,0 ★');

      expect(find.text('Često se naručuje uz'), findsOneWidget);
      expect(find.text('Baklava'), findsOneWidget);
      expect(find.text('Zajedno u 6 narudžbi'), findsOneWidget);
      expect(find.text('Visoko ocijenjeno – gosti ga ocjenjuju s 4,0 ★'), findsOneWidget);
    });

    testWidgets('bez razloga nema bannera preporuke', (tester) async {
      await pump(tester);

      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
    });
  });
}
