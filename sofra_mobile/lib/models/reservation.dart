import '../utils/formatting.dart';
import 'reservation_status.dart';

/// Status u koji server dozvoljava da se rezervacija prevede upravo sada (vec provjereno naspram uloge, vlasnistva
/// i vremena pocetka) - dugmad na ekranu se crtaju iskljucivo iz ove liste.
class ReservationTransition {
  const ReservationTransition({required this.status, required this.label});

  final ReservationStatus status;
  final String label;

  factory ReservationTransition.fromJson(Map<String, dynamic> json) => ReservationTransition(
    status: ReservationStatus.values[json['status'] as int],
    label: json['label'] as String,
  );
}

/// Rezervacija gosta (`ReservationListItemResponse` / `ReservationResponse`). Termin je vrijeme na zidnom satu
/// restorana: API ga cuva i vraca bez oznake vremenske zone, pa se ovdje cita doslovno (bez pretvaranja u UTC).
class Reservation {
  const Reservation({
    required this.id,
    required this.reservationAt,
    required this.durationMinutes,
    required this.guests,
    required this.zoneId,
    required this.zoneName,
    required this.tableNumber,
    required this.status,
    required this.note,
    required this.rejectReason,
    required this.alternativeAt,
    required this.allowedTransitions,
  });

  final int id;
  final DateTime reservationAt;
  final int durationMinutes;
  final int guests;
  final int zoneId;
  final String zoneName;
  final int? tableNumber;
  final ReservationStatus status;
  final String? note;

  /// Razlog odbijanja (samo za odbijenu rezervaciju) i termin koji restoran predlaze umjesto trazenog.
  final String? rejectReason;
  final DateTime? alternativeAt;
  final List<ReservationTransition> allowedTransitions;

  bool get isCancellable => allowedTransitions.any((t) => t.status == ReservationStatus.cancelled);

  /// "4 osobe · Terasa · Sto 12" (sto tek kad je dodijeljen).
  String get summary {
    final persons = '$guests ${pluralize(guests, one: 'osoba', few: 'osobe', many: 'osoba')}';
    return [persons, zoneName, if (tableNumber != null) 'Sto $tableNumber'].join(' · ');
  }

  factory Reservation.fromJson(Map<String, dynamic> json) {
    DateTime? time(String key) => json[key] == null ? null : DateTime.parse(json[key] as String);
    return Reservation(
      id: json['id'] as int,
      reservationAt: DateTime.parse(json['reservationAt'] as String),
      durationMinutes: json['durationMinutes'] as int,
      guests: json['guests'] as int,
      zoneId: json['zoneId'] as int,
      zoneName: json['zoneName'] as String,
      tableNumber: json['diningTableNumber'] as int?,
      status: ReservationStatus.values[json['status'] as int],
      note: json['note'] as String?,
      rejectReason: json['rejectReason'] as String?,
      alternativeAt: time('alternativeAt'),
      allowedTransitions: (json['allowedTransitions'] as List<dynamic>)
          .map((e) => ReservationTransition.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
