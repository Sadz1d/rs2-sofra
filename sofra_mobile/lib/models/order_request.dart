import 'order_type.dart';

/// Tijelo `POST /api/orders` i `POST /api/orders/quote` (`PlaceOrderRequest`). Salje se samo ono sto je gost
/// izabrao - cijene i iznose uvijek racuna server.
class OrderRequest {
  const OrderRequest({required this.type, required this.items, this.tableCode, this.promoCode, this.note});

  final OrderType type;
  final List<OrderRequestLine> items;

  /// QR kod stola; obavezan za narudzbu za stolom, a za ponijeti se ne salje.
  final String? tableCode;
  final String? promoCode;
  final String? note;

  Map<String, dynamic> toJson() => {
    'type': type.value,
    'tableCode': tableCode,
    'promoCode': promoCode,
    'note': note,
    'items': items.map((line) => line.toJson()).toList(),
  };
}

class OrderRequestLine {
  const OrderRequestLine({required this.menuItemId, required this.quantity, this.note});

  final int menuItemId;
  final int quantity;
  final String? note;

  Map<String, dynamic> toJson() => {'menuItemId': menuItemId, 'quantity': quantity, 'note': note};
}
