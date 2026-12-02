import 'dart:async';

import 'package:sofra_mobile/models/notification_message.dart';
import 'package:sofra_mobile/models/signalr_event.dart';
import 'package:sofra_mobile/services/signalr_service.dart';

/// SignalR bez mreze: samo broji pozive, da testovi auth toka ne otvaraju prave veze. Dogadjaji se ubacuju
/// kroz [events], kao da su stigli sa huba.
class FakeSignalRService extends SignalRService {
  FakeSignalRService() : super(accessTokenProvider: () async => '');

  int connectCalls = 0;
  int disconnectCalls = 0;
  final events = StreamController<SignalREvent>.broadcast();
  final pushes = StreamController<NotificationMessage>.broadcast();

  @override
  Stream<NotificationMessage> get notifications => pushes.stream;

  @override
  Stream<SignalREvent> get rawEvents => events.stream;

  @override
  Future<void> connect() async => connectCalls++;

  @override
  Future<void> disconnect() async => disconnectCalls++;
}
