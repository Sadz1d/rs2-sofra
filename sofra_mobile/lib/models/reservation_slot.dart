import '../utils/formatting.dart';

/// Slobodan termin za rezervaciju (`ReservationSlotResponse`): pocetak, kraj i koliko stolova je u njemu slobodno.
/// API vraca UTC; vremena su ovdje u lokalnoj zoni uredjaja, kao i kod [Reservation].
class ReservationSlot {
  const ReservationSlot({required this.start, required this.end, required this.availableTables});

  final DateTime start;
  final DateTime end;
  final int availableTables;

  factory ReservationSlot.fromJson(Map<String, dynamic> json) => ReservationSlot(
    start: parseServerTime(json['slotStart'] as String).toLocal(),
    end: parseServerTime(json['slotEnd'] as String).toLocal(),
    availableTables: json['availableTables'] as int,
  );
}
