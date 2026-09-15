class ReservationSlot {
  const ReservationSlot({required this.slotStart, required this.slotEnd, required this.availableTables});

  final DateTime slotStart;
  final DateTime slotEnd;
  final int availableTables;

  factory ReservationSlot.fromJson(Map<String, dynamic> json) => ReservationSlot(
        slotStart: DateTime.parse(json['slotStart'] as String),
        slotEnd: DateTime.parse(json['slotEnd'] as String),
        availableTables: json['availableTables'] as int,
      );
}
