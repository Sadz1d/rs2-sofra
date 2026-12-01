import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../models/statistics_data.dart';
import '../../../providers/statistics_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../utils/image_url.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/empty_view.dart';
import '../../../widgets/paginated_table.dart';
import '../../../widgets/stat_card.dart';
import 'statistics_cards.dart';

/// Kljucne mjere uspjesnosti preporuka: prikazi, klikovi, CTR i udio narudzbi s preporucenim jelom.
class RecommendationSummaryCards extends StatelessWidget {
  const RecommendationSummaryCards({super.key, required this.summary});

  final RecommendationSummary summary;

  @override
  Widget build(BuildContext context) {
    final noShown = summary.shown == 0;
    final cards = [
      StatCard(
        title: 'Prikazi preporuka',
        value: formatInt(summary.shown),
        subtitle: noShown ? 'Nema prikaza u odabranom periodu' : 'Koliko puta je preporuka prikazana gostima',
        icon: Icons.visibility_outlined,
      ),
      StatCard(
        title: 'Klikovi na preporuke',
        value: formatInt(summary.clicked),
        subtitle: 'Gost je otvorio preporučeno jelo',
        icon: Icons.touch_app_outlined,
      ),
      StatCard(
        title: 'CTR preporuka',
        value: noShown ? '—' : formatPercent(summary.ctr),
        subtitle: 'Klikovi / prikazi',
        icon: Icons.ads_click_outlined,
      ),
      StatCard(
        title: 'Narudžbe s preporučenim jelom',
        value: summary.ordersTotal == 0 ? '—' : formatPercent(summary.orderShare),
        subtitle: summary.ordersTotal == 0
            ? 'Nema narudžbi u odabranom periodu'
            : '${formatInt(summary.ordersWithRecommendedItem)} od ${formatInt(summary.ordersTotal)} narudžbi; '
                'jelo prikazano gostu do ${summary.attributionWindowDays} dana prije narudžbe',
        icon: Icons.restaurant_menu_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000 ? 4 : 2;
        const gap = 16.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final card in cards) SizedBox(width: width, child: card)],
        );
      },
    );
  }
}

/// Upravljanje modelom preporuka: kad je zadnji put preracunat, koliko jela i parova sadrzi, te rucno pokretanje preracuna
/// (isto sto radi nocni zadatak; preracun izvodi Worker u pozadini).
class RecommenderModelCard extends StatelessWidget {
  const RecommenderModelCard({super.key, required this.status, required this.statistics});

  final RecommenderStatus status;
  final StatisticsProvider statistics;

  Future<void> _recalculate(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Preračun modela preporuka',
      message: 'Pokrenuti preračun statistike jela i parova koja se naručuju zajedno? Preračun traje nekoliko sekundi i radi u pozadini.',
      confirmLabel: 'Pokreni preračun',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await statistics.requestRecalculation();
      if (context.mounted) showAppToast(context, 'Preračun modela preporuka je pokrenut; prikazano je osvježeno stanje modela.');
    } catch (e) {
      if (context.mounted) showAppToast(context, 'Preračun nije pokrenut: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastComputed = status.lastComputedAt;
    final busy = statistics.recalculationRequested;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.model_training_outlined, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Model preporuka', style: theme.textTheme.titleMedium),
                  Text(
                    lastComputed == null
                        ? 'Model još nije izračunat.'
                        : 'Zadnji preračun: ${formatDateTime(lastComputed)} · ${formatInt(status.itemsWithStats)} jela · '
                            '${formatInt(status.pairs)} parova jela. Preračun se izvodi svake noći.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Tooltip(
              message: busy ? 'Preračun je u toku.' : 'Odmah preračunaj model preporuka',
              child: FilledButton.icon(
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.refresh, size: 18),
                label: const Text('Pokreni preračun'),
                onPressed: busy ? null : () => _recalculate(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CTR kroz vrijeme (po danima ili mjesecima, kao graf prometa).
class RecommendationCtrChartCard extends StatelessWidget {
  const RecommendationCtrChartCard({super.key, required this.points, required this.granularity});

  final List<RecommendationCtrPoint> points;
  final RevenueGranularity granularity;

  @override
  Widget build(BuildContext context) {
    final maxPercent = points.isEmpty ? 1.0 : math.max(points.map((p) => p.ctr * 100).reduce(math.max) * 1.2, 5.0);
    return StatisticsChartCard(
      title: 'CTR preporuka kroz vrijeme',
      subtitle: granularity == RevenueGranularity.day ? 'Po danima, klikovi / prikazi' : 'Po mjesecima, klikovi / prikazi',
      isEmpty: points.isEmpty,
      emptyMessage: 'Nema prikazanih preporuka u odabranom periodu.',
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxPercent,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    '${statisticsPeriodLabel(points[spot.x.toInt()].periodStart, granularity)}\n'
                    'CTR ${formatPercent(points[spot.x.toInt()].ctr)}\n'
                    '${points[spot.x.toInt()].clicked} klikova / ${points[spot.x.toInt()].shown} prikaza',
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
                    : Text('${value.toStringAsFixed(0)} %', style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
            bottomTitles: statisticsBottomTitles(
              context,
              points.length,
              (i) => statisticsPeriodLabel(points[i].periodStart, granularity),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].ctr * 100)],
              isCurved: true,
              preventCurveOverShooting: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: FlDotData(show: points.length <= 31),
              belowBarData: BarAreaData(show: true, color: AppColors.primary.withValues(alpha: 0.12)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tabela preporucivanih jela: prikazi, klikovi i CTR, s pretragom, sortiranjem, paginacijom i filterom "bez klikova"
/// (jela koja se preporucuju, a gosti ih ne otvaraju).
class RecommendationItemsCard extends StatefulWidget {
  const RecommendationItemsCard({super.key, required this.statistics});

  final StatisticsProvider statistics;

  @override
  State<RecommendationItemsCard> createState() => _RecommendationItemsCardState();
}

class _RecommendationItemsCardState extends State<RecommendationItemsCard> {
  static const _tableHeight = 460.0;

  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => widget.statistics.searchRecommendationItems(value));
  }

  @override
  Widget build(BuildContext context) {
    final statistics = widget.statistics;
    final page = statistics.recommendationItems;
    final theme = Theme.of(context);
    final hasFilters = statistics.onlyWithoutClicks || statistics.recommendationSearch.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Preporučena jela', style: theme.textTheme.titleMedium),
            Text(
              'Koliko puta je koje jelo prikazano kao preporuka i koliko puta kliknuto',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    controller: _search,
                    onChanged: _onSearchChanged,
                    decoration: const InputDecoration(
                      hintText: 'Pretraga po nazivu jela',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                FilterChip(
                  label: const Text('Samo jela bez klikova'),
                  selected: statistics.onlyWithoutClicks,
                  onSelected: statistics.setOnlyWithoutClicks,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: _tableHeight,
              child: page == null || page.items.isEmpty
                  ? EmptyView(
                      message: hasFilters
                          ? 'Nema jela za odabrane filtere.'
                          : 'Nijedno jelo nije prikazano kao preporuka u odabranom periodu.',
                      icon: Icons.restaurant_menu_outlined,
                    )
                  : PaginatedTable<RecommendationItemStat>(
                      isLoading: statistics.recommendationItemsLoading,
                      columns: const [
                        PaginatedTableColumn(label: 'Jelo'),
                        PaginatedTableColumn(label: 'Kategorija'),
                        PaginatedTableColumn(label: 'Prikazi', numeric: true),
                        PaginatedTableColumn(label: 'Klikovi', numeric: true),
                        PaginatedTableColumn(label: 'CTR', numeric: true),
                      ],
                      items: page.items,
                      page: page.page,
                      pageSize: page.pageSize,
                      totalCount: page.totalCount,
                      onPageChanged: statistics.setRecommendationPage,
                      sortColumnIndex: statistics.recommendationSortColumn,
                      sortAscending: statistics.recommendationSortAscending,
                      onSort: statistics.sortRecommendationItems,
                      rowBuilder: (item) => [
                        DataCell(_ItemCell(item: item)),
                        DataCell(Text(item.categoryName)),
                        DataCell(Text(formatInt(item.shown))),
                        DataCell(Text(formatInt(item.clicked))),
                        DataCell(Text(formatPercent(item.ctr))),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemCell extends StatelessWidget {
  const _ItemCell({required this.item});

  final RecommendationItemStat item;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(item.imageUrl);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 40,
            height: 40,
            child: resolvedUrl != null
                ? CachedNetworkImage(imageUrl: resolvedUrl, fit: BoxFit.cover)
                : Container(
                    color: const Color(0xFFF0EBE3),
                    child: const Icon(Icons.restaurant, size: 18, color: Colors.black26),
                  ),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(item.name, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
