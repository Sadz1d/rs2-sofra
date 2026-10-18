import 'order_status.dart';

/// Sazetak narudzbe iz liste (`OrderListItemResponse`): dovoljno za karticu narudzbe u toku.
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.number,
    required this.status,
    required this.total,
    required this.itemCount,
    required this.createdAt,
  });

  final int id;
  final String number;
  final OrderStatus status;
  final double total;
  final int itemCount;
  final DateTime createdAt;

  factory OrderSummary.fromJson(Map<String, dynamic> json) => OrderSummary(
    id: json['id'] as int,
    number: json['number'] as String,
    status: OrderStatus.values[json['status'] as int],
    total: (json['total'] as num).toDouble(),
    itemCount: json['itemCount'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
