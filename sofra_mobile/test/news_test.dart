import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/news_item.dart';
import 'package:sofra_mobile/providers/notification_provider.dart';
import 'package:sofra_mobile/screens/news/news_card.dart';
import 'package:sofra_mobile/screens/news/news_detail_screen.dart';
import 'package:sofra_mobile/screens/news/news_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/news_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

Map<String, dynamic> newsJson({int id = 1, String title = 'Novi jesenji meni', DateTime? publishAt}) => {
  'id': id,
  'title': title,
  'text': 'Bundeva, vrganji i domaća tjestenina - probajte osam novih jela.',
  'imageUrl': null,
  'publishAt': (publishAt ?? DateTime.now().toUtc().subtract(const Duration(days: 1))).toIso8601String(),
  'expiresAt': null,
  'isPublished': true,
  'sendPush': false,
  'createdById': 1,
  'createdByName': 'Admin',
};

void main() {
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late List<RouteSettings> pushed;

  NewsService service() => NewsService(
    ApiClient(
      tokenStore: newTokenStore(),
      client: MockClient((request) async {
        requests.add(request);
        final handler = routes['${request.method} ${request.url.path}'];
        return handler != null ? handler(request) : jsonResponse({'message': 'Nepoznata ruta.'}, 404);
      }),
    ),
  );

  setUp(() {
    requests = [];
    pushed = [];
    routes = {};
  });

  Future<void> host(WidgetTester tester, Widget screen) => tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<NewsService>.value(value: service()),
        // Zvono u zaglavlju cita brojac neprocitanih; ovdje je prazan.
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(
            apiClient: ApiClient(tokenStore: newTokenStore()),
            signalRService: FakeSignalRService(),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: screen,
        onGenerateRoute: (settings) {
          pushed.add(settings);
          return MaterialPageRoute<void>(builder: (_) => const Scaffold(), settings: settings);
        },
      ),
    ),
  );

  test('lista salje pretragu samo kad je unesena, a oznaka Novo vrijedi sedam dana', () async {
    routes['GET /api/news'] = (_) => jsonResponse(pagedJson([newsJson()]));

    await service().list(1, 20);
    await service().list(2, 20, search: 'meni');

    expect(requests[0].url.queryParameters.containsKey('search'), isFalse);
    expect(requests[1].url.queryParameters, containsPair('search', 'meni'));
    expect(requests[1].url.queryParameters, containsPair('page', '2'));

    final now = DateTime(2026, 12, 1, 12);
    final fresh = NewsItem.fromJson(newsJson(publishAt: DateTime.utc(2026, 11, 28)));
    final old = NewsItem.fromJson(newsJson(publishAt: DateTime.utc(2026, 11, 20)));
    expect(fresh.isNew(now: now), isTrue);
    expect(old.isNew(now: now), isFalse);
  });

  testWidgets('kartica pokazuje Novo samo za svježu obavijest i dodirom se otvara', (tester) async {
    var opened = 0;
    Widget card(NewsItem item) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: NewsCard(item: item, onTap: () => opened++),
      ),
    );

    await tester.pumpWidget(card(NewsItem.fromJson(newsJson())));
    expect(find.text('Novo'), findsOneWidget);
    await tester.tap(find.text('Novi jesenji meni'));
    expect(opened, 1);

    await tester.pumpWidget(card(NewsItem.fromJson(newsJson(publishAt: DateTime.utc(2026, 1, 5)))));
    expect(find.text('Novo'), findsNothing);
    expect(find.text('Pročitaj više'), findsOneWidget);
  });

  testWidgets('ekran obavijesti: lista, pretraga šalje upit serveru, dodir vodi na detalj', (tester) async {
    routes['GET /api/news'] = (request) => jsonResponse(
      pagedJson(request.url.queryParameters['search'] == 'koncert' ? [newsJson(id: 2, title: 'Koncert petkom')] : [newsJson()]),
    );

    await host(tester, const NewsScreen());
    await tester.pumpAndSettle();
    expect(find.text('Novi jesenji meni'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'koncert');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Koncert petkom'), findsOneWidget);
    expect(find.text('Novi jesenji meni'), findsNothing);

    await tester.tap(find.text('Koncert petkom'));
    await tester.pumpAndSettle();
    expect(pushed.last.name, '/news-detail');
    expect((pushed.last.arguments as NewsItem).id, 2);
  });

  testWidgets('prazno stanje i detalj obavijesti', (tester) async {
    routes['GET /api/news'] = (_) => jsonResponse(pagedJson([]));
    await host(tester, const NewsScreen());
    await tester.pumpAndSettle();
    expect(find.text('Trenutno nema obavijesti.'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: NewsDetailScreen(item: NewsItem.fromJson(newsJson()))),
    );
    expect(find.text('Novi jesenji meni'), findsOneWidget);
    expect(find.textContaining('Bundeva, vrganji'), findsOneWidget);
  });
}
