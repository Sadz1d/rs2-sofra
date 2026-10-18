import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/order_detail.dart';
import '../models/payment_status.dart';
import '../models/signalr_event.dart';
import '../services/order_service.dart';
import '../services/signalr_service.dart';

/// Stanje jedne narudzbe na ekranu pracenja. Promjene dolaze uzivo: SignalR `orderStatusChanged` (i notifikacije,
/// npr. potvrda placanja) pokrecu ponovno ucitavanje narudzbe sa servera, a kad se veza vrati nakon prekida, stanje se
/// povlaci iznova - tako se ne gubi nista sto se desilo dok je veze nije bilo. Dok je placanje u obradi (webhook jos
/// nije stigao) narudzba se povremeno provjerava i bez dogadjaja.
class OrderTrackingProvider extends ChangeNotifier {
  OrderTrackingProvider({
    required this.orderId,
    required this._orders,
    required SignalRService signalR,
    this.paymentPollInterval = const Duration(seconds: 3),
  }) : _signalR = signalR {
    _events = signalR.rawEvents.where(_concernsThisOrder).listen((_) => load(silent: true));
    signalR.status.addListener(_onConnectionChanged);
    _lastConnection = signalR.status.value;
  }

  final int orderId;
  final OrderService _orders;
  final SignalRService _signalR;
  final Duration paymentPollInterval;

  late final StreamSubscription<SignalREvent> _events;
  late RealtimeStatus _lastConnection;
  Timer? _paymentPoll;
  bool _disposed = false;

  OrderDetail? order;
  bool loading = true;

  /// Greska prvog ucitavanja (nema sta da se prikaze). Greska osvjezavanja ne brise vec prikazanu narudzbu.
  String? error;
  bool cancelling = false;

  /// Zasto otkazivanje nije uspjelo (server je odbio).
  String? actionError;

  /// Veza uzivo je prekinuta ili se ponovo uspostavlja - prikaz se osvjezava cim se veza vrati.
  bool get connectionLost =>
      _signalR.status.value == RealtimeStatus.disconnected || _signalR.status.value == RealtimeStatus.reconnecting;

  ValueListenable<RealtimeStatus> get connection => _signalR.status;

  bool _concernsThisOrder(SignalREvent event) {
    if (event.method == 'notificationReceived') return true;
    if (event.method != 'orderStatusChanged') return false;
    final data = event.data;
    return data is Map && data['orderId'] == orderId;
  }

  void _onConnectionChanged() {
    final current = _signalR.status.value;
    final reconnected = current == RealtimeStatus.connected && _lastConnection != RealtimeStatus.connected;
    _lastConnection = current;
    if (reconnected) load(silent: true);
    _notify();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      order = await _orders.byId(orderId);
      error = null;
    } on ApiException catch (e) {
      if (order == null) error = e.message;
    }
    loading = false;
    _schedulePaymentPoll();
    _notify();
  }

  Future<void> cancel() async {
    final current = order;
    if (current == null || !current.isCancellable || cancelling) return;
    cancelling = true;
    actionError = null;
    _notify();
    try {
      order = await _orders.cancel(current.id);
    } on ApiException catch (e) {
      actionError = e.message;
      await load(silent: true);
    }
    cancelling = false;
    _notify();
  }

  /// Dok je placanje Pending, povremeno pita server (webhook mijenja stanje bez ikakvog dogadjaja na huboveima narudzbi).
  void _schedulePaymentPoll() {
    final waiting = order?.paymentStatus == PaymentStatus.pending;
    if (!waiting) {
      _paymentPoll?.cancel();
      _paymentPoll = null;
    } else {
      _paymentPoll ??= Timer.periodic(paymentPollInterval, (_) => load(silent: true));
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _paymentPoll?.cancel();
    _events.cancel();
    _signalR.status.removeListener(_onConnectionChanged);
    super.dispose();
  }
}
