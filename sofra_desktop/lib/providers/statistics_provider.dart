import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../models/statistics_data.dart';
import '../services/api_client.dart';
import '../utils/formatting.dart';

enum StatisticsPreset { today, days7, days30, year, custom }

enum RevenueGranularity { day, month }

/// Jedan raspon datuma vrijedi za sve grafove - svi pozivi idu paralelno u jednom `Future.wait`.
class StatisticsProvider extends ChangeNotifier {
  StatisticsProvider({required this.apiClient}) {
    range = _rangeFor(StatisticsPreset.days30);
  }

  final ApiClient apiClient;

  bool loading = false;
  String? error;
  StatisticsData? data;

  StatisticsPreset preset = StatisticsPreset.days30;
  RevenueGranularity granularity = RevenueGranularity.day;
  late DateTimeRange range;

  static DateTimeRange _rangeFor(StatisticsPreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (preset) {
      StatisticsPreset.today => DateTimeRange(start: today, end: today),
      StatisticsPreset.days7 => DateTimeRange(start: today.subtract(const Duration(days: 6)), end: today),
      StatisticsPreset.days30 => DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today),
      StatisticsPreset.year => DateTimeRange(start: DateTime(today.year - 1, today.month, today.day), end: today),
      StatisticsPreset.custom => DateTimeRange(start: today, end: today),
    };
  }

  Future<void> selectPreset(StatisticsPreset newPreset) {
    preset = newPreset;
    range = _rangeFor(newPreset);
    granularity = newPreset == StatisticsPreset.year ? RevenueGranularity.month : RevenueGranularity.day;
    return load();
  }

  Future<void> selectCustomRange(DateTimeRange newRange) {
    preset = StatisticsPreset.custom;
    range = newRange;
    return load();
  }

  Future<void> selectGranularity(RevenueGranularity newGranularity) {
    if (granularity == newGranularity) return Future.value();
    granularity = newGranularity;
    return load();
  }

  int _loadId = 0;

  Future<void> load() async {
    final loadId = ++_loadId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final dates = {'dateFrom': apiDateOnly(range.start), 'dateTo': apiDateOnly(range.end)};
      final results = await Future.wait([
        apiClient.get('/api/statistics/revenue', query: {
          ...dates,
          'period': granularity == RevenueGranularity.month ? 'Month' : 'Day',
        }),
        apiClient.get('/api/statistics/orders-by-status', query: dates),
        apiClient.get('/api/statistics/average-order-value', query: dates),
        apiClient.get('/api/statistics/top-items', query: {...dates, 'take': 5}),
        apiClient.get('/api/statistics/zone-occupancy', query: dates),
        apiClient.get('/api/statistics/average-rating', query: dates),
      ]);

      List<T> list<T>(dynamic json, T Function(Map<String, dynamic>) fromJson) =>
          (json as List<dynamic>).map((e) => fromJson(e as Map<String, dynamic>)).toList();

      if (loadId != _loadId) return;
      data = StatisticsData(
        revenue: list(results[0], RevenuePoint.fromJson),
        ordersByStatus: list(results[1], OrderStatusCount.fromJson),
        averageOrderValue: AverageOrderValue.fromJson(results[2] as JsonMap),
        topItems: list(results[3], TopMenuItem.fromJson),
        zoneOccupancy: list(results[4], ZoneOccupancy.fromJson),
        averageRating: AverageRating.fromJson(results[5] as JsonMap),
      );
    } catch (e) {
      if (loadId != _loadId) return;
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju statistike.';
    }
    loading = false;
    notifyListeners();
  }
}
