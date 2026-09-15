enum NewsStatus { draft, scheduled, published, expired }

class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.text,
    required this.imageUrl,
    required this.publishAt,
    required this.expiresAt,
    required this.isPublished,
    required this.sendPush,
    required this.createdById,
    required this.createdByName,
  });

  final int id;
  final String title;
  final String text;
  final String? imageUrl;
  final DateTime publishAt;
  final DateTime? expiresAt;
  final bool isPublished;
  final bool sendPush;
  final int createdById;
  final String createdByName;

  NewsStatus get status {
    if (!isPublished) return NewsStatus.draft;
    final now = DateTime.now();
    if (publishAt.isAfter(now)) return NewsStatus.scheduled;
    if (expiresAt != null && expiresAt!.isBefore(now)) return NewsStatus.expired;
    return NewsStatus.published;
  }

  factory NewsItem.fromJson(Map<String, dynamic> json) => NewsItem(
        id: json['id'] as int,
        title: json['title'] as String,
        text: json['text'] as String,
        imageUrl: json['imageUrl'] as String?,
        publishAt: DateTime.parse(json['publishAt'] as String),
        expiresAt: json['expiresAt'] == null ? null : DateTime.parse(json['expiresAt'] as String),
        isPublished: json['isPublished'] as bool,
        sendPush: json['sendPush'] as bool,
        createdById: json['createdById'] as int,
        createdByName: json['createdByName'] as String,
      );
}
