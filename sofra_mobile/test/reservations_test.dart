import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/models/reservation.dart';
import 'package:sofra_mobile/models/reservation_status.dart';
import 'package:sofra_mobile/providers/reservation_booking_provider.dart';
import 'package:sofra_mobile/screens/reservations/reservation_detail_screen.dart';
import 'package:sofra_mobile/screens/reservations/reservation_screen.dart';
import 'package:sofra_mobile/screens/reservations/widgets/reservation_card.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/reservation_service.dart';
import 'package:sofra_mobile/theme/app_theme.dart';
import 'package:sofra_mobile/utils/formatting.dart';

import 'support/fakes.dart';
import 'support/menu_fixtures.dart';
import 'support/reservation_fixtures.dart';

/// Termini u UTC-u; klijent ih prikazuje u lokalnoj zoni uredjaja, pa se ocekivanja racunaju iz istih trenutaka
/// (testovi ne smiju ovisiti o zoni masine na kojoj se vrte).
final _opening = DateTime.utc(2026, 12, 5, 17);
final _evening = DateTime.utc(2026, 12, 5, 18, 30);

void main() {
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;

  ReservationService service() => ReservationService(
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
    routes = {
      'GET /api/zones': (_) => jsonResponse(pagedJson([zoneJson(), zoneJson(id: 3, name: 'Sala', capacity: 3)])),
      'GET /api/reservations/availability': (_) =>
          jsonResponse([slotJson('2026-12-05T17:00:00Z'), slotJson('2026-12-05T18:30:00Z', tables: 1)]),
    };
  });

  group('ReservationService', () {
    test('termini se traze po datumu (bez vremena), broju gostiju i zoni', () async {
      final slots = await service().availability(date: DateTime(2026, 12, 5, 14, 30), guests: 4, zoneId: 2);

      expect(requests.single.url.queryParameters, {'date': '2026-12-05', 'guests': '4', 'zoneId': '2'});
      expect(slots.map((s) => s.availableTables), [3, 1]);
      expect(slots.first.start, _opening.toLocal());
    });

    test('rezervacija se salje bez oznake vremenske zone i bez prazne napomene', () async {
      routes['POST /api/reservations'] = (_) => jsonResponse(reservationJson(), 201);

      await service().create(reservationAt: _evening.toLocal(), guests: 4, zoneId: 2, note: '');

      expect(jsonDecode(requests.single.body), {'reservationAt': '2026-12-05T18:30:00Z', 'guests': 4, 'zoneId': 2});
    });

    test('lista nadolazecih ide od sada naprijed, a prosle unazad uz filter statusa', () async {
      routes['GET /api/reservations'] = (_) => jsonResponse(pagedJson([reservationJson()]));
      final now = DateTime.utc(2026, 12, 1, 15).toLocal();

      await service().list(upcoming: true, now: now, page: 1, pageSize: 20);
      await service().list(upcoming: false, now: now, page: 2, pageSize: 20, status: ReservationStatus.rejected);

      final upcoming = requests[0].url.queryParameters;
      expect(upcoming, containsPair('dateFrom', '2026-12-01T15:00:00Z'));
      expect(upcoming, containsPair('sortDesc', 'false'));
      expect(upcoming.containsKey('status'), isFalse);

      final past = requests[1].url.queryParameters;
      expect(past, containsPair('dateTo', '2026-12-01T15:00:00Z'));
      expect(past, containsPair('sortDesc', 'true'));
      expect(past, containsPair('status', '2'));
      expect(past, containsPair('page', '2'));
    });

    test('otkazivanje salje prelaz u Otkazana', () async {
      routes['POST /api/reservations/1/status'] = (_) => jsonResponse(reservationJson(status: 3));

      final cancelled = await service().cancel(1);

      expect(jsonDecode(requests.single.body), {'status': 3});
      expect(cancelled.status, ReservationStatus.cancelled);
      expect(cancelled.isCancellable, isFalse);
    });

    test('rezervacija cita termin doslovno, a sazetak ima osobe, zonu i sto', () {
      final reservation = Reservation.fromJson(reservationJson(guests: 2, tableNumber: null));

      expect(reservation.reservationAt, _evening.toLocal());
      expect(reservation.summary, '2 osobe · Terasa');
      expect(Reservation.fromJson(reservationJson(guests: 5)).summary, '5 osoba · Terasa · Sto 12');
    });
  });

  group('ReservationBookingProvider', () {
    Future<ReservationBookingProvider> loaded() async {
      final booking = ReservationBookingProvider(service(), today: DateTime(2026, 12, 1, 9));
      await booking.load();
      return booking;
    }

    int availabilityCalls() => requests.where((r) => r.url.path == '/api/reservations/availability').length;

    test('prva zona je unaprijed odabrana i odmah se traze termini; slanje je zakljucano do izbora termina', () async {
      final booking = await loaded();

      expect(booking.zone!.name, 'Terasa');
      expect(booking.slots, hasLength(2));
      expect(booking.submitBlocker, 'Odaberite termin da biste poslali zahtjev.');

      booking.selectSlot(booking.slots.first);
      expect(booking.submitBlocker, isNull);
    });

    test('promjena datuma, gostiju ili zone ponistava izabrani termin i trazi nove', () async {
      final booking = await loaded();
      booking.selectSlot(booking.slots.first);

      await booking.setGuests(3);
      expect(booking.selectedSlot, isNull);
      expect(availabilityCalls(), 2);

      booking.selectSlot(booking.slots.first);
      await booking.setDate(DateTime(2026, 12, 6, 21));
      expect(booking.selectedSlot, isNull);
      expect(requests.last.url.queryParameters['date'], '2026-12-06');
    });

    test('broj gostiju je ogranicen kapacitetom zone', () async {
      final booking = await loaded();
      await booking.setGuests(99);
      expect(booking.guests, 6);

      await booking.setZone(booking.zones.last);
      expect(booking.guests, 3, reason: 'manja zona smanjuje broj gostiju na svoj kapacitet');
    });

    test('greska pri slanju se propusta, a termini se ponovo ucitavaju da gost vidi aktuelno stanje', () async {
      routes['POST /api/reservations'] = (_) => jsonResponse({'message': 'Termin je u međuvremenu zauzet.'}, 400);
      final booking = await loaded();
      booking.selectSlot(booking.slots.first);

      await expectLater(booking.submit(), throwsA(isA<ApiException>()));

      expect(booking.selectedSlot, isNull);
      expect(availabilityCalls(), 2);
      expect(booking.submitting, isFalse);
    });
  });

  group('ekrani', () {
    Future<void> open(WidgetTester tester, Widget screen) async {
      // Visok ekran da se cijela lista (kalendar, termini, napomena) izgradi odjednom.
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<ReservationService>.value(
          value: service(),
          child: MaterialApp(theme: AppTheme.light, home: screen),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pumpCard(WidgetTester tester, Reservation reservation) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ReservationCard(reservation: reservation, onTap: () {}, onCancel: () {}),
        ),
      ),
    );

    testWidgets('kartica nudi otkazivanje samo kad ga server dozvoljava, a tekst prati status', (tester) async {
      await pumpCard(tester, Reservation.fromJson(reservationJson(status: 1)));
      expect(find.text('Otkaži rezervaciju'), findsOneWidget);

      await pumpCard(tester, Reservation.fromJson(reservationJson(status: 0)));
      expect(find.text('Otkaži zahtjev'), findsOneWidget);

      await pumpCard(tester, Reservation.fromJson(reservationJson(status: 1, allowedTransitions: [])));
      expect(find.textContaining('Otkaži'), findsNothing, reason: 'termin je poceo ili je status zavrsen');
    });

    testWidgets('odbijena rezervacija pokazuje razlog i predlozeni termin istog dana samo kao vrijeme', (tester) async {
      await pumpCard(
        tester,
        Reservation.fromJson(
          reservationJson(
            status: 2,
            rejectReason: 'Popunjeni kapaciteti u traženom terminu.',
            alternativeAt: '2026-12-05T20:00:00Z',
          ),
        ),
      );

      expect(find.text('Odbijena'), findsOneWidget);
      expect(find.textContaining('Razlog: Popunjeni kapaciteti u traženom terminu.'), findsOneWidget);
      expect(find.textContaining('Predlažemo ${formatTime(DateTime.utc(2026, 12, 5, 20))}.'), findsOneWidget);
      expect(find.textContaining('Otkaži'), findsNothing);
    });

    testWidgets('detalji prikazuju termin, sto i napomenu', (tester) async {
      routes['GET /api/reservations/1'] = (_) => jsonResponse(reservationJson(note: 'Rođendan'));

      await open(tester, const ReservationDetailScreen(reservationId: 1));

      final start = _evening.toLocal();
      expect(find.text('${weekdayName(start)}, ${formatDate(start)}'), findsOneWidget);
      expect(find.text('${formatTime(start)} – ${formatTime(start.add(const Duration(hours: 2)))}'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Rođendan'), findsOneWidget);
    });

    testWidgets('nova rezervacija: dugme je zakljucano dok termin nije izabran, pa se zahtjev salje nakon potvrde', (tester) async {
      routes['POST /api/reservations'] = (_) => jsonResponse(reservationJson(status: 0), 201);

      await open(tester, const ReservationScreen());

      FilledButton submit() => tester.widget<FilledButton>(find.ancestor(of: find.text('Pošalji zahtjev za rezervaciju'), matching: find.bySubtype<FilledButton>()));
      expect(submit().onPressed, isNull);
      expect(find.text('Odaberite termin da biste poslali zahtjev.'), findsOneWidget);

      await tester.tap(find.text(formatTime(_evening)));
      await tester.pumpAndSettle();
      expect(submit().onPressed, isNotNull);

      await tester.tap(find.text('Pošalji zahtjev za rezervaciju'));
      await tester.pumpAndSettle();
      expect(find.text('Poslati zahtjev za rezervaciju?'), findsOneWidget);
      expect(requests.where((r) => r.method == 'POST'), isEmpty, reason: 'bez potvrde nista ne ide serveru');

      await tester.tap(find.text('Pošalji zahtjev'));
      await tester.pumpAndSettle();

      final post = requests.singleWhere((r) => r.method == 'POST');
      expect(jsonDecode(post.body), {'reservationAt': '2026-12-05T18:30:00Z', 'guests': 2, 'zoneId': 2});
    });

    testWidgets('nova rezervacija: greska servera za polje stoji ispod polja', (tester) async {
      routes['POST /api/reservations'] = (_) => jsonResponse({
        'message': 'Provjerite unesene podatke.',
        'errors': {
          'Note': ['Napomena može imati najviše 500 znakova.'],
        },
      }, 422);

      await open(tester, const ReservationScreen());
      await tester.tap(find.text(formatTime(_opening)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pošalji zahtjev za rezervaciju'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pošalji zahtjev'));
      await tester.pumpAndSettle();

      expect(find.text('Napomena može imati najviše 500 znakova.'), findsOneWidget);
      expect(find.byType(ReservationScreen), findsOneWidget);
    });
  });
}
