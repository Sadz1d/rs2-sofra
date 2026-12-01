import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_desktop/providers/statistics_provider.dart';
import 'package:sofra_desktop/screens/statistics/widgets/recommendation_cards.dart';
import 'package:sofra_desktop/services/api_client.dart';
import 'package:sofra_desktop/services/token_store.dart';
import 'package:sofra_desktop/theme/app_theme.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient({this.summary, this.items = const []}) : super(tokenStore: TokenStore());

  final Map<String, dynamic>? summary;
  final List<Map<String, dynamic>> items;
  final List<(String, Map<String, dynamic>?)> requests = [];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    requests.add((path, query));
    return switch (path) {
      '/api/statistics/recommendations/summary' => summary ?? _summaryJson(),
      '/api/statistics/recommendations/items' => {
        'items': items,
        'totalCount': items.length,
        'page': 1,
        'pageSize': 10,
      },
      '/api/admin/recommender/status' => {
        'lastComputedAt': '2026-12-01T03:00:12Z',
        'itemsWithStats': 48,
        'pairs': 93,
      },
      '/api/statistics/peak-hours' => [
        {'hour': 13, 'orderCount': 19, 'revenue': 1031.26},
      ],
      '/api/statistics/waiters' => [
        {'waiterId': 3, 'waiterName': 'Emir Delić', 'orderCount': 65, 'revenue': 3749.42, 'averageRating': 4.15, 'reviewCount': 13},
        {'waiterId': 4, 'waiterName': 'Lejla Musić', 'orderCount': 5, 'revenue': 100.0, 'averageRating': null, 'reviewCount': 0},
      ],
      '/api/statistics/average-order-value' => {'average': 0, 'orderCount': 0},
      '/api/statistics/average-rating' => {'average': null, 'reviewCount': 0},
      _ => <dynamic>[],
    };
  }

  final List<String> posts = [];

  @override
  Future<dynamic> post(String path, {Object? body}) async {
    posts.add(path);
    return {'eventId': 'x', 'requestedAt': '2026-12-01T10:00:00Z'};
  }

  Map<String, dynamic>? lastQuery(String path) => requests.lastWhere((r) => r.$1 == path).$2;
}

Map<String, dynamic> _summaryJson({
  int shown = 0,
  int clicked = 0,
  double ctr = 0,
  int ordersTotal = 0,
  int withRecommended = 0,
  double share = 0,
}) => {
  'shown': shown,
  'clicked': clicked,
  'ctr': ctr,
  'ordersTotal': ordersTotal,
  'ordersWithRecommendedItem': withRecommended,
  'orderShare': share,
  'attributionWindowDays': 7,
};

Map<String, dynamic> _itemJson({String name = 'Cappuccino', int shown = 10, int clicked = 2}) => {
  'menuItemId': 1,
  'menuItemName': name,
  'categoryName': 'Pića',
  'imageUrl': null,
  'shown': shown,
  'clicked': clicked,
  'ctr': clicked / shown,
};

void main() {
  const itemsPath = '/api/statistics/recommendations/items';

  group('StatisticsProvider - preporuke', () {
    test('load dovlači sažetak, CTR kroz vrijeme i tabelu jela za isti raspon datuma', () async {
      final api = _FakeApiClient(
        summary: _summaryJson(shown: 100, clicked: 22, ctr: 0.22, ordersTotal: 50, withRecommended: 10, share: 0.2),
        items: [_itemJson()],
      );
      final provider = StatisticsProvider(apiClient: api);

      await provider.load();

      final data = provider.data!;
      expect(data.recommendationSummary.shown, 100);
      expect(data.recommendationSummary.orderShare, 0.2);
      expect(provider.recommendationItems!.items.single.name, 'Cappuccino');

      final summaryQuery = api.lastQuery('/api/statistics/recommendations/summary')!;
      final itemsQuery = api.lastQuery(itemsPath)!;
      expect(summaryQuery['dateFrom'], itemsQuery['dateFrom']);
      expect(itemsQuery, containsPair('sortBy', 'shown'));
      expect(itemsQuery, containsPair('sortDesc', true));
      expect(itemsQuery, containsPair('pageSize', StatisticsProvider.recommendationPageSize));
    });

    test('load dovlači prometne sate i učinak konobara', () async {
      final provider = StatisticsProvider(apiClient: _FakeApiClient());

      await provider.load();

      expect(provider.data!.peakHours.single.hour, 13);
      expect(provider.data!.waiters.first.averageRating, 4.15);
      expect(provider.data!.waiters.last.averageRating, isNull);
    });

    test('filter, sortiranje i pretraga mijenjaju samo tabelu i vraćaju je na prvu stranicu', () async {
      final api = _FakeApiClient(items: [_itemJson()]);
      final provider = StatisticsProvider(apiClient: api);
      await provider.load();
      final before = api.requests.length;

      await provider.setRecommendationPage(3);
      expect(api.lastQuery(itemsPath), containsPair('page', 3));

      await provider.setOnlyWithoutClicks(true);
      expect(api.lastQuery(itemsPath), containsPair('onlyWithoutClicks', true));
      expect(api.lastQuery(itemsPath), containsPair('page', 1));

      await provider.sortRecommendationItems(4, true);
      expect(api.lastQuery(itemsPath), containsPair('sortBy', 'ctr'));
      expect(api.lastQuery(itemsPath), containsPair('sortDesc', false));

      await provider.searchRecommendationItems('  cap ');
      expect(api.lastQuery(itemsPath), containsPair('search', 'cap'));

      expect(api.requests.skip(before).every((r) => r.$1 == itemsPath), isTrue);
    });

    test('requestRecalculation objavljuje zahtjev i osvježava stanje modela', () async {
      final api = _FakeApiClient();
      final provider = StatisticsProvider(apiClient: api);
      await provider.load();

      await provider.requestRecalculation();

      expect(api.posts, ['/api/admin/recommender/recalculate']);
      expect(provider.recalculationRequested, isFalse);
      expect(provider.data!.recommenderStatus.itemsWithStats, 48);
      expect(provider.data!.recommenderStatus.pairs, 93);
    });

    test('kolona koja se ne može sortirati ne šalje zahtjev', () async {
      final api = _FakeApiClient();
      final provider = StatisticsProvider(apiClient: api);
      await provider.load();
      final before = api.requests.length;

      await provider.sortRecommendationItems(1, true);

      expect(api.requests.length, before);
    });
  });

  group('sekcija preporuka', () {
    Widget host(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

    testWidgets('bez podataka u periodu prikazuje prazna stanja umjesto nula i praznih grafova', (tester) async {
      final api = _FakeApiClient();
      final provider = StatisticsProvider(apiClient: api);
      await provider.load();

      await tester.pumpWidget(
        host(
          Column(
            children: [
              RecommendationSummaryCards(summary: provider.data!.recommendationSummary),
              RecommendationCtrChartCard(points: provider.data!.recommendationCtr, granularity: RevenueGranularity.day),
              RecommendationItemsCard(statistics: provider),
            ],
          ),
        ),
      );

      expect(find.text('Nema prikaza u odabranom periodu'), findsOneWidget);
      expect(find.text('Nema narudžbi u odabranom periodu'), findsOneWidget);
      expect(find.text('Nema prikazanih preporuka u odabranom periodu.'), findsOneWidget);
      expect(find.text('Nijedno jelo nije prikazano kao preporuka u odabranom periodu.'), findsOneWidget);
    });

    testWidgets('prikazuje CTR, udio narudžbi i redove tabele s postotkom', (tester) async {
      tester.view.physicalSize = const Size(1400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _FakeApiClient(
        summary: _summaryJson(shown: 250, clicked: 56, ctr: 0.224, ordersTotal: 200, withRecommended: 38, share: 0.19),
        items: [_itemJson(name: 'Sir pane', shown: 8, clicked: 0)],
      );
      final provider = StatisticsProvider(apiClient: api);
      await provider.load();

      await tester.pumpWidget(
        host(
          Column(
            children: [
              RecommendationSummaryCards(summary: provider.data!.recommendationSummary),
              RecommendationItemsCard(statistics: provider),
            ],
          ),
        ),
      );

      expect(find.text('22,4 %'), findsOneWidget);
      expect(find.text('19,0 %'), findsOneWidget);
      expect(find.textContaining('38 od 200 narudžbi'), findsOneWidget);
      expect(find.text('Sir pane'), findsOneWidget);
      expect(find.text('0,0 %'), findsOneWidget);
    });
  });
}
