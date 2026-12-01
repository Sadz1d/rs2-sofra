import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../models/order_status.dart';
import '../../../models/statistics_data.dart';
import '../../../providers/statistics_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/empty_view.dart';

const double statisticsChartHeight = 240;

/// Okvir svakog grafa: naslov, podnaslov i prazno stanje kad u odabranom periodu nema podataka.
class StatisticsChartCard extends StatelessWidget {
  const StatisticsChartCard({
    super.key,
    required this.title,
    required this.isEmpty,
    required this.emptyMessage,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool isEmpty;
  final String emptyMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (subtitle != null) Text(subtitle!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: statisticsChartHeight,
              child: isEmpty ? EmptyView(message: emptyMessage, icon: Icons.bar_chart_outlined) : child,
            ),
          ],
        ),
      ),
    );
  }
}

String statisticsPeriodLabel(DateTime date, RevenueGranularity granularity) {
  if (granularity == RevenueGranularity.month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Maj', 'Jun', 'Jul', 'Avg', 'Sep', 'Okt', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.year % 100}';
  }
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.';
}

/// Svaka n-ta oznaka na x osi da se tekst ne preklapa kad ima puno dana.
int _labelInterval(int count) => math.max(1, (count / 8).ceil());

AxisTitles statisticsBottomTitles(BuildContext context, int count, String Function(int index) label) {
  final interval = _labelInterval(count);
  return AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 28,
      interval: 1,
      getTitlesWidget: (value, meta) {
        final index = value.toInt();
        if (index < 0 || index >= count || index % interval != 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(label(index), style: Theme.of(context).textTheme.bodySmall),
        );
      },
    ),
  );
}

const statisticsNoAxis = AxisTitles();

class RevenueChartCard extends StatelessWidget {
  const RevenueChartCard({
    super.key,
    required this.points,
    required this.total,
    required this.orderCount,
    required this.granularity,
    required this.onGranularityChanged,
  });

  final List<RevenuePoint> points;
  final double total;
  final int orderCount;
  final RevenueGranularity granularity;
  final ValueChanged<RevenueGranularity> onGranularityChanged;

  @override
  Widget build(BuildContext context) {
    final maxY = points.isEmpty ? 1.0 : points.map((p) => p.total).reduce(math.max) * 1.2;
    return StatisticsChartCard(
      title: granularity == RevenueGranularity.day ? 'Promet po danima' : 'Promet po mjesecima',
      subtitle: 'Ukupno ${formatMoney(total)} u $orderCount narudžbi (s PDV-om)',
      trailing: SegmentedButton<RevenueGranularity>(
        segments: const [
          ButtonSegment(value: RevenueGranularity.day, label: Text('Dan')),
          ButtonSegment(value: RevenueGranularity.month, label: Text('Mjesec')),
        ],
        selected: {granularity},
        showSelectedIcon: false,
        onSelectionChanged: (selection) => onGranularityChanged(selection.first),
      ),
      isEmpty: points.isEmpty,
      emptyMessage: 'Nema prometa u odabranom periodu.',
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                '${statisticsPeriodLabel(points[group.x].periodStart, granularity)}\n${formatMoney(rod.toY)}',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: statisticsNoAxis,
            rightTitles: statisticsNoAxis,
            leftTitles: statisticsNoAxis,
            bottomTitles: statisticsBottomTitles(context, points.length, (i) => statisticsPeriodLabel(points[i].periodStart, granularity)),
          ),
          barGroups: [
            for (var i = 0; i < points.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: points[i].total,
                    width: (420 / math.max(points.length, 1)).clamp(3.0, 22.0),
                    borderRadius: BorderRadius.circular(3),
                    color: AppColors.primary,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(OrderStatus status) => switch (status) {
      OrderStatus.pending => Colors.amber.shade700,
      OrderStatus.confirmed => Colors.blue.shade400,
      OrderStatus.inPreparation => Colors.deepOrange.shade300,
      OrderStatus.ready => Colors.teal.shade400,
      OrderStatus.delivered => Colors.indigo.shade300,
      OrderStatus.completed => AppColors.success,
      OrderStatus.cancelled => AppColors.danger,
    };

class OrdersByStatusCard extends StatelessWidget {
  const OrdersByStatusCard({super.key, required this.counts});

  final List<OrderStatusCount> counts;

  @override
  Widget build(BuildContext context) {
    final nonZero = counts.where((c) => c.count > 0).toList();
    final total = nonZero.fold<int>(0, (sum, c) => sum + c.count);
    return StatisticsChartCard(
      title: 'Narudžbe po statusu',
      subtitle: 'Ukupno $total narudžbi',
      isEmpty: nonZero.isEmpty,
      emptyMessage: 'Nema narudžbi u odabranom periodu.',
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 42,
                sections: [
                  for (final item in nonZero)
                    PieChartSectionData(
                      value: item.count.toDouble(),
                      color: _statusColor(item.status),
                      radius: 48,
                      title: item.count * 100 / total >= 6 ? '${(item.count * 100 / total).round()}%' : '',
                      titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in nonZero)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 10, color: _statusColor(item.status)),
                      const SizedBox(width: 8),
                      Text('${item.status.label}: ${item.count}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class AverageOrderValueCard extends StatelessWidget {
  const AverageOrderValueCard({super.key, required this.average, required this.points, required this.granularity});

  final AverageOrderValue average;
  final List<RevenuePoint> points;
  final RevenueGranularity granularity;

  @override
  Widget build(BuildContext context) {
    final values = [for (final p in points) p.averageOrderValue];
    final maxY = values.isEmpty ? 1.0 : values.reduce(math.max) * 1.2;
    return StatisticsChartCard(
      title: 'Prosječna vrijednost narudžbe',
      subtitle: average.orderCount == 0
          ? null
          : 'Prosjek ${formatMoney(average.average)} na osnovu ${average.orderCount} narudžbi',
      isEmpty: average.orderCount == 0 || points.isEmpty,
      emptyMessage: 'Nema narudžbi u odabranom periodu.',
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxY,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    '${statisticsPeriodLabel(points[spot.x.toInt()].periodStart, granularity)}\n${formatMoney(spot.y)}',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: statisticsNoAxis,
            rightTitles: statisticsNoAxis,
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (value, meta) => value == meta.max
                    ? const SizedBox.shrink()
                    : Text(value.toStringAsFixed(0), style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
            bottomTitles: statisticsBottomTitles(context, points.length, (i) => statisticsPeriodLabel(points[i].periodStart, granularity)),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: FlDotData(show: values.length <= 31),
              belowBarData: BarAreaData(show: true, color: AppColors.primary.withValues(alpha: 0.12)),
            ),
          ],
        ),
      ),
    );
  }
}

class TopItemsCard extends StatelessWidget {
  const TopItemsCard({super.key, required this.items});

  final List<TopMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final maxQuantity = items.isEmpty ? 1 : items.map((i) => i.quantitySold).reduce(math.max);
    return StatisticsChartCard(
      title: 'Najprodavanija jela',
      subtitle: 'Top ${items.length} po broju prodanih porcija',
      isEmpty: items.isEmpty,
      emptyMessage: 'Nema prodanih jela u odabranom periodu.',
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final item in items)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Tooltip(
                    message: '${item.name} · ${formatMoney(item.revenue)}',
                    child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: item.quantitySold / maxQuantity,
                      minHeight: 12,
                      color: AppColors.primary,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 40,
                  child: Text('${item.quantitySold}', textAlign: TextAlign.end, style: Theme.of(context).textTheme.titleSmall),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class ZoneOccupancyCard extends StatelessWidget {
  const ZoneOccupancyCard({super.key, required this.zones});

  final List<ZoneOccupancy> zones;

  @override
  Widget build(BuildContext context) {
    final maxY = zones.isEmpty ? 1.0 : zones.map((z) => z.reservationCount).reduce(math.max) * 1.3;
    return StatisticsChartCard(
      title: 'Popunjenost po zonama',
      subtitle: 'Broj rezervacija po zoni; broj gostiju se vidi prelaskom miša preko stupca',
      isEmpty: zones.isEmpty,
      emptyMessage: 'Nema rezervacija u odabranom periodu.',
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                '${zones[group.x].zoneName}\n${zones[group.x].reservationCount} rezervacija\n${zones[group.x].totalGuests} gostiju',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: statisticsNoAxis,
            rightTitles: statisticsNoAxis,
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                getTitlesWidget: (value, meta) => value % 1 == 0
                    ? Text(value.toInt().toString(), style: Theme.of(context).textTheme.bodySmall)
                    : const SizedBox.shrink(),
              ),
            ),
            bottomTitles: statisticsBottomTitles(context, zones.length, (i) => zones[i].zoneName),
          ),
          barGroups: [
            for (var i = 0; i < zones.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: zones[i].reservationCount.toDouble(),
                    width: 36,
                    borderRadius: BorderRadius.circular(4),
                    color: AppColors.primary,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Narudzbe po satu dana (lokalno vrijeme restorana): prometni sati.
class PeakHoursCard extends StatelessWidget {
  const PeakHoursCard({super.key, required this.hours});

  final List<PeakHour> hours;

  @override
  Widget build(BuildContext context) {
    final maxY = hours.isEmpty ? 1.0 : hours.map((h) => h.orderCount).reduce(math.max) * 1.3;
    return StatisticsChartCard(
      title: 'Prometni sati',
      subtitle: 'Broj narudžbi po satu dana u odabranom periodu',
      isEmpty: hours.isEmpty,
      emptyMessage: 'Nema narudžbi u odabranom periodu.',
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                '${hours[group.x].hour.toString().padLeft(2, '0')}:00\n${hours[group.x].orderCount} narudžbi\n${formatMoney(hours[group.x].revenue)}',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: statisticsNoAxis,
            rightTitles: statisticsNoAxis,
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                getTitlesWidget: (value, meta) => value % 1 == 0
                    ? Text(value.toInt().toString(), style: Theme.of(context).textTheme.bodySmall)
                    : const SizedBox.shrink(),
              ),
            ),
            bottomTitles: statisticsBottomTitles(context, hours.length, (i) => '${hours[i].hour}h'),
          ),
          barGroups: [
            for (var i = 0; i < hours.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: hours[i].orderCount.toDouble(),
                    width: 18,
                    borderRadius: BorderRadius.circular(4),
                    color: AppColors.primary,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Promet i prosjecna ocjena usluge po konobaru.
class WaiterStatsCard extends StatelessWidget {
  const WaiterStatsCard({super.key, required this.waiters});

  final List<WaiterStat> waiters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StatisticsChartCard(
      title: 'Konobari',
      subtitle: 'Promet (s PDV-om) i prosječna ocjena usluge',
      isEmpty: waiters.isEmpty,
      emptyMessage: 'Nema narudžbi konobara u odabranom periodu.',
      child: SingleChildScrollView(
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Konobar')),
            DataColumn(label: Text('Narudžbe'), numeric: true),
            DataColumn(label: Text('Promet'), numeric: true),
            DataColumn(label: Text('Ocjena'), numeric: true),
          ],
          rows: [
            for (final waiter in waiters)
              DataRow(
                cells: [
                  DataCell(Text(waiter.name)),
                  DataCell(Text('${waiter.orderCount}')),
                  DataCell(Text(formatMoney(waiter.revenue))),
                  DataCell(
                    Text(
                      waiter.averageRating == null
                          ? '—'
                          : '${waiter.averageRating!.toStringAsFixed(2).replaceAll('.', ',')} (${waiter.reviewCount})',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class AverageRatingCard extends StatelessWidget {
  const AverageRatingCard({super.key, required this.rating});

  final AverageRating rating;

  @override
  Widget build(BuildContext context) {
    final average = rating.average;
    return StatisticsChartCard(
      title: 'Prosječna ocjena',
      subtitle: 'Recenzije jela u odabranom periodu',
      isEmpty: average == null || rating.reviewCount == 0,
      emptyMessage: 'Nema recenzija u odabranom periodu.',
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(average?.toStringAsFixed(2).replaceAll('.', ',') ?? '', style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var star = 1; star <= 5; star++)
                  Icon(
                    (average ?? 0) >= star
                        ? Icons.star
                        : (average ?? 0) >= star - 0.5
                            ? Icons.star_half
                            : Icons.star_border,
                    color: Colors.amber.shade700,
                    size: 28,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${rating.reviewCount} recenzija', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
