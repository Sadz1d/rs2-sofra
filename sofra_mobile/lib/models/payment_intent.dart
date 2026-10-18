/// Odgovor `POST /api/payments/intent`: tajna za Stripe PaymentSheet i iznos koji je server odredio.
class PaymentIntentInfo {
  const PaymentIntentInfo({required this.paymentId, required this.clientSecret, required this.amount});

  final int paymentId;
  final String clientSecret;
  final double amount;

  factory PaymentIntentInfo.fromJson(Map<String, dynamic> json) => PaymentIntentInfo(
    paymentId: json['paymentId'] as int,
    clientSecret: json['clientSecret'] as String,
    amount: (json['amount'] as num).toDouble(),
  );
}
