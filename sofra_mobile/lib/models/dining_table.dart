/// Sto kako ga vraca `GET /api/tables/by-code/{kod}` - dovoljno da gost prije narudzbe vidi koji je to sto.
class DiningTable {
  const DiningTable({
    required this.id,
    required this.number,
    required this.zoneName,
    required this.capacity,
    required this.qrCode,
  });

  final int id;
  final int number;
  final String zoneName;
  final int capacity;
  final String qrCode;

  /// "Sto 7 · Terasa" - kako se sto prikazuje u korpi i na pracenju narudzbe.
  String get label => 'Sto $number · $zoneName';

  factory DiningTable.fromJson(Map<String, dynamic> json) => DiningTable(
    id: json['id'] as int,
    number: json['number'] as int,
    zoneName: json['zoneName'] as String,
    capacity: json['capacity'] as int,
    qrCode: json['qrCode'] as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'zoneName': zoneName,
    'capacity': capacity,
    'qrCode': qrCode,
  };
}
