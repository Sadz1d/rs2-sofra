import '../models/app_notification.dart';
import '../models/paged_result.dart';
import 'api_client.dart';

class NotificationService {
  NotificationService(this._api);

  final ApiClient _api;

  /// Notifikacije prijavljenog gosta, najnovije prve; server vraca iskljucivo njegove.
  Future<PagedResult<AppNotification>> list(int page, int pageSize, {bool unreadOnly = false}) => _api.getPaged(
    '/api/notifications',
    AppNotification.fromJson,
    query: {if (unreadOnly) 'isRead': false, 'page': page, 'pageSize': pageSize},
  );

  Future<void> markRead(int id) => _api.put('/api/notifications/$id/read');

  Future<void> markAllRead() => _api.put('/api/notifications/read-all');
}
