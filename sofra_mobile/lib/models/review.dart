class Review {
  const Review({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.reply,
    required this.repliedAt,
    required this.createdAt,
  });

  final int id;

  /// Narudzba uz koju je recenzija data.
  final int orderId;
  final int? menuItemId;
  final String userName;
  final int rating;
  final String? comment;

  /// Odgovor menadzera na recenziju (null dok nije odgovoreno).
  final String? reply;
  final DateTime? repliedAt;
  final DateTime createdAt;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
    id: json['id'] as int,
    orderId: json['orderId'] as int,
    menuItemId: json['menuItemId'] as int?,
    userName: json['userName'] as String,
    rating: json['rating'] as int,
    comment: json['comment'] as String?,
    reply: json['reply'] as String?,
    repliedAt: json['repliedAt'] == null ? null : DateTime.parse(json['repliedAt'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
