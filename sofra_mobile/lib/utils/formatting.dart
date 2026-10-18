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
