/// JSON rezervacije kakav vraca `GET /api/reservations` i `GET /api/reservations/{id}` (vremena u UTC-u, s oznakom Z).
Map<String, dynamic> reservationJson({
  int id = 1,
  String reservationAt = '2026-12-05T18:30:00Z',
  int guests = 4,
  int status = 1,
  int? tableNumber = 12,
  String? note,
  String? rejectReason,
  String? alternativeAt,
  List<Map<String, dynamic>>? allowedTransitions,
}) => {
  'id': id,
  'userId': 7,
  'userName': 'Amina Hodžić',
  'reservationAt': reservationAt,
  'durationMinutes': 120,
  'guests': guests,
  'zoneId': 2,
  'zoneName': 'Terasa',
  'diningTableId': tableNumber,
  'diningTableNumber': tableNumber,
  'status': status,
  'createdAt': '2026-12-01T10:00:00',
  'note': note,
  'rejectReason': rejectReason,
  'alternativeAt': alternativeAt,
  'allowedTransitions':
      allowedTransitions ??
      (status <= 1
          ? [
              {'status': 3, 'label': 'Otkazana'},
            ]
          : <Map<String, dynamic>>[]),
};

Map<String, dynamic> zoneJson({int id = 2, String name = 'Terasa', int capacity = 6}) => {
  'id': id,
  'name': name,
  'capacity': capacity,
};

Map<String, dynamic> slotJson(String start, {int tables = 3}) => {
  'slotStart': start,
  'slotEnd': DateTime.parse(start).add(const Duration(hours: 2)).toIso8601String(),
  'availableTables': tables,
};
