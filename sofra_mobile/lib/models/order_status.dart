/// Mora se poklapati sa Sofra.API/Enums/OrderStatus.cs - API salje enum kao broj.
enum OrderStatus {
  pending('Na čekanju'),
  confirmed('Potvrđena'),
  inPreparation('U pripremi'),
  ready('Spremna'),
  delivered('Isporučena'),
  completed('Završena'),
  cancelled('Otkazana');

  const OrderStatus(this.label);

  final String label;

  /// Narudzba je jos u toku (nije ni zavrsena ni otkazana).
  bool get isInProgress => this != OrderStatus.completed && this != OrderStatus.cancelled;

  /// Broj kojim server oznacava status (API salje i prima enum kao broj).
  int get value => index;

  static final List<OrderStatus> inProgress = values.where((status) => status.isInProgress).toList();
}
