import 'notification_type.dart';

/// Payload dogadjaja "notificationReceived" sa NotificationHub-a (NotificationPushMessage na API strani).
/// Nema Id ni IsRead - upisani red dolazi tek kad se lista ponovo ucita sa servera.
class NotificationMessage {
  const NotificationMessage({
    required this.title,
    required this.text,
    required this.type,
    required this.createdAt,
    this.referenceId,
  });

  final String title;
  final String text;
  final NotificationType type;
  final int? referenceId;
  final DateTime createdAt;

  factory NotificationMessage.fromJson(Map<String, dynamic> json) => NotificationMessage(
        title: json['title'] as String,
        text: json['text'] as String,
        type: NotificationType.fromName(json['type'] as String),
        referenceId: json['referenceId'] as int?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
