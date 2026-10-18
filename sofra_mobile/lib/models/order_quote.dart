/// Rekapitulacija narudzbe kako je izracuna server (`POST /api/orders/quote`). Klijent nikad ne racuna iznose -
/// prikazuje tacno ove vrijednosti.
class OrderQuote {
  const OrderQuote({
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.taxRatePercent,
    required this.promotionCode,
    required this.items,
  });

  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final double taxRatePercent;

  /// Kod koji je server primijenio; null ako nijedan nije poslan.
  final String? promotionCode;
  final List<QuoteLine> items;

  QuoteLine? lineFor(int menuItemId) {
    for (final line in items) {
      if (line.menuItemId == menuItemId) return line;
    }
    return null;
  }

  factory OrderQuote.fromJson(Map<String, dynamic> json) => OrderQuote(
    subtotal: (json['subtotal'] as num).toDouble(),
    discount: (json['discount'] as num).toDouble(),
    tax: (json['tax'] as num).toDouble(),
    total: (json['total'] as num).toDouble(),
    taxRatePercent: (json['taxRatePercent'] as num).toDouble(),
    promotionCode: json['promotionCode'] as String?,
    items: (json['items'] as List<dynamic>).map((e) => QuoteLine.fromJson(e as Map<String, dynamic>)).toList(),
  );
}

class QuoteLine {
  const QuoteLine({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final int menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double lineTotal;

  factory QuoteLine.fromJson(Map<String, dynamic> json) => QuoteLine(
    menuItemId: json['menuItemId'] as int,
    name: json['menuItemName'] as String,
    quantity: json['quantity'] as int,
    unitPrice: (json['unitPrice'] as num).toDouble(),
    lineTotal: (json['lineTotal'] as num).toDouble(),
  );
}
