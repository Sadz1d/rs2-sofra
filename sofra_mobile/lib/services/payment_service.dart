import '../models/payment_intent.dart';
import 'api_client.dart';

class PaymentService {
  PaymentService(this._api);

  final ApiClient _api;

  /// Server kreira (ili, nakon odbijene kartice, ponovo koristi) Stripe PaymentIntent za narudzbu; iznos
  /// odredjuje on, klijent ga ne salje.
  Future<PaymentIntentInfo> createIntent(int orderId) async =>
      PaymentIntentInfo.fromJson(await _api.post('/api/payments/intent', body: {'orderId': orderId}) as JsonMap);
}
