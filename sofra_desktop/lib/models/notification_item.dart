import 'notification_type.dart';

/// Jedan red iz GET /api/notifications.
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.text,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String text;
  final NotificationType type;
  final bool isRead;
  final DateTime createdAt;

  NotificationItem asRead() => NotificationItem(
        id: id,
        title: title,
        text: text,
        type: type,
        isRead: true,
        createdAt: createdAt,
      );

  factory NotificationItem.fromJson(Map<String, dynamic> json) => NotificationItem(
        id: json['id'] as int,
        title: json['title'] as String,
        text: json['text'] as String,
        type: NotificationType.fromValue(json['type'] as int),
        isRead: json['isRead'] as bool,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
