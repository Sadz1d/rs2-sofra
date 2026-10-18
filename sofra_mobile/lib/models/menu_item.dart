import 'lookup_option.dart';
import 'serving_period.dart';

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.menuCategoryId,
    required this.menuCategoryName,
    required this.servingPeriods,
    required this.isAvailable,
    required this.avgRating,
    required this.reviewCount,
    required this.allergens,
    required this.dietaryTags,
    required this.isFavorite,
  });

  final int id;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final int menuCategoryId;
  final String menuCategoryName;
  final List<ServingPeriod> servingPeriods;
  final bool isAvailable;
  final double? avgRating;
  final int reviewCount;
  final List<LookupOption> allergens;
  final List<LookupOption> dietaryTags;

  /// Stanje koje je server izracunao pri dohvatu; zivo stanje srca vodi [FavoritesProvider].
  final bool isFavorite;

  factory MenuItem.fromJson(Map<String, dynamic> json) => MenuItem(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    price: (json['price'] as num).toDouble(),
    imageUrl: json['imageUrl'] as String?,
    menuCategoryId: json['menuCategoryId'] as int,
    menuCategoryName: json['menuCategoryName'] as String,
    servingPeriods: ServingPeriod.fromBitmask(json['servingPeriods'] as int),
    isAvailable: json['isAvailable'] as bool,
    avgRating: (json['avgRating'] as num?)?.toDouble(),
    reviewCount: json['reviewCount'] as int,
    allergens: _lookups(json['allergens']),
    dietaryTags: _lookups(json['dietaryTags']),
    isFavorite: json['isFavorite'] as bool,
  );

  static List<LookupOption> _lookups(dynamic json) =>
      (json as List<dynamic>).map((e) => LookupOption.fromJson(e as Map<String, dynamic>)).toList();
}
