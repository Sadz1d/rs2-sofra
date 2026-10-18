/// Mora se poklapati sa Sofra.API/Enums/OrderType.cs - API salje i prima enum kao broj.
enum OrderType {
  dineIn('Za stolom'),
  takeaway('Za ponijeti');

  const OrderType(this.label);

  final String label;

  int get value => index;
}
