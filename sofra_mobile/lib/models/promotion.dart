/// Mora se poklapati sa Sofra.API/Enums/DiscountType.cs.
enum DiscountType { percentage, fixedAmount }

class Promotion {
  const Promotion({
    required this.id,
    required this.name,
    required this.code,
    required this.discountType,
    required this.value,
    required this.menuCategoryName,
    required this.validTo,
    required this.minOrderAmount,
  });

  final int id;
  final String name;
  final String code;
  final DiscountType discountType;
  final double value;

  /// Kategorija na koju se popust odnosi (null = vazi za sve stavke).
  final String? menuCategoryName;
  final DateTime validTo;
  final double? minOrderAmount;

  factory Promotion.fromJson(Map<String, dynamic> json) => Promotion(
    id: json['id'] as int,
    name: json['name'] as String,
    code: json['code'] as String,
    discountType: DiscountType.values[json['discountType'] as int],
    value: (json['value'] as num).toDouble(),
    menuCategoryName: json['menuCategoryName'] as String?,
    validTo: DateTime.parse(json['validTo'] as String),
    minOrderAmount: (json['minOrderAmount'] as num?)?.toDouble(),
  );
}
