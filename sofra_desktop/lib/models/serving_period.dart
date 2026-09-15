/// Mora se poklapati sa Sofra.API/Enums/ServingPeriod.cs ([Flags] enum, serijalizovan kao bitmask int).
enum ServingPeriod {
  breakfast(1, 'Doručak'),
  lunch(2, 'Ručak'),
  dinner(4, 'Večera');

  const ServingPeriod(this.bit, this.label);

  final int bit;
  final String label;

  static Set<ServingPeriod> fromBitmask(int mask) => values.where((p) => (mask & p.bit) != 0).toSet();

  static int toBitmask(Set<ServingPeriod> periods) => periods.fold(0, (acc, p) => acc | p.bit);
}

extension ServingPeriodSetX on Set<ServingPeriod> {
  String get label {
    if (isEmpty) return '—';
    final ordered = ServingPeriod.values.where(contains);
    return ordered.map((p) => p.label).join(', ');
  }
}
