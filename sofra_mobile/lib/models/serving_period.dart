/// Mora se poklapati sa Sofra.API/Enums/ServingPeriod.cs ([Flags] enum, serijalizovan kao bitmask int).
enum ServingPeriod {
  breakfast(1, 'Doručak'),
  lunch(2, 'Ručak'),
  dinner(4, 'Večera');

  const ServingPeriod(this.bit, this.label);

  final int bit;
  final String label;

  static List<ServingPeriod> fromBitmask(int mask) => values.where((p) => (mask & p.bit) != 0).toList();
}
