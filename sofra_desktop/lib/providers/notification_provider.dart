import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/notification_item.dart';
import '../models/notification_message.dart';
import '../services/api_client.dart';
import '../services/signalr_service.dart';

/// Brojac neprocitanih notifikacija za zvono u topbaru i lista notifikacija za panel.
/// Brojac se uzivo povecava na SignalR push, a lista se ponovo ucita sa servera kratko poslije
/// (Worker upisuje red u bazu nezavisno od push-a, pa tek tada ima Id i stanje "procitano").
class NotificationProvider extends ChangeNotifier {
  NotificationProvider({required this.apiClient, required this.signalRService}) {
    _subscription = signalRService.notifications.listen(_onPush);
  }

  static const pageSize = 15;
  static const _resyncDelay = Duration(milliseconds: 1500);

  final ApiClient apiClient;
  final SignalRService signalRService;
  StreamSubscription<NotificationMessage>? _subscription;
  Timer? _resyncTimer;

  int unreadCount = 0;

  List<NotificationItem> items = [];
  int page = 1;
  int totalCount = 0;
  bool unreadOnly = false;
  bool loading = false;
  String? error;
  bool _listLoaded = false;
  int _loadId = 0;

  int get totalPages => (totalCount / pageSize).ceil();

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

  Future<void> loadPage([int? newPage]) async {
    if (newPage != null) page = newPage;
    final loadId = ++_loadId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await apiClient.getPaged(
        '/api/notifications',
        NotificationItem.fromJson,
        query: {'page': page, 'pageSize': pageSize, if (unreadOnly) 'isRead': false},
      );
      if (loadId != _loadId) return;
      items = result.items;
      totalCount = result.totalCount;
      _listLoaded = true;
    } catch (e) {
      if (loadId != _loadId) return;
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju notifikacija.';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setUnreadOnly(bool value) {
    unreadOnly = value;
    return loadPage(1);
  }

  Future<void> markRead(NotificationItem item) async {
    await apiClient.put('/api/notifications/${item.id}/read');
    if (!item.isRead && unreadCount > 0) unreadCount--;
    if (unreadOnly) {
      await loadPage(items.length == 1 && page > 1 ? page - 1 : page);
    } else {
      items = [for (final entry in items) entry.id == item.id ? entry.asRead() : entry];
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    await apiClient.put('/api/notifications/read-all');
    unreadCount = 0;
    await loadPage(unreadOnly ? 1 : page);
  }

  void _onPush(NotificationMessage message) {
    unreadCount++;
    notifyListeners();
    _resyncTimer?.cancel();
    _resyncTimer = Timer(_resyncDelay, () async {
      await refreshUnreadCount();
      if (_listLoaded) await loadPage(1);
    });
  }

  void reset() {
    _resyncTimer?.cancel();
    unreadCount = 0;
    items = [];
    page = 1;
    totalCount = 0;
    unreadOnly = false;
    error = null;
    _listLoaded = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _resyncTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
