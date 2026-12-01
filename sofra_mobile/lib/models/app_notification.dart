import '../utils/formatting.dart';
import 'notification_type.dart';

/// Notifikacija iz liste (`NotificationResponse`). [referenceId] je Id zapisa na koji se odnosi: narudzba za
/// notifikacije o narudzbi i placanju, rezervacija za notifikacije o rezervaciji.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.text,
    required this.type,
    required this.referenceId,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String text;
  final NotificationType type;
  final int? referenceId;
  final bool isRead;
  final DateTime createdAt;

  AppNotification asRead() => AppNotification(
    id: id,
    title: title,
    text: text,
    type: type,
    referenceId: referenceId,
    isRead: true,
    createdAt: createdAt,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'] as int,
    title: json['title'] as String,
    text: json['text'] as String,
    type: NotificationType.fromValue(json['type'] as int),
    referenceId: json['referenceId'] as int?,
    isRead: json['isRead'] as bool,
    createdAt: parseServerTime(json['createdAt'] as String),
  );
}
