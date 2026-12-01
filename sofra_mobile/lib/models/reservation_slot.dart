/// Slobodan termin za rezervaciju (`ReservationSlotResponse`): pocetak, kraj i koliko stolova je u njemu slobodno.
/// Vrijeme je na zidnom satu restorana (bez vremenske zone), kao i kod [Reservation].
class ReservationSlot {
  const ReservationSlot({required this.start, required this.end, required this.availableTables});

  final DateTime start;
  final DateTime end;
  final int availableTables;

  factory ReservationSlot.fromJson(Map<String, dynamic> json) => ReservationSlot(
    start: DateTime.parse(json['slotStart'] as String),
    end: DateTime.parse(json['slotEnd'] as String),
    availableTables: json['availableTables'] as int,
  );
}
