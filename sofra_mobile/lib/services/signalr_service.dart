import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../models/notification_message.dart';
import '../models/signalr_event.dart';
import 'api_client.dart';

enum RealtimeStatus { disconnected, connecting, connected, reconnecting }

/// Spaja se na /hubs/notifications i /hubs/orders i izlaze tokove dogadjaja preko stream-ova - ekrani se
/// pretplacuju na njih, ne spajaju se sami na hub. Token se cita dinamicki pri svakom (ponovnom) spajanju,
/// a kad biblioteka odustane od automatskog reconnecta, servis sam nastavlja pokusavati dok se ne pozove [disconnect].
class SignalRService {
  SignalRService({required this.accessTokenProvider});

  /// Vraca vazeci access token (osvjezava ga ako uskoro istice) - vidi ApiClient.validAccessToken.
  final Future<String> Function() accessTokenProvider;

  /// Poslije ovih pauza (ms) biblioteka odustaje; zatim preuzima [_restartDelay] petlja.
  static const _reconnectDelays = [0, 2000, 5000, 10000, 30000];
  static const _restartDelay = Duration(seconds: 30);

  static const _notificationsHub = 'notifications';
  static const _ordersHub = 'orders';

  final Map<String, HubConnection> _hubs = {};
  final Map<String, RealtimeStatus> _hubStatuses = {};
  Timer? _restartTimer;
  bool _wanted = false;

  /// Zbirno stanje oba huba - UI ga prikazuje, a provideri ga koriste da ponovo ucitaju propustene podatke.
  final ValueNotifier<RealtimeStatus> status = ValueNotifier(RealtimeStatus.disconnected);

  final _notificationsController = StreamController<NotificationMessage>.broadcast();
  Stream<NotificationMessage> get notifications => _notificationsController.stream;

  final _rawEventsController = StreamController<SignalREvent>.broadcast();

  /// Sirovi tok sa oba huba - provideri se pretplacuju na njega i filtriraju po hubu i metodi.
  Stream<SignalREvent> get rawEvents => _rawEventsController.stream;

  Future<void> connect() async {
    await disconnect();
    _wanted = true;

    final notificationHub = _build(_notificationsHub);
    notificationHub.on('notificationReceived', (arguments) {
      if (arguments == null || arguments.isEmpty) return;
      final message = NotificationMessage.fromJson(arguments[0] as Map<String, dynamic>);
      _notificationsController.add(message);
      _rawEventsController.add(SignalREvent(hub: _notificationsHub, method: 'notificationReceived', data: message));
    });

    // Gost od OrderHub-a dobija samo promjenu statusa vlastite narudzbe (grupa "user:{id}").
    final orderHub = _build(_ordersHub);
    orderHub.on('orderStatusChanged', (arguments) {
      final data = (arguments != null && arguments.isNotEmpty) ? arguments[0] : null;
      _rawEventsController.add(SignalREvent(hub: _ordersHub, method: 'orderStatusChanged', data: data));
    });

    await Future.wait([_start(_notificationsHub), _start(_ordersHub)]);
  }

  HubConnection _build(String hub) {
    final connection = HubConnectionBuilder()
        .withUrl(
          '${ApiClient.baseUrl}/hubs/$hub',
          options: HttpConnectionOptions(accessTokenFactory: accessTokenProvider),
        )
        .withAutomaticReconnect(retryDelays: _reconnectDelays)
        .build();

    // Zatvaranje stare veze (odjava, nova prijava) ne smije mijenjati stanje nove.
    void report(RealtimeStatus value) {
      if (_hubs[hub] == connection) _setHubStatus(hub, value);
    }

    connection.onreconnecting(({error}) => report(RealtimeStatus.reconnecting));
    connection.onreconnected(({connectionId}) => report(RealtimeStatus.connected));
    connection.onclose(({error}) {
      report(RealtimeStatus.disconnected);
      if (_hubs[hub] == connection) _scheduleRestart();
    });

    _hubs[hub] = connection;
    _hubStatuses[hub] = RealtimeStatus.disconnected;
    return connection;
  }

  Future<void> _start(String hub) async {
    final connection = _hubs[hub];
    if (connection == null) return;
    _setHubStatus(hub, RealtimeStatus.connecting);
    try {
      await connection.start();
      if (_hubs[hub] == connection) _setHubStatus(hub, RealtimeStatus.connected);
    } catch (error) {
      debugPrint('SignalR: spajanje na hub "$hub" nije uspjelo: $error');
      if (_hubs[hub] == connection) {
        _setHubStatus(hub, RealtimeStatus.disconnected);
        _scheduleRestart();
      }
    }
  }

  /// Hub koji je potpuno pao (server nedostupan duze od [_reconnectDelays]) ponovo se pokusava dizati
  /// svakih [_restartDelay] sve dok korisnik ne pozove [disconnect] (odjava).
  void _scheduleRestart() {
    if (!_wanted || (_restartTimer?.isActive ?? false)) return;
    _restartTimer = Timer(_restartDelay, () async {
      final dropped = [
        for (final entry in _hubs.entries)
          if (_hubStatuses[entry.key] == RealtimeStatus.disconnected) entry.key,
      ];
      await Future.wait([for (final hub in dropped) _start(hub)]);
    });
  }

  void _setHubStatus(String hub, RealtimeStatus value) {
    _hubStatuses[hub] = value;
    final all = _hubStatuses.values;
    if (all.isEmpty || all.every((s) => s == RealtimeStatus.disconnected)) {
      status.value = RealtimeStatus.disconnected;
    } else if (all.every((s) => s == RealtimeStatus.connected)) {
      status.value = RealtimeStatus.connected;
    } else if (all.any((s) => s == RealtimeStatus.reconnecting)) {
      status.value = RealtimeStatus.reconnecting;
    } else {
      status.value = RealtimeStatus.connecting;
    }
  }

  /// Prekida obje veze i zaustavlja pokusaje ponovnog spajanja (odjava).
  Future<void> disconnect() async {
    _wanted = false;
    _restartTimer?.cancel();
    final connections = _hubs.values.toList();
    _hubs.clear();
    _hubStatuses.clear();
    status.value = RealtimeStatus.disconnected;
    await Future.wait([for (final connection in connections) connection.stop()]);
  }

  void dispose() {
    disconnect();
    status.dispose();
    _notificationsController.close();
    _rawEventsController.close();
  }
}
