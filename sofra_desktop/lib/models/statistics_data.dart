import 'order_status.dart';

/// Promet za jedan dan ili mjesec; [periodStart] je UTC ponoc pa se prikazuje bez konverzije u lokalno vrijeme.
class RevenuePoint {
  const RevenuePoint({required this.periodStart, required this.orderCount, required this.total});

  final DateTime periodStart;
  final int orderCount;
  final double total;

  double get averageOrderValue => orderCount == 0 ? 0 : total / orderCount;

  factory RevenuePoint.fromJson(Map<String, dynamic> json) => RevenuePoint(
        periodStart: DateTime.parse(json['periodStart'] as String),
        orderCount: json['orderCount'] as int,
        total: (json['total'] as num).toDouble(),
      );
}

class OrderStatusCount {
  const OrderStatusCount({required this.status, required this.count});

  final OrderStatus status;
  final int count;

  factory OrderStatusCount.fromJson(Map<String, dynamic> json) => OrderStatusCount(
        status: OrderStatus.fromValue(json['status'] as int),
        count: json['count'] as int,
      );
}

class AverageOrderValue {
  const AverageOrderValue({required this.average, required this.orderCount});

  final double average;
  final int orderCount;

  factory AverageOrderValue.fromJson(Map<String, dynamic> json) => AverageOrderValue(
        average: (json['average'] as num).toDouble(),
        orderCount: json['orderCount'] as int,
      );
}

class TopMenuItem {
  const TopMenuItem({required this.name, required this.quantitySold, required this.revenue});

  final String name;
  final int quantitySold;
  final double revenue;

  factory TopMenuItem.fromJson(Map<String, dynamic> json) => TopMenuItem(
        name: json['menuItemName'] as String,
        quantitySold: json['quantitySold'] as int,
        revenue: (json['revenue'] as num).toDouble(),
      );
}

class ZoneOccupancy {
  const ZoneOccupancy({required this.zoneName, required this.reservationCount, required this.totalGuests});

  final String zoneName;
  final int reservationCount;
  final int totalGuests;

  factory ZoneOccupancy.fromJson(Map<String, dynamic> json) => ZoneOccupancy(
        zoneName: json['zoneName'] as String,
        reservationCount: json['reservationCount'] as int,
        totalGuests: json['totalGuests'] as int,
      );
}

class AverageRating {
  const AverageRating({required this.average, required this.reviewCount});

  final double? average;
  final int reviewCount;

  factory AverageRating.fromJson(Map<String, dynamic> json) => AverageRating(
        average: (json['average'] as num?)?.toDouble(),
        reviewCount: json['reviewCount'] as int,
      );
}

class StatisticsData {
  const StatisticsData({
    required this.revenue,
    required this.ordersByStatus,
    required this.averageOrderValue,
    required this.topItems,
    required this.zoneOccupancy,
    required this.averageRating,
  });

  final List<RevenuePoint> revenue;
  final List<OrderStatusCount> ordersByStatus;
  final AverageOrderValue averageOrderValue;
  final List<TopMenuItem> topItems;
  final List<ZoneOccupancy> zoneOccupancy;
  final AverageRating averageRating;

  double get revenueTotal => revenue.fold(0, (sum, point) => sum + point.total);

  int get revenueOrderCount => revenue.fold(0, (sum, point) => sum + point.orderCount);
}
