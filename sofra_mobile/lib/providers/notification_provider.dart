import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/notification_message.dart';
import '../services/api_client.dart';
import '../services/signalr_service.dart';

/// Brojac neprocitanih notifikacija za zvono. Uzivo se povecava na SignalR push, a tacna vrijednost se ponovo
/// cita sa servera kratko poslije (Worker upisuje red u bazu nezavisno od push-a) i svaki put kad se veza
/// ponovo uspostavi (push-evi poslani u prekidu su propusteni).
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required this.apiClient, required this.signalRService}) {
    _pushSubscription = signalRService.notifications.listen(_onPush);
    signalRService.status.addListener(_onConnectionChanged);
  }

  static const _resyncDelay = Duration(milliseconds: 1500);

  final ApiClient apiClient;
  final SignalRService signalRService;
  StreamSubscription<NotificationMessage>? _pushSubscription;
  Timer? _resyncTimer;

  int unreadCount = 0;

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
    _resyncTimer = Timer(_resyncDelay, refreshUnreadCount);
  }

  void _onConnectionChanged() {
    if (signalRService.status.value == RealtimeStatus.connected) refreshUnreadCount();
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
    signalRService.status.removeListener(_onConnectionChanged);
    super.dispose();
  }
}
