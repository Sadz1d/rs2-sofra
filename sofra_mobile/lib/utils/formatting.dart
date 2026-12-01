import 'package:intl/intl.dart';

/// 'de_DE' obrazac (tacka za hiljade, zarez za decimale) poklapa se s bosanskim zapisom ("12,00 KM") bez
/// inicijalizacije dodatnih lokalizacionih podataka za 'bs'.
final _moneyFormat = NumberFormat('#,##0.00', 'de_DE');
final _ratingFormat = NumberFormat('0.0', 'de_DE');
final _dateFormat = DateFormat('dd.MM.yyyy.');
final _shortDateFormat = DateFormat('dd.MM.');

String formatMoney(num value) => '${_moneyFormat.format(value)} KM';

String formatRating(num value) => _ratingFormat.format(value);

String formatDate(DateTime value) => _dateFormat.format(value.toLocal());

String formatShortDate(DateTime value) => _shortDateFormat.format(value.toLocal());

/// Oblik imenice uz broj: 1 recenzija, 2-4 recenzije, 5+ recenzija (11-14 uvijek "mnogo" oblik).
/// Isto pravilo kao Sofra.API/Services/BosnianPluralizer.cs.
String pluralize(int count, {required String one, required String few, required String many}) {
  final mod100 = count % 100;
  if (mod100 >= 11 && mod100 <= 14) return many;
  return switch (count % 10) {
    1 => one,
    >= 2 && <= 4 => few,
    _ => many,
  };
}

final _timeFormat = DateFormat('HH:mm');

/// Vrijeme dogadjaja u lokalnoj zoni, npr. "12:04".
String formatTime(DateTime value) => _timeFormat.format(value.toLocal());

/// API cuva i salje UTC, ali dio polja stigne bez oznake zone ("2026-10-18T20:12:31.40") - DateTime.parse bi ih
/// tada procitao kao lokalno vrijeme. Ovdje se oznaka zone uvijek postavlja na UTC.
DateTime parseServerTime(String value) {
  final parsed = DateTime.parse(value);
  return parsed.isUtc ? parsed : DateTime.parse('${value}Z');
}

final _percentFormat = NumberFormat('0.##', 'de_DE');

/// "17" za 17.0, "7,5" za 7.5 - uz znak postotka ga dodaje pozivalac.
String formatPercent(num value) => _percentFormat.format(value);

final _dateTimeFormat = DateFormat('dd.MM.yyyy. HH:mm');
final _dayMonthTimeFormat = DateFormat('dd.MM. HH:mm');

/// Datum i vrijeme u lokalnoj zoni, npr. "30.08.2026. 19:20".
String formatDateTime(DateTime value) => _dateTimeFormat.format(value.toLocal());

DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

/// "Danas, 12:04", "Jučer, 19:20", inace puni datum i vrijeme. [now] postoji radi testova.
String formatDayAndTime(DateTime value, {DateTime? now}) {
  final local = value.toLocal();
  final days = _dayOf(now ?? DateTime.now()).difference(_dayOf(local)).inDays;
  return switch (days) {
    0 => 'Danas, ${formatTime(local)}',
    1 => 'Jučer, ${formatTime(local)}',
    _ => formatDateTime(local),
  };
}

/// Koliko je proslo od dogadjaja: "upravo sada", "prije 5 min", "prije 3 h", "jučer, 10:14", inace "30.08. 18:40".
String formatTimeAgo(DateTime value, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final local = value.toLocal();
  final elapsed = current.difference(local);
  if (elapsed.inMinutes < 1) return 'upravo sada';
  if (elapsed.inMinutes < 60) return 'prije ${elapsed.inMinutes} min';
  final days = _dayOf(current).difference(_dayOf(local)).inDays;
  if (days == 0) return 'prije ${elapsed.inHours} h';
  if (days == 1) return 'jučer, ${formatTime(local)}';
  return _dayMonthTimeFormat.format(local);
}

const _weekdayNames = ['ponedjeljak', 'utorak', 'srijeda', 'četvrtak', 'petak', 'subota', 'nedjelja'];
const _weekdayShortNames = ['PON', 'UTO', 'SRI', 'ČET', 'PET', 'SUB', 'NED'];

/// "petak" za 5.9.2026.
String weekdayName(DateTime value) => _weekdayNames[value.weekday - 1];

/// "PET" za petak - za kompaktne oznake datuma.
String weekdayShortName(DateTime value) => _weekdayShortNames[value.weekday - 1];
