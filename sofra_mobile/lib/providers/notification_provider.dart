import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/notification_message.dart';
import '../services/api_client.dart';
import '../services/signalr_service.dart';

/// Brojac neprocitanih notifikacija za zvono. Uzivo se povecava na SignalR push, a tacna vrijednost se ponovo
/// cita sa servera kratko poslije (Worker upisuje red u bazu nezavisno od push-a) i svaki put kad se veza
/// ponovo uspostavi (push-evi poslani u prekidu su propusteni). Isto odgodjeno uskladjivanje objavljuje se kroz
/// [synced], pa ekran s listom notifikacija ne mora sam pogadjati kad je red vec u bazi.
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required this.apiClient, required this.signalRService}) {
    _pushSubscription = signalRService.notifications.listen(_onPush);
    signalRService.status.addListener(_onConnectionChanged);
  }

  static const _resyncDelay = Duration(milliseconds: 1500);

  final ApiClient apiClient;
  final SignalRService signalRService;
  StreamSubscription<NotificationMessage>? _pushSubscription;
  final _synced = StreamController<void>.broadcast();
  Timer? _resyncTimer;

  int unreadCount = 0;

  /// Javlja da su serverski podaci o notifikacijama spremni za ponovno citanje (poslije push-a ili ponovnog spajanja).
  Stream<void> get synced => _synced.stream;

  Future<void> refreshUnreadCount() async {
    try {
      final result = await apiClient.get('/api/notifications', query: {'isRead': false, 'pageSize': 1}) as JsonMap;
      unreadCount = result['totalCount'] as int;
      notifyListeners();
    } on ApiException {
      // Brojac nije kritican za rad ekrana - ostaje zadnja poznata vrijednost.
      return;
    }
  }

  void _onPush(NotificationMessage message) {
    unreadCount++;
    notifyListeners();
    _resyncTimer?.cancel();
    _resyncTimer = Timer(_resyncDelay, _resync);
  }

  void _onConnectionChanged() {
    if (signalRService.status.value == RealtimeStatus.connected) _resync();
  }

  Future<void> _resync() {
    _synced.add(null);
    return refreshUnreadCount();
  }

  void reset() {
    _resyncTimer?.cancel();
    unreadCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _resyncTimer?.cancel();
    _pushSubscription?.cancel();
    _synced.close();
    signalRService.status.removeListener(_onConnectionChanged);
    super.dispose();
  }
}
