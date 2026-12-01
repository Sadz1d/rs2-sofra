import 'order_status.dart';

/// Uslovi pregleda historije narudzbi: pretraga po broju, jedan status i raspon datuma (lokalni dani, oba
/// ukljucena). Nepromjenjiv - ekran pri svakoj promjeni pravi novi filter i ponovo ucitava liste.
class OrderHistoryFilter {
  const OrderHistoryFilter({this.search = '', this.status, this.from, this.to});

  final String search;
  final OrderStatus? status;
  final DateTime? from;
  final DateTime? to;

  /// Broj aktivnih filtera iz dijaloga (pretraga se ne racuna).
  int get activeCount => (status != null ? 1 : 0) + (from != null ? 1 : 0) + (to != null ? 1 : 0);

  OrderHistoryFilter withSearch(String value) => OrderHistoryFilter(search: value, status: status, from: from, to: to);

  OrderHistoryFilter withDetails({OrderStatus? status, DateTime? from, DateTime? to}) =>
      OrderHistoryFilter(search: search, status: status, from: from, to: to);

  /// Pocetak prvog dana u rasponu (UTC), kako ga API uporedjuje s vremenom kreiranja.
  DateTime? get fromUtc => from == null ? null : DateTime(from!.year, from!.month, from!.day).toUtc();

  /// Kraj zadnjeg dana u rasponu (UTC) - sam taj dan je ukljucen.
  DateTime? get toUtc => to == null ? null : DateTime(to!.year, to!.month, to!.day + 1).subtract(const Duration(milliseconds: 1)).toUtc();
}
