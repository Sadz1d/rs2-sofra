class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    required this.inventoryCategoryId,
    required this.inventoryCategoryName,
    required this.unitOfMeasureId,
    required this.unitOfMeasureName,
    required this.unitOfMeasureAbbreviation,
    required this.quantity,
    required this.minQuantity,
    required this.unitCost,
    required this.isLowStock,
    required this.isActive,
  });

  final int id;
  final String name;
  final int inventoryCategoryId;
  final String inventoryCategoryName;
  final int unitOfMeasureId;
  final String unitOfMeasureName;
  final String unitOfMeasureAbbreviation;
  final double quantity;
  final double minQuantity;
  final double? unitCost;
  final bool isLowStock;
  final bool isActive;

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
        id: json['id'] as int,
        name: json['name'] as String,
        inventoryCategoryId: json['inventoryCategoryId'] as int,
        inventoryCategoryName: json['inventoryCategoryName'] as String,
        unitOfMeasureId: json['unitOfMeasureId'] as int,
        unitOfMeasureName: json['unitOfMeasureName'] as String,
        unitOfMeasureAbbreviation: json['unitOfMeasureAbbreviation'] as String,
        quantity: (json['quantity'] as num).toDouble(),
        minQuantity: (json['minQuantity'] as num).toDouble(),
        unitCost: (json['unitCost'] as num?)?.toDouble(),
        isLowStock: json['isLowStock'] as bool,
        isActive: json['isActive'] as bool,
      );
}
