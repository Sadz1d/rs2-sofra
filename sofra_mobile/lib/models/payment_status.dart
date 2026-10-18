/// Mora se poklapati sa Sofra.API/Enums/PaymentStatus.cs - API salje enum kao broj.
enum PaymentStatus {
  pending,
  succeeded,
  failed,
  refunded;

  static PaymentStatus fromValue(int value) => values[value];
}
