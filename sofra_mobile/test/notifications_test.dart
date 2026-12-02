import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/notification_message.dart';
import 'package:sofra_mobile/models/notification_type.dart';
import 'package:sofra_mobile/providers/notification_provider.dart';
import 'package:sofra_mobile/screens/notifications/notifications_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/menu_service.dart';
import 'package:sofra_mobile/services/news_service.dart';
import 'package:sofra_mobile/services/notification_service.dart';
import 'package:sofra_mobile/services/order_service.dart';
import 'package:sofra_mobile/services/signalr_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/order_fixtures.dart';

Map<String, dynamic> notificationJson({
  int id = 1,
  String title = 'Narudžba je u pripremi',
  String text = 'Kuhinja je započela pripremu.',
  int type = 0,
  int? referenceId = 42,
  bool isRead = false,
  DateTime? createdAt,
}) => {
  'id': id,
  'title': title,
  'text': text,
  'type': type,
  'referenceId': referenceId,
  'isRead': isRead,
  'createdAt': (createdAt ?? DateTime.now().toUtc()).toIso8601String(),
};

void main() {
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late FakeSignalRService signalR;
  late List<RouteSettings> pushed;

  ApiClient api() => ApiClient(
    tokenStore: newTokenStore(),
    client: MockClient((request) async {
      requests.add(request);
      final handler = routes['${request.method} ${request.url.path}'];
      return handler != null ? handler(request) : jsonResponse({'message': 'Nepoznata ruta.'}, 404);
    }),
  );

  setUp(() {
    requests = [];
    pushed = [];
    signalR = FakeSignalRService();
    routes = {};
  });

  group('NotificationService', () {
    test('lista trazi samo nepročitane kad se to zatraži, a oznake idu na PUT rute', () async {
      routes['GET /api/notifications'] = (_) => jsonResponse(pagedJson([notificationJson(type: 2)]));
      routes['PUT /api/notifications/5/read'] = (_) => http.Response('', 204);
      routes['PUT /api/notifications/read-all'] = (_) => http.Response('', 204);
      final service = NotificationService(api());

      final page = await service.list(1, 20, unreadOnly: true);
      await service.markRead(5);
      await service.markAllRead();

      expect(requests[0].url.queryParameters, containsPair('isRead', 'false'));
      expect(page.items.single.type, NotificationType.reservation);
      expect(requests.map((r) => '${r.method} ${r.url.path}').skip(1), [
        'PUT /api/notifications/5/read',
        'PUT /api/notifications/read-all',
      ]);
    });

    test('bez filtera upit ne nosi isRead', () async {
      routes['GET /api/notifications'] = (_) => jsonResponse(pagedJson([]));

      await NotificationService(api()).list(1, 20);

      expect(requests.single.url.queryParameters.containsKey('isRead'), isFalse);
    });
  });

  group('ekran', () {
    late int unreadOnServer;

    Future<NotificationProvider> open(WidgetTester tester, List<Map<String, dynamic>> items) async {
      unreadOnServer = items.where((n) => n['isRead'] == false).length;
      routes['GET /api/notifications'] = (request) {
        final unreadOnly = request.url.queryParameters['isRead'] == 'false';
        if (request.url.queryParameters['pageSize'] == '1') {
          return jsonResponse(pagedJson([], totalCount: unreadOnServer));
        }
        return jsonResponse(pagedJson(unreadOnly ? items.where((n) => n['isRead'] == false).toList() : items));
      };
      routes['PUT /api/notifications/read-all'] = (_) {
        unreadOnServer = 0;
        return http.Response('', 204);
      };
      routes['PUT /api/notifications/1/read'] = (_) {
        unreadOnServer--;
        return http.Response('', 204);
      };

      final client = api();
      final counter = NotificationProvider(apiClient: client, signalRService: signalR);
      await counter.refreshUnreadCount();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<NotificationService>.value(value: NotificationService(client)),
            Provider<OrderService>.value(value: OrderService(client)),
            Provider<NewsService>.value(value: NewsService(client)),
            Provider<MenuService>.value(value: MenuService(client)),
            Provider<SignalRService>.value(value: signalR),
            ChangeNotifierProvider<NotificationProvider>.value(value: counter),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NotificationsScreen(),
            onGenerateRoute: (settings) {
              pushed.add(settings);
              return MaterialPageRoute<void>(builder: (_) => const Scaffold(), settings: settings);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return counter;
    }

    final today = DateTime.now().toUtc();
    final earlier = today.subtract(const Duration(days: 3));

    testWidgets('notifikacije su grupisane na Danas i Ranije, a nepročitane su označene brojem u filteru', (tester) async {
      await open(tester, [
        notificationJson(title: 'Narudžba je u pripremi'),
        notificationJson(id: 2, title: 'Rezervacija odbijena', type: 2, isRead: true, createdAt: earlier),
      ]);

      expect(find.text('DANAS'), findsOneWidget);
      expect(find.text('RANIJE'), findsOneWidget);
      expect(find.text('Narudžba je u pripremi'), findsOneWidget);
      expect(find.text('Rezervacija odbijena'), findsOneWidget);
      expect(find.text('Nepročitane (1)'), findsOneWidget);
    });

    testWidgets('označi sve pročitanim: poziva server, briše brojač i onemogućava dugme', (tester) async {
      final counter = await open(tester, [notificationJson(), notificationJson(id: 2, title: 'Plaćanje uspješno', type: 1)]);
      expect(counter.unreadCount, 2);

      await tester.tap(find.text('Označi sve pročitanim'));
      await tester.pumpAndSettle();

      expect(requests.any((r) => r.url.path == '/api/notifications/read-all'), isTrue);
      expect(counter.unreadCount, 0);
      expect(find.text('Sve notifikacije su označene kao pročitane.'), findsOneWidget);
      final button = tester.widget<TextButton>(find.ancestor(of: find.text('Označi sve pročitanim'), matching: find.byType(TextButton)));
      expect(button.onPressed, isNull, reason: 'nema vise nepročitanih');
    });

    testWidgets('dodir na nepročitanu notifikaciju je označava pročitanom i smanjuje brojač', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 5));
      final counter = await open(tester, [notificationJson()]);

      await tester.tap(find.text('Narudžba je u pripremi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(requests.any((r) => r.method == 'PUT' && r.url.path == '/api/notifications/1/read'), isTrue);
      expect(counter.unreadCount, 0);
      expect((pushed.single.name, pushed.single.arguments), ('/order-detail', 42), reason: 'zavrsena narudzba ima detalje');
    });

    testWidgets('notifikacija o narudžbi u toku vodi na praćenje, a o rezervaciji na detalje rezervacije', (tester) async {
      routes['GET /api/orders/42'] = (_) => jsonResponse(orderJson(status: 2));
      await open(tester, [
        notificationJson(),
        notificationJson(id: 2, title: 'Rezervacija potvrđena', type: 2, referenceId: 9, isRead: true),
      ]);

      await tester.tap(find.text('Narudžba je u pripremi'));
      await tester.pumpAndSettle();
      expect((pushed.last.name, pushed.last.arguments), ('/order-tracking', 42));

      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rezervacija potvrđena'));
      await tester.pumpAndSettle();
      expect((pushed.last.name, pushed.last.arguments), ('/reservation-detail', 9));
    });

    testWidgets('obavijest vodi na detalj obavijesti, a odgovor na recenziju na jelo koje je ocijenjeno', (tester) async {
      routes['GET /api/news/13'] = (_) => jsonResponse({
        'id': 13,
        'title': 'Nova ponuda',
        'text': 'Tekst obavijesti.',
        'imageUrl': null,
        'publishAt': '2026-12-01T10:00:00Z',
      });
      routes['GET /api/menu-items/38'] = (_) => jsonResponse(menuItemJson(id: 38, name: 'Baklava'));
      await open(tester, [
        notificationJson(title: 'Nova obavijest', type: 4, referenceId: 13),
        notificationJson(id: 2, title: 'Odgovor na vašu recenziju', type: 6, referenceId: 38),
        notificationJson(id: 3, title: 'Nova promocija', type: 3, referenceId: 7),
      ]);

      await tester.tap(find.text('Nova obavijest'));
      await tester.pumpAndSettle();
      expect((pushed.last.name, (pushed.last.arguments as dynamic).id), ('/news-detail', 13));

      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odgovor na vašu recenziju'));
      await tester.pumpAndSettle();
      expect((pushed.last.name, (pushed.last.arguments as dynamic).id), ('/menu-item', 38));

      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      final routesBefore = pushed.length;
      await tester.tap(find.text('Nova promocija'));
      await tester.pumpAndSettle();
      expect(pushed.length, routesBefore, reason: 'promocija nema odrediste');
    });

    testWidgets('nova notifikacija preko SignalR-a osvježava listu kad je Worker upisao red, bez ručnog osvježavanja', (tester) async {
      final items = [notificationJson(title: 'Prva')];
      await open(tester, items);
      expect(find.text('Druga'), findsNothing);

      // Push stigne prije nego sto Worker upise red u bazu: odmah poslije njega server jos ne zna za 'Drugu'.
      signalR.pushes.add(NotificationMessage(
        title: 'Druga',
        text: 'Nova.',
        type: NotificationType.orderStatus,
        createdAt: DateTime.now().toUtc(),
      ));
      await tester.pump();
      final listCallsAfterPush = requests.where((r) => r.url.queryParameters['pageSize'] == '20').length;
      items.insert(0, notificationJson(id: 2, title: 'Druga'));

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();

      expect(find.text('Druga'), findsOneWidget);
      final listCalls = requests.where((r) => r.url.queryParameters['pageSize'] == '20').length;
      expect(listCalls - listCallsAfterPush, 1, reason: 'jedan dogadjaj = jedno ponovno citanje liste');
      final countCalls = requests.where((r) => r.url.queryParameters['pageSize'] == '1').length;
      expect(countCalls, 2, reason: 'pocetno citanje brojaca + jedno uskladjivanje poslije pusha');
    });

    testWidgets('prazno stanje za filter nepročitanih', (tester) async {
      await open(tester, [notificationJson(isRead: true)]);

      await tester.tap(find.text('Nepročitane'));
      await tester.pumpAndSettle();

      expect(find.text('Nemate nepročitanih notifikacija.'), findsOneWidget);
    });
  });
}
