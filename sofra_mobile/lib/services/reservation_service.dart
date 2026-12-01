import 'package:intl/intl.dart';

import '../models/paged_result.dart';
import '../models/reservation.dart';
import '../models/reservation_slot.dart';
import '../models/reservation_status.dart';
import '../models/zone.dart';
import 'api_client.dart';

/// Rezervacije prijavljenog gosta i podaci potrebni za novu (zone, slobodni termini). Server radi iskljucivo u UTC-u:
/// vremena se salju kao UTC s oznakom "Z", a prikazuju se u lokalnoj zoni uredjaja.
class ReservationService {
  ReservationService(this._api);

  /// Najvise sto API vraca u jednoj stranici; zona je kratak sifarnik, pa staje u jednu.
  static const _lookupPageSize = 100;

  final ApiClient _api;

  Future<List<Zone>> zones() async =>
      (await _api.getPaged('/api/zones', Zone.fromJson, query: {'pageSize': _lookupPageSize})).items;

  /// Slobodni termini za datum (kalendarski dan restorana), broj gostiju i zonu. Server vraca samo termine u radnom
  /// vremenu restorana koji su jos u buducnosti i u kojima ima slobodnog stola.
  Future<List<ReservationSlot>> availability({required DateTime date, required int guests, required int zoneId}) async {
    final json = await _api.get(
      '/api/reservations/availability',
      query: {'date': _dateOnly(date), 'guests': guests, 'zoneId': zoneId},
    );
    return (json as List<dynamic>).map((e) => ReservationSlot.fromJson(e as JsonMap)).toList();
  }

  Future<Reservation> create({
    required DateTime reservationAt,
    required int guests,
    required int zoneId,
    String? note,
  }) async => Reservation.fromJson(
    await _api.post(
          '/api/reservations',
          body: {
            'reservationAt': _utcFormat.format(reservationAt.toUtc()),
            'guests': guests,
            'zoneId': zoneId,
            if (note != null && note.isNotEmpty) 'note': note,
          },
        )
        as JsonMap,
  );

  /// Rezervacije gosta - server vraca iskljucivo njegove. [upcoming] odvaja one od danasnjeg trenutka nadalje
  /// (najranija prva) od proslih (najnovija prva), opciono samo u jednom statusu; stranicenje i filtriranje radi server.
  Future<PagedResult<Reservation>> list({
    required bool upcoming,
    required DateTime now,
    required int page,
    required int pageSize,
    ReservationStatus? status,
  }) => _api.getPaged(
    '/api/reservations',
    Reservation.fromJson,
    query: {
      if (upcoming) 'dateFrom': _utcFormat.format(now.toUtc()) else 'dateTo': _utcFormat.format(now.toUtc()),
      'status': status?.value,
      'sortDesc': !upcoming,
      'page': page,
      'pageSize': pageSize,
    },
  );

  Future<Reservation> byId(int id) async => Reservation.fromJson(await _api.get('/api/reservations/$id') as JsonMap);

  /// Prevodi rezervaciju u "Otkazana"; server odbija ako to status ili vrijeme pocetka ne dozvoljavaju.
  Future<Reservation> cancel(int id) async => Reservation.fromJson(
    await _api.post('/api/reservations/$id/status', body: {'status': ReservationStatus.cancelled.value}) as JsonMap,
  );

  static final _dateOnlyFormat = DateFormat('yyyy-MM-dd');
  static final _utcFormat = DateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'");

  static String _dateOnly(DateTime value) => _dateOnlyFormat.format(value);

}
