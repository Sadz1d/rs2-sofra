import '../utils/formatting.dart';
import 'order_status.dart';
import 'order_type.dart';

/// Sazetak narudzbe iz liste (`OrderListItemResponse`): dovoljno za karticu u historiji i narudzbu u toku.
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.number,
    required this.type,
    required this.status,
    required this.tableNumber,
    required this.total,
    required this.isPaid,
    required this.itemCount,
    required this.createdAt,
  });

  final int id;
  final String number;
  final OrderType type;
  final OrderStatus status;
  final int? tableNumber;
  final double total;
  final bool isPaid;
  final int itemCount;
  final DateTime createdAt;

  /// "Sto 7" za narudzbu za stolom, inace tip narudzbe ("Za ponijeti").
  String get placeLabel => type == OrderType.dineIn && tableNumber != null ? 'Sto $tableNumber' : type.label;

  factory OrderSummary.fromJson(Map<String, dynamic> json) => OrderSummary(
    id: json['id'] as int,
    number: json['number'] as String,
    type: OrderType.values[json['type'] as int],
    status: OrderStatus.values[json['status'] as int],
    tableNumber: json['diningTableNumber'] as int?,
    total: (json['total'] as num).toDouble(),
    isPaid: json['isPaid'] as bool,
    itemCount: json['itemCount'] as int,
    createdAt: parseServerTime(json['createdAt'] as String),
  );
}
