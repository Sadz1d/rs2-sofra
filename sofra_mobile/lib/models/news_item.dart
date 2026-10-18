class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.text,
    required this.imageUrl,
    required this.publishAt,
  });

  final int id;
  final String title;
  final String text;
  final String? imageUrl;
  final DateTime publishAt;

  factory NewsItem.fromJson(Map<String, dynamic> json) => NewsItem(
    id: json['id'] as int,
    title: json['title'] as String,
    text: json['text'] as String,
    imageUrl: json['imageUrl'] as String?,
    publishAt: DateTime.parse(json['publishAt'] as String),
  );
}
