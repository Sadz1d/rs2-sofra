import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/statistics_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/date_range_field.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_view.dart';
import 'widgets/recommendation_cards.dart';
import 'widgets/statistics_cards.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<StatisticsProvider>().load());
  }

  @override
  Widget build(BuildContext context) {
    final statistics = context.watch<StatisticsProvider>();
    final data = statistics.data;

    if (statistics.loading && data == null) {
      return const LoadingView(message: 'Učitavanje statistike...');
    }
    if (statistics.error != null && data == null) {
      return ErrorView(message: statistics.error!, onRetry: statistics.load);
    }
    if (data == null) {
      return const LoadingView();
    }

    final revenue = RevenueChartCard(
      points: data.revenue,
      total: data.revenueTotal,
      orderCount: data.revenueOrderCount,
      granularity: statistics.granularity,
      onGranularityChanged: statistics.selectGranularity,
    );
    final byStatus = OrdersByStatusCard(counts: data.ordersByStatus);
    final averageOrder = AverageOrderValueCard(
      average: data.averageOrderValue,
      points: data.revenue,
      granularity: statistics.granularity,
    );
    final topItems = TopItemsCard(items: data.topItems);
    final zones = ZoneOccupancyCard(zones: data.zoneOccupancy);
    final rating = AverageRatingCard(rating: data.averageRating);
    final peakHours = PeakHoursCard(hours: data.peakHours);
    final waiters = WaiterStatsCard(waiters: data.waiters);
    final recommendationCtr = RecommendationCtrChartCard(
      points: data.recommendationCtr,
      granularity: statistics.granularity,
    );
    final recommendationItems = RecommendationItemsCard(statistics: statistics);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 2, child: statistics.loading ? const LinearProgressIndicator(minHeight: 2) : null),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1000;
              return SingleChildScrollView(
                padding: AppSpacing.screen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _RangeBar(statistics: statistics),
                    if (statistics.error != null) ...[
                      const SizedBox(height: 12),
                      _ReloadError(message: statistics.error!, onRetry: statistics.load),
                    ],
                    const SizedBox(height: 16),
                    if (isWide) ...[
                      _PairRow(left: revenue, right: byStatus),
                      const SizedBox(height: 20),
                      _PairRow(left: averageOrder, right: topItems),
                      const SizedBox(height: 20),
                      _PairRow(left: zones, right: rating),
                      const SizedBox(height: 20),
                      _PairRow(left: peakHours, right: waiters),
                    ] else
                      for (final card in [revenue, byStatus, averageOrder, topItems, zones, rating, peakHours, waiters]) ...[
                        card,
                        const SizedBox(height: 20),
                      ],
                    const _SectionTitle(
                      title: 'Uspješnost preporuka',
                      subtitle: 'Prikazi i klikovi na preporučena jela u mobilnoj aplikaciji te narudžbe koje ih slijede',
                    ),
                    const SizedBox(height: 12),
                    RecommenderModelCard(status: data.recommenderStatus, statistics: statistics),
                    const SizedBox(height: 16),
                    RecommendationSummaryCards(summary: data.recommendationSummary),
                    const SizedBox(height: 20),
                    recommendationCtr,
                    const SizedBox(height: 20),
                    recommendationItems,
                    const SizedBox(height: 20),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        Text(subtitle, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: left),
        const SizedBox(width: 20),
        Expanded(flex: 2, child: right),
      ],
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.statistics});

  final StatisticsProvider statistics;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<StatisticsPreset>(
          segments: const [
            ButtonSegment(value: StatisticsPreset.today, label: Text('Danas')),
            ButtonSegment(value: StatisticsPreset.days7, label: Text('7 dana')),
            ButtonSegment(value: StatisticsPreset.days30, label: Text('30 dana')),
            ButtonSegment(value: StatisticsPreset.year, label: Text('Godina')),
          ],
          selected: {
            if (statistics.preset != StatisticsPreset.custom) statistics.preset,
          },
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) statistics.selectPreset(selection.first);
          },
        ),
        SizedBox(
          width: 280,
          child: DateRangeField(
            label: 'Period',
            value: statistics.range,
            onChanged: statistics.selectCustomRange,
          ),
        ),
      ],
    );
  }
}

class _ReloadError extends StatelessWidget {
  const _ReloadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
        const SizedBox(width: 8),
        Expanded(child: Text(message)),
        TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
      ],
    );
  }
}
