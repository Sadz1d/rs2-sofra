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

/// Koliko recenzija ima pojedinu ocjenu.
class RatingBucket {
  const RatingBucket({required this.rating, required this.count});

  final int rating;
  final int count;

  factory RatingBucket.fromJson(Map<String, dynamic> json) =>
      RatingBucket(rating: json['rating'] as int, count: json['count'] as int);
}

/// Jelo medju najbolje ocijenjenima.
class TopRatedItem {
  const TopRatedItem({required this.name, required this.averageRating, required this.reviewCount});

  final String name;
  final double averageRating;
  final int reviewCount;

  factory TopRatedItem.fromJson(Map<String, dynamic> json) => TopRatedItem(
        name: json['menuItemName'] as String,
        averageRating: (json['averageRating'] as num).toDouble(),
        reviewCount: json['reviewCount'] as int,
      );
}

/// Zadovoljstvo gostiju: prosjek svih recenzija, distribucija ocjena i najbolje ocijenjena jela.
class ReviewSummary {
  const ReviewSummary({
    required this.averageRating,
    required this.reviewCount,
    required this.distribution,
    required this.topItems,
  });

  final double? averageRating;
  final int reviewCount;
  final List<RatingBucket> distribution;
  final List<TopRatedItem> topItems;

  factory ReviewSummary.fromJson(Map<String, dynamic> json) => ReviewSummary(
        averageRating: (json['averageRating'] as num?)?.toDouble(),
        reviewCount: json['reviewCount'] as int,
        distribution: (json['distribution'] as List<dynamic>)
            .map((e) => RatingBucket.fromJson(e as Map<String, dynamic>))
            .toList(),
        topItems: (json['topItems'] as List<dynamic>)
            .map((e) => TopRatedItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
