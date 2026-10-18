import 'package:sofra_mobile/models/menu_item.dart';

/// JSON jela u obliku kakav vraca `GET /api/menu-items` (isti nazivi polja kao MenuItemResponse).
Map<String, dynamic> menuItemJson({
  int id = 1,
  String name = 'Ćevapi u somunu',
  bool isAvailable = true,
  double? avgRating = 4.8,
  int reviewCount = 124,
  String? imageUrl,
  List<Map<String, dynamic>> allergens = const [
    {'id': 1, 'name': 'Gluten'},
  ],
  List<Map<String, dynamic>> dietaryTags = const [],
  bool isFavorite = false,
}) => {
  'id': id,
  'name': name,
  'description': 'Domaći ćevapi od junetine',
  'price': 12.0,
  'imageUrl': imageUrl,
  'menuCategoryId': 5,
  'menuCategoryName': 'Roštilj',
  'servingPeriods': 6,
  'isAvailable': isAvailable,
  'avgRating': avgRating,
  'reviewCount': reviewCount,
  'allergens': allergens,
  'dietaryTags': dietaryTags,
  'isFavorite': isFavorite,
};

MenuItem testMenuItem({
  bool isAvailable = true,
  double? avgRating = 4.8,
  int reviewCount = 124,
  List<Map<String, dynamic>> allergens = const [
    {'id': 1, 'name': 'Gluten'},
  ],
  bool isFavorite = false,
}) => MenuItem.fromJson(
  menuItemJson(
    isAvailable: isAvailable,
    avgRating: avgRating,
    reviewCount: reviewCount,
    allergens: allergens,
    isFavorite: isFavorite,
  ),
);

Map<String, dynamic> pagedJson(List<Map<String, dynamic>> items, {int? totalCount, int page = 1, int pageSize = 20}) => {
  'items': items,
  'totalCount': totalCount ?? items.length,
  'page': page,
  'pageSize': pageSize,
};
