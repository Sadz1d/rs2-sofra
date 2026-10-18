import 'menu_item.dart';

/// Jedna stavka korpe. Naziv, slika i cijena su snimak iz trenutka dodavanja (korpa zivi lokalno); stvarnu cijenu
/// uvijek odredjuje server pri provjeri iznosa i kreiranju narudzbe.
class CartLine {
  const CartLine({
    required this.menuItemId,
    required this.name,
    required this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    this.note,
  });

  final int menuItemId;
  final String name;
  final String? imageUrl;
  final double unitPrice;
  final int quantity;
  final String? note;

  /// Isto jelo s drugom napomenom je zasebna stavka ("bez luka" i "s lukom"), pa se spajaju samo jednake.
  String get key => '$menuItemId|${note ?? ''}';

  factory CartLine.forItem(MenuItem item, {required int quantity, String? note}) => CartLine(
    menuItemId: item.id,
    name: item.name,
    imageUrl: item.imageUrl,
    unitPrice: item.price,
    quantity: quantity,
    note: normalizeNote(note),
  );

  CartLine copyWith({int? quantity, double? unitPrice, String? name, String? imageUrl}) => CartLine(
    menuItemId: menuItemId,
    name: name ?? this.name,
    imageUrl: imageUrl ?? this.imageUrl,
    unitPrice: unitPrice ?? this.unitPrice,
    quantity: quantity ?? this.quantity,
    note: note,
  );

  /// Prazna napomena i napomena od samih razmaka znace "bez napomene".
  static String? normalizeNote(String? note) {
    final trimmed = note?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  factory CartLine.fromJson(Map<String, dynamic> json) => CartLine(
    menuItemId: json['menuItemId'] as int,
    name: json['name'] as String,
    imageUrl: json['imageUrl'] as String?,
    unitPrice: (json['unitPrice'] as num).toDouble(),
    quantity: json['quantity'] as int,
    note: json['note'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'menuItemId': menuItemId,
    'name': name,
    'imageUrl': imageUrl,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'note': note,
  };
}
