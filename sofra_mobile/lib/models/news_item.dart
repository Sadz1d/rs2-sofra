import '../utils/formatting.dart';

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

  /// Obavijest objavljena u zadnjih [newDays] dana nosi oznaku "Novo".
  static const newDays = 7;

  bool isNew({DateTime? now}) => (now ?? DateTime.now()).difference(publishAt.toLocal()).inDays < newDays;

  factory NewsItem.fromJson(Map<String, dynamic> json) => NewsItem(
    id: json['id'] as int,
    title: json['title'] as String,
    text: json['text'] as String,
    imageUrl: json['imageUrl'] as String?,
    publishAt: parseServerTime(json['publishAt'] as String),
  );
}
