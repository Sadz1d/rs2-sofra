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

/// Uspjesnost preporuka u periodu: prikazi, klikovi, CTR (0-1) i udio narudzbi koje sadrze jelo preporuceno gostu prije narudzbe.
class RecommendationSummary {
  const RecommendationSummary({
    required this.shown,
    required this.clicked,
    required this.ctr,
    required this.ordersTotal,
    required this.ordersWithRecommendedItem,
    required this.orderShare,
    required this.attributionWindowDays,
  });

  final int shown;
  final int clicked;
  final double ctr;
  final int ordersTotal;
  final int ordersWithRecommendedItem;
  final double orderShare;
  final int attributionWindowDays;

  factory RecommendationSummary.fromJson(Map<String, dynamic> json) => RecommendationSummary(
        shown: json['shown'] as int,
        clicked: json['clicked'] as int,
        ctr: (json['ctr'] as num).toDouble(),
        ordersTotal: json['ordersTotal'] as int,
        ordersWithRecommendedItem: json['ordersWithRecommendedItem'] as int,
        orderShare: (json['orderShare'] as num).toDouble(),
        attributionWindowDays: json['attributionWindowDays'] as int,
      );
}

/// CTR za jedan dan ili mjesec; [periodStart] je UTC ponoc.
class RecommendationCtrPoint {
  const RecommendationCtrPoint({
    required this.periodStart,
    required this.shown,
    required this.clicked,
    required this.ctr,
  });

  final DateTime periodStart;
  final int shown;
  final int clicked;
  final double ctr;

  factory RecommendationCtrPoint.fromJson(Map<String, dynamic> json) => RecommendationCtrPoint(
        periodStart: DateTime.parse(json['periodStart'] as String),
        shown: json['shown'] as int,
        clicked: json['clicked'] as int,
        ctr: (json['ctr'] as num).toDouble(),
      );
}

/// Preporucivano jelo s brojem prikaza, klikova i CTR-om.
class RecommendationItemStat {
  const RecommendationItemStat({
    required this.menuItemId,
    required this.name,
    required this.categoryName,
    required this.imageUrl,
    required this.shown,
    required this.clicked,
    required this.ctr,
  });

  final int menuItemId;
  final String name;
  final String categoryName;
  final String? imageUrl;
  final int shown;
  final int clicked;
  final double ctr;

  factory RecommendationItemStat.fromJson(Map<String, dynamic> json) => RecommendationItemStat(
        menuItemId: json['menuItemId'] as int,
        name: json['menuItemName'] as String,
        categoryName: json['categoryName'] as String,
        imageUrl: json['imageUrl'] as String?,
        shown: json['shown'] as int,
        clicked: json['clicked'] as int,
        ctr: (json['ctr'] as num).toDouble(),
      );
}

/// Stanje modela preporuka: kad je zadnji put preracunat te koliko jela i parova jela sadrzi.
class RecommenderStatus {
  const RecommenderStatus({required this.lastComputedAt, required this.itemsWithStats, required this.pairs});

  final DateTime? lastComputedAt;
  final int itemsWithStats;
  final int pairs;

  factory RecommenderStatus.fromJson(Map<String, dynamic> json) => RecommenderStatus(
        lastComputedAt: json['lastComputedAt'] == null ? null : DateTime.parse(json['lastComputedAt'] as String),
        itemsWithStats: json['itemsWithStats'] as int,
        pairs: json['pairs'] as int,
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
    required this.recommendationSummary,
    required this.recommendationCtr,
    required this.recommenderStatus,
  });

  final List<RevenuePoint> revenue;
  final List<OrderStatusCount> ordersByStatus;
  final AverageOrderValue averageOrderValue;
  final List<TopMenuItem> topItems;
  final List<ZoneOccupancy> zoneOccupancy;
  final AverageRating averageRating;
  final RecommendationSummary recommendationSummary;
  final List<RecommendationCtrPoint> recommendationCtr;
  final RecommenderStatus recommenderStatus;

  double get revenueTotal => revenue.fold(0, (sum, point) => sum + point.total);

  int get revenueOrderCount => revenue.fold(0, (sum, point) => sum + point.orderCount);
}
