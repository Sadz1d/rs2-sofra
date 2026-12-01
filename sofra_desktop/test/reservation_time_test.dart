import 'package:flutter_test/flutter_test.dart';
import 'package:sofra_desktop/models/reservation_slot.dart';
import 'package:sofra_desktop/utils/formatting.dart';

void main() {
  group('termini rezervacija', () {
    test('API vraca UTC s oznakom Z: termin se cita kao UTC, a prikazuje u lokalnoj zoni uredjaja', () {
      final slot = ReservationSlot.fromJson({
        'slotStart': '2026-12-02T07:00:00Z',
        'slotEnd': '2026-12-02T09:00:00Z',
        'availableTables': 6,
      });

      expect(slot.slotStart.isUtc, isTrue, reason: 'bez toga bi se 07:00 UTC tiho prikazalo kao 07:00 lokalno');
      expect(slot.slotStart, DateTime.utc(2026, 12, 2, 7));
      expect(formatTime(slot.slotStart), formatTime(DateTime.utc(2026, 12, 2, 7).toLocal()));
      expect(formatDateTime(slot.slotEnd), formatDateTime(DateTime.utc(2026, 12, 2, 9).toLocal()));
    });
  });
}
