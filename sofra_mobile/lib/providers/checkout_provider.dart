import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/order_detail.dart';
import '../models/order_request.dart';
import '../models/payment_intent.dart';
import '../models/payment_status.dart';
import '../services/card_payment_gateway.dart';
import '../services/order_service.dart';
import '../services/payment_service.dart';

enum PayMethod {
  card('Kartica', 'Sigurno plaćanje putem Stripe-a'),
  cash('Gotovina', 'Plaćate osoblju restorana');

  const PayMethod(this.label, this.description);

  final String label;
  final String description;
}

enum CheckoutPhase {
  /// Gost bira nacin placanja.
  choosing,

  /// Narudzba se salje serveru.
  placingOrder,

  /// Server priprema Stripe placanje, pa se otvara forma za karticu.
  startingCard,
  cardSheet,

  /// SDK je predao placanje; ceka se da server potvrdi (webhook) da je Succeeded ili Failed.
  confirming,
  paid,

  /// Gotovina: narudzba je kreirana, naplacuje osoblje.
  cashPlaced,

  /// Kartica nije prosla ili je gost odustao; narudzba postoji i nudi se ponovni pokusaj, gotovina ili otkazivanje.
  cardNotCompleted,

  /// Potvrda placanja nije stigla u predvidjenom roku (webhook kasni) - ishod jos nije poznat.
  confirmationDelayed,
  cancelled,
}

/// Tok narucivanja i placanja: kreira narudzbu (ako vec ne postoji), vodi izbor kartica/gotovina i - za karticu -
/// ceka da SERVER potvrdi placanje. Odgovoru SDK-a se ne vjeruje: "uspjesno" se prikazuje tek kad narudzba stigne sa
/// statusom placanja Succeeded, "neuspjesno" kad je Failed.
class CheckoutProvider extends ChangeNotifier {
  CheckoutProvider({
    required this._orders,
    required this._payments,
    required this._gateway,
    this.request,
    this.onOrderPlaced,
    this.pollInterval = const Duration(milliseconds: 1500),
    this.maxPolls = 40,
  });

  final OrderService _orders;
  final PaymentService _payments;
  final CardPaymentGateway _gateway;

  /// Narudzba koju treba kreirati (tok iz korpe); null kad se placa vec postojeca narudzba.
  final OrderRequest? request;

  /// Poziva se cim server prihvati narudzbu - korpa se tada prazni, jer je narudzba vec poslana.
  final Future<void> Function()? onOrderPlaced;

  final Duration pollInterval;

  /// Koliko puta se provjerava stanje placanja prije nego sto se prijavi da potvrda kasni (~60 s uz zadano).
  final int maxPolls;

  bool _disposed = false;

  CheckoutPhase phase = CheckoutPhase.choosing;
  late PayMethod method = _gateway.isConfigured ? PayMethod.card : PayMethod.cash;
  OrderDetail? order;

  /// Greska koja se prikazuje uz trenutni korak (narudzba odbijena, otkazivanje nije uspjelo...).
  String? error;

  /// Zasto kartica nije dovrsena (odbijena kartica, odustajanje, greska servera).
  String? cardProblem;

  bool get cardAvailable => _gateway.isConfigured;

  /// Zauzet korak koji se ne smije prekidati (povratak/zatvaranje je onemogucen).
  bool get busy => switch (phase) {
    CheckoutPhase.placingOrder ||
    CheckoutPhase.startingCard ||
    CheckoutPhase.cardSheet ||
    CheckoutPhase.confirming => true,
    _ => false,
  };

  /// Za postojecu narudzbu: ucitava je da bi se znao iznos, status placanja i dozvoljene akcije.
  Future<void> loadOrder(int orderId) async {
    try {
      order = await _orders.byId(orderId);
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    _notify();
  }

  void selectMethod(PayMethod value) {
    if (value == PayMethod.card && !cardAvailable) return;
    method = value;
    _notify();
  }

  /// Gost je potvrdio: kreira narudzbu ako treba, pa ide na kartico ili gotovinu.
  Future<void> submit() async {
    if (busy) return;
    error = null;

    if (order == null) {
      final request = this.request;
      if (request == null) return;
      _setPhase(CheckoutPhase.placingOrder);
      try {
        order = await _orders.create(request);
      } on ApiException catch (e) {
        error = e.message;
        _setPhase(CheckoutPhase.choosing);
        return;
      }
      await onOrderPlaced?.call();
    }

    if (method == PayMethod.cash) {
      _setPhase(CheckoutPhase.cashPlaced);
    } else {
      await _payByCard();
    }
  }

  /// Ponovni pokusaj kartice nakon neuspjeha ili odustajanja.
  Future<void> retryCard() => _payByCard();

  /// Gost je odustao od kartice i placa gotovinom: narudzba ostaje, naplacuje osoblje.
  void switchToCash() {
    method = PayMethod.cash;
    cardProblem = null;
    _setPhase(CheckoutPhase.cashPlaced);
  }

  /// Ponovo pita server za ishod placanja (kad je potvrda kasnila).
  Future<void> checkAgain() => _awaitConfirmation();

  Future<void> cancelOrder() async {
    final current = order;
    if (current == null || !current.isCancellable) return;
    error = null;
    try {
      order = await _orders.cancel(current.id);
      _setPhase(CheckoutPhase.cancelled);
    } on ApiException catch (e) {
      error = e.message;
      await _refreshOrder();
      _notify();
    }
  }

  Future<void> _payByCard() async {
    final current = order!;
    cardProblem = null;
    error = null;
    _setPhase(CheckoutPhase.startingCard);

    final PaymentIntentInfo intent;
    try {
      intent = await _payments.createIntent(current.id);
    } on ApiException catch (e) {
      await _failCard(e.message);
      return;
    }

    _setPhase(CheckoutPhase.cardSheet);
    final result = await _gateway.pay(clientSecret: intent.clientSecret);
    if (_disposed) return;

    switch (result) {
      case CardPaymentCompleted():
        await _awaitConfirmation();
      case CardPaymentCanceled():
        await _failCard('Plaćanje je prekinuto. Narudžba je kreirana, ali još nije plaćena.');
      case CardPaymentFailed(:final message):
        await _failCard(message);
    }
  }

  Future<void> _awaitConfirmation() async {
    final current = order!;
    _setPhase(CheckoutPhase.confirming);

    for (var attempt = 0; attempt < maxPolls; attempt++) {
      try {
        final fresh = await _orders.byId(current.id);
        if (_disposed) return;
        order = fresh;
        if (fresh.isPaid || fresh.paymentStatus == PaymentStatus.succeeded) {
          _setPhase(CheckoutPhase.paid);
          return;
        }
        if (fresh.paymentStatus == PaymentStatus.failed) {
          await _failCard('Banka je odbila plaćanje karticom.');
          return;
        }
      } on ApiException {
        // Privremen prekid veze ne znaci neuspjeh placanja - nastavlja se provjera.
      }
      await Future<void>.delayed(pollInterval);
      if (_disposed) return;
    }
    _setPhase(CheckoutPhase.confirmationDelayed);
  }

  Future<void> _failCard(String message) async {
    cardProblem = message;
    await _refreshOrder();
    _setPhase(CheckoutPhase.cardNotCompleted);
  }

  Future<void> _refreshOrder() async {
    final current = order;
    if (current == null) return;
    try {
      order = await _orders.byId(current.id);
    } on ApiException {
      // Stari podaci ostaju; dugme za otkazivanje ionako zavisi od posljednjeg poznatog stanja.
    }
  }

  void _setPhase(CheckoutPhase value) {
    phase = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
