/// Mora se poklapati sa Sofra.API/Enums/InventoryTransactionType.cs.
enum InventoryTransactionType {
  inbound(0, 'Ulaz'),
  outbound(1, 'Izlaz'),
  writeOff(2, 'Otpis');

  const InventoryTransactionType(this.value, this.label);

  final int value;
  final String label;

  static InventoryTransactionType fromValue(int value) =>
      InventoryTransactionType.values.firstWhere((e) => e.value == value, orElse: () => InventoryTransactionType.inbound);
}

class InventoryTransaction {
  const InventoryTransaction({
    required this.id,
    required this.type,
    required this.quantity,
    required this.note,
    required this.orderId,
    required this.createdById,
    required this.createdByName,
    required this.createdAt,
  });

  final int id;
  final InventoryTransactionType type;
  final double quantity;
  final String? note;
  final int? orderId;
  final int createdById;
  final String createdByName;
  final DateTime createdAt;

  factory InventoryTransaction.fromJson(Map<String, dynamic> json) => InventoryTransaction(
        id: json['id'] as int,
        type: InventoryTransactionType.fromValue(json['type'] as int),
        quantity: (json['quantity'] as num).toDouble(),
        note: json['note'] as String?,
        orderId: json['orderId'] as int?,
        createdById: json['createdById'] as int,
        createdByName: json['createdByName'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

/// Kretanje zalihe u pregledu historije svih artikala (s artiklom, kategorijom i jedinicom mjere).
class InventoryMovement {
  const InventoryMovement({
    required this.id,
    required this.itemName,
    required this.categoryName,
    required this.unit,
    required this.type,
    required this.quantity,
    required this.note,
    required this.createdByName,
    required this.createdAt,
  });

  final int id;
  final String itemName;
  final String categoryName;
  final String unit;
  final InventoryTransactionType type;
  final double quantity;
  final String? note;
  final String createdByName;
  final DateTime createdAt;

  factory InventoryMovement.fromJson(Map<String, dynamic> json) => InventoryMovement(
        id: json['id'] as int,
        itemName: json['itemName'] as String,
        categoryName: json['categoryName'] as String,
        unit: json['unit'] as String,
        type: InventoryTransactionType.fromValue(json['type'] as int),
        quantity: (json['quantity'] as num).toDouble(),
        note: json['note'] as String?,
        createdByName: json['createdByName'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
