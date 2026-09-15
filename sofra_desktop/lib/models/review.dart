class Review {
  const Review({
    required this.id,
    required this.orderId,
    required this.userId,
    required this.userName,
    required this.menuItemId,
    required this.menuItemName,
    required this.rating,
    required this.comment,
    required this.reply,
    required this.repliedById,
    required this.repliedByName,
    required this.repliedAt,
    required this.createdAt,
  });

  final int id;
  final int orderId;
  final int userId;
  final String userName;
  final int? menuItemId;
  final String? menuItemName;
  final int rating;
  final String? comment;
  final String? reply;
  final int? repliedById;
  final String? repliedByName;
  final DateTime? repliedAt;
  final DateTime createdAt;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: json['id'] as int,
        orderId: json['orderId'] as int,
        userId: json['userId'] as int,
        userName: json['userName'] as String,
        menuItemId: json['menuItemId'] as int?,
        menuItemName: json['menuItemName'] as String?,
        rating: json['rating'] as int,
        comment: json['comment'] as String?,
        reply: json['reply'] as String?,
        repliedById: json['repliedById'] as int?,
        repliedByName: json['repliedByName'] as String?,
        repliedAt: json['repliedAt'] == null ? null : DateTime.parse(json['repliedAt'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
