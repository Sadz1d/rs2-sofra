import 'package:sofra_mobile/services/signalr_service.dart';

/// SignalR bez mreze: samo broji pozive, da testovi auth toka ne otvaraju prave veze.
class FakeSignalRService extends SignalRService {
  FakeSignalRService() : super(accessTokenProvider: () async => '');

  int connectCalls = 0;
  int disconnectCalls = 0;

  @override
  Future<void> connect() async => connectCalls++;

  @override
  Future<void> disconnect() async => disconnectCalls++;
}
