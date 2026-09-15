class MenuItemIngredient {
  const MenuItemIngredient({
    required this.inventoryItemId,
    required this.inventoryItemName,
    required this.quantity,
    required this.unitAbbreviation,
  });

  final int inventoryItemId;
  final String inventoryItemName;
  final double quantity;
  final String unitAbbreviation;

  factory MenuItemIngredient.fromJson(Map<String, dynamic> json) => MenuItemIngredient(
        inventoryItemId: json['inventoryItemId'] as int,
        inventoryItemName: json['inventoryItemName'] as String,
        quantity: (json['quantity'] as num).toDouble(),
        unitAbbreviation: json['unitAbbreviation'] as String,
      );
}
