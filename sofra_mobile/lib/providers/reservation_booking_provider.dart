import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/reservation.dart';
import '../models/reservation_slot.dart';
import '../models/zone.dart';
import '../services/reservation_service.dart';

/// Stanje ekrana nove rezervacije: datum, broj gostiju i zona odredjuju koji su termini slobodni; konkretan termin
/// se bira medju onima koje vrati server. Svaka promjena uslova ponistava izabrani termin i trazi nove.
class ReservationBookingProvider extends ChangeNotifier {
  ReservationBookingProvider(this._service, {DateTime? today}) : date = _dayOf(today ?? DateTime.now());

  static const defaultGuests = 2;
  static const maxNoteLength = 500;

  final ReservationService _service;
  bool _disposed = false;

  /// Svaki novi upit za termine ponistava prethodni koji je jos u toku (vazi samo posljednji odgovor).
  int _slotSequence = 0;

  List<Zone> zones = const [];
  bool zonesLoading = true;
  String? zonesError;

  DateTime date;
  int guests = defaultGuests;
  Zone? zone;

  List<ReservationSlot> slots = const [];
  bool slotsLoading = false;
  String? slotsError;
  ReservationSlot? selectedSlot;

  bool submitting = false;

  static DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

  /// Najvise gostiju koje zona prima; dok zona nije izabrana ogranicenja nema.
  int get maxGuests => zone?.capacity ?? 99;

  /// Zasto rezervaciju jos nije moguce poslati, ili null kad jeste.
  String? get submitBlocker {
    if (zone == null) return 'Odaberite zonu.';
    if (slotsLoading) return 'Provjera slobodnih termina…';
    if (selectedSlot == null) return 'Odaberite termin da biste poslali zahtjev.';
    return null;
  }

  Future<void> load() async {
    zonesLoading = true;
    zonesError = null;
    _notify();
    try {
      zones = await _service.zones();
      zone ??= zones.firstOrNull;
      zonesLoading = false;
      _notify();
      await _loadSlots();
    } on ApiException catch (e) {
      zonesError = e.message;
      zonesLoading = false;
      _notify();
    }
  }

  Future<void> setDate(DateTime value) {
    date = _dayOf(value);
    return _loadSlots();
  }

  Future<void> setGuests(int value) {
    guests = value.clamp(1, maxGuests);
    return _loadSlots();
  }

  Future<void> setZone(Zone? value) {
    zone = value;
    if (value != null && guests > value.capacity) guests = value.capacity;
    return _loadSlots();
  }

  void selectSlot(ReservationSlot? slot) {
    selectedSlot = slot;
    _notify();
  }

  Future<void> retrySlots() => _loadSlots();

  Future<void> _loadSlots() async {
    selectedSlot = null;
    slots = const [];
    slotsError = null;
    final selectedZone = zone;
    if (selectedZone == null) {
      slotsLoading = false;
      _notify();
      return;
    }

    final sequence = ++_slotSequence;
    slotsLoading = true;
    _notify();
    try {
      final result = await _service.availability(date: date, guests: guests, zoneId: selectedZone.id);
      if (sequence != _slotSequence) return;
      slots = result;
    } on ApiException catch (e) {
      if (sequence != _slotSequence) return;
      slotsError = e.message;
    }
    slotsLoading = false;
    _notify();
  }

  /// Salje zahtjev za odabrani termin. Greske servera (npr. termin u medjuvremenu zauzet) se propustaju kao
  /// [ApiException], a termini se ponovo ucitavaju da gost vidi aktuelno stanje.
  Future<Reservation> submit({String? note}) async {
    final slot = selectedSlot;
    final selectedZone = zone;
    if (slot == null || selectedZone == null) throw StateError('Termin i zona moraju biti odabrani.');

    submitting = true;
    _notify();
    try {
      return await _service.create(reservationAt: slot.start, guests: guests, zoneId: selectedZone.id, note: note?.trim());
    } on ApiException {
      await _loadSlots();
      rethrow;
    } finally {
      submitting = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
