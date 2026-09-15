/// Mora se poklapati sa Sofra.API/Enums/DiscountType.cs.
enum DiscountType {
  percentage(0, 'Procenat (%)'),
  fixedAmount(1, 'Fiksni iznos (KM)');

  const DiscountType(this.value, this.label);

  final int value;
  final String label;

  static DiscountType fromValue(int value) => DiscountType.values.firstWhere((e) => e.value == value, orElse: () => DiscountType.percentage);
}

/// Mora se poklapati sa Sofra.API/Enums/PromotionScope.cs.
enum PromotionScope {
  allItems(0, 'Sve stavke menija'),
  category(1, 'Kategorija'),
  firstOrder(2, 'Prva narudžba');

  const PromotionScope(this.value, this.label);

  final int value;
  final String label;

  static PromotionScope fromValue(int value) => PromotionScope.values.firstWhere((e) => e.value == value, orElse: () => PromotionScope.allItems);
}

class Promotion {
  const Promotion({
    required this.id,
    required this.name,
    required this.code,
    required this.discountType,
    required this.value,
    required this.scope,
    required this.menuCategoryId,
    required this.menuCategoryName,
    required this.validFrom,
    required this.validTo,
    required this.maxUses,
    required this.usedCount,
    required this.minOrderAmount,
    required this.isActive,
  });

  final int id;
  final String name;
  final String code;
  final DiscountType discountType;
  final double value;
  final PromotionScope scope;
  final int? menuCategoryId;
  final String? menuCategoryName;
  final DateTime validFrom;
  final DateTime validTo;
  final int? maxUses;
  final int usedCount;
  final double? minOrderAmount;
  final bool isActive;

  bool get isExpired => validTo.isBefore(DateTime.now());
  bool get isScheduled => validFrom.isAfter(DateTime.now());
  bool get isCurrentlyValid =>
      isActive && !isExpired && !isScheduled && (maxUses == null || usedCount < maxUses!);

  factory Promotion.fromJson(Map<String, dynamic> json) => Promotion(
        id: json['id'] as int,
        name: json['name'] as String,
        code: json['code'] as String,
        discountType: DiscountType.fromValue(json['discountType'] as int),
        value: (json['value'] as num).toDouble(),
        scope: PromotionScope.fromValue(json['scope'] as int),
        menuCategoryId: json['menuCategoryId'] as int?,
        menuCategoryName: json['menuCategoryName'] as String?,
        validFrom: DateTime.parse(json['validFrom'] as String),
        validTo: DateTime.parse(json['validTo'] as String),
        maxUses: json['maxUses'] as int?,
        usedCount: json['usedCount'] as int,
        minOrderAmount: (json['minOrderAmount'] as num?)?.toDouble(),
        isActive: json['isActive'] as bool,
      );
}
