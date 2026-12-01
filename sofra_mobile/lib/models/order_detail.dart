import '../utils/formatting.dart';
import 'order_status.dart';
import 'order_type.dart';
import 'payment_status.dart';

/// Jedan status u koji server dozvoljava da se narudzba prevede upravo sada (vec provjereno naspram uloge,
/// vlasnistva i placanja) - dugmad na ekranu se crtaju iskljucivo iz ove liste.
class AllowedTransition {
  const AllowedTransition({required this.status, required this.label});

  final OrderStatus status;
  final String label;

  factory AllowedTransition.fromJson(Map<String, dynamic> json) =>
      AllowedTransition(status: OrderStatus.values[json['status'] as int], label: json['label'] as String);
}

class OrderLine {
  const OrderLine({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.note,
  });

  final int menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final String? note;

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
    menuItemId: json['menuItemId'] as int,
    name: json['menuItemName'] as String,
    quantity: json['quantity'] as int,
    unitPrice: (json['unitPrice'] as num).toDouble(),
    lineTotal: (json['lineTotal'] as num).toDouble(),
    note: json['note'] as String?,
  );
}

/// Puna narudzba (`OrderResponse`): stavke, iznosi, status s vremenima prelaza, placanje i dozvoljeni prelazi.
class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.number,
    required this.type,
    required this.status,
    required this.tableNumber,
    required this.waiterName,
    required this.note,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.promotionCode,
    required this.isPaid,
    required this.paymentStatus,
    required this.paymentMethodName,
    required this.createdAt,
    required this.confirmedAt,
    required this.preparationStartedAt,
    required this.readyAt,
    required this.deliveredAt,
    required this.completedAt,
    required this.cancelledAt,
    required this.cancelReason,
    required this.estimatedReadyAt,
    required this.items,
    required this.allowedTransitions,
  });

  final int id;
  final String number;
  final OrderType type;
  final OrderStatus status;
  final int? tableNumber;
  final String? waiterName;
  final String? note;
  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final String? promotionCode;
  final bool isPaid;

  /// Null dok narudzba nema placanje (nije ni pokusano).
  final PaymentStatus? paymentStatus;
  final String? paymentMethodName;
  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? preparationStartedAt;
  final DateTime? readyAt;
  final DateTime? deliveredAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final String? cancelReason;

  /// Procjena servera kad ce narudzba biti spremna (null za zavrsene, isporucene i otkazane narudzbe).
  final DateTime? estimatedReadyAt;
  final List<OrderLine> items;
  final List<AllowedTransition> allowedTransitions;

  /// Ukupan broj komada (ne broj redova), kao na prikazu korpe.
  int get itemCount => items.fold(0, (sum, line) => sum + line.quantity);

  bool get isCancellable => allowedTransitions.any((t) => t.status == OrderStatus.cancelled);

  /// Kartica se jos moze (ponovo) platiti: narudzba nije placena ni otkazana, a placanje nije u obradi.
  bool get canPayByCard =>
      !isPaid &&
      status != OrderStatus.cancelled &&
      (paymentStatus == null || paymentStatus == PaymentStatus.failed || paymentStatus == PaymentStatus.pending);

  /// Vrijeme u kojem je narudzba dosla u dati status (null ako joj se to jos nije desilo).
  DateTime? reachedAt(OrderStatus target) => switch (target) {
    OrderStatus.pending => createdAt,
    OrderStatus.confirmed => confirmedAt,
    OrderStatus.inPreparation => preparationStartedAt,
    OrderStatus.ready => readyAt,
    OrderStatus.delivered => deliveredAt,
    OrderStatus.completed => completedAt,
    OrderStatus.cancelled => cancelledAt,
  };

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    DateTime? time(String key) => json[key] == null ? null : parseServerTime(json[key] as String);
    final payment = json['paymentStatus'] as int?;
    return OrderDetail(
      id: json['id'] as int,
      number: json['number'] as String,
      type: OrderType.values[json['type'] as int],
      status: OrderStatus.values[json['status'] as int],
      tableNumber: json['diningTableNumber'] as int?,
      waiterName: json['waiterName'] as String?,
      note: json['note'] as String?,
      subtotal: (json['subtotal'] as num).toDouble(),
      discount: (json['discount'] as num).toDouble(),
      tax: (json['tax'] as num).toDouble(),
      total: (json['total'] as num).toDouble(),
      promotionCode: json['promotionCode'] as String?,
      isPaid: json['isPaid'] as bool,
      paymentStatus: payment == null ? null : PaymentStatus.fromValue(payment),
      paymentMethodName: json['paymentMethodName'] as String?,
      createdAt: parseServerTime(json['createdAt'] as String),
      confirmedAt: time('confirmedAt'),
      preparationStartedAt: time('preparationStartedAt'),
      readyAt: time('readyAt'),
      deliveredAt: time('deliveredAt'),
      completedAt: time('completedAt'),
      cancelledAt: time('cancelledAt'),
      cancelReason: json['cancelReason'] as String?,
      estimatedReadyAt: time('estimatedReadyAt'),
      items: (json['items'] as List<dynamic>).map((e) => OrderLine.fromJson(e as Map<String, dynamic>)).toList(),
      allowedTransitions: (json['allowedTransitions'] as List<dynamic>)
          .map((e) => AllowedTransition.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
