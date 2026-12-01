import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../models/statistics_data.dart';
import '../models/paged_result.dart';
import '../services/api_client.dart';
import '../utils/formatting.dart';

enum StatisticsPreset { today, days7, days30, year, custom }

enum RevenueGranularity { day, month }

/// Jedan raspon datuma vrijedi za sve grafove - svi pozivi idu paralelno u jednom `Future.wait`.
class StatisticsProvider extends ChangeNotifier {
  StatisticsProvider({required this.apiClient, this.recalculationRefreshDelay = const Duration(seconds: 3)}) {
    range = _rangeFor(StatisticsPreset.days30);
  }

  final ApiClient apiClient;

  /// Preracun modela radi Worker u pozadini: zahtjev se objavi, a stanje se osvjezi nakon ove pauze.
  final Duration recalculationRefreshDelay;

  bool loading = false;
  String? error;
  StatisticsData? data;

  StatisticsPreset preset = StatisticsPreset.days30;
  RevenueGranularity granularity = RevenueGranularity.day;
  late DateTimeRange range;

  /// Tabela preporucivanih jela ima vlastitu stranicu, sortiranje, pretragu i filter; raspon datuma dijeli s ostalim grafovima.
  static const recommendationPageSize = 10;
  static const _itemSortFields = {0: 'name', 2: 'shown', 3: 'clicked', 4: 'ctr'};

  bool recalculationRequested = false;

  PagedResult<RecommendationItemStat>? recommendationItems;
  bool recommendationItemsLoading = false;
  int recommendationItemsPage = 1;
  int recommendationSortColumn = 2;
  bool recommendationSortAscending = false;
  bool onlyWithoutClicks = false;
  String recommendationSearch = '';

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
  int _itemsLoadId = 0;

  Map<String, dynamic> get _dates => {'dateFrom': apiDateOnly(range.start), 'dateTo': apiDateOnly(range.end)};

  Map<String, dynamic> get _recommendationItemsQuery => {
        ..._dates,
        'page': recommendationItemsPage,
        'pageSize': recommendationPageSize,
        'sortBy': _itemSortFields[recommendationSortColumn],
        'sortDesc': !recommendationSortAscending,
        'onlyWithoutClicks': onlyWithoutClicks,
        if (recommendationSearch.isNotEmpty) 'search': recommendationSearch,
      };

  Future<void> setRecommendationPage(int page) {
    recommendationItemsPage = page;
    return loadRecommendationItems();
  }

  Future<void> sortRecommendationItems(int columnIndex, bool ascending) {
    if (!_itemSortFields.containsKey(columnIndex)) return Future.value();
    recommendationSortColumn = columnIndex;
    recommendationSortAscending = ascending;
    recommendationItemsPage = 1;
    return loadRecommendationItems();
  }

  Future<void> setOnlyWithoutClicks(bool value) {
    onlyWithoutClicks = value;
    recommendationItemsPage = 1;
    return loadRecommendationItems();
  }

  Future<void> searchRecommendationItems(String value) {
    final trimmed = value.trim();
    if (trimmed == recommendationSearch) return Future.value();
    recommendationSearch = trimmed;
    recommendationItemsPage = 1;
    return loadRecommendationItems();
  }

  /// Trazi preracun modela preporuka (isti dogadjaj kao nocni zadatak), pa nakon pauze osvjezava stanje modela.
  Future<void> requestRecalculation() async {
    recalculationRequested = true;
    notifyListeners();
    try {
      await apiClient.post('/api/admin/recommender/recalculate');
      await Future<void>.delayed(recalculationRefreshDelay);
      await refreshRecommenderStatus();
    } finally {
      recalculationRequested = false;
      notifyListeners();
    }
  }

  Future<void> refreshRecommenderStatus() async {
    final json = await apiClient.get('/api/admin/recommender/status') as JsonMap;
    final current = data;
    if (current == null) return;
    data = StatisticsData(
      revenue: current.revenue,
      ordersByStatus: current.ordersByStatus,
      averageOrderValue: current.averageOrderValue,
      topItems: current.topItems,
      zoneOccupancy: current.zoneOccupancy,
      averageRating: current.averageRating,
      recommendationSummary: current.recommendationSummary,
      recommendationCtr: current.recommendationCtr,
      recommenderStatus: RecommenderStatus.fromJson(json),
      peakHours: current.peakHours,
      waiters: current.waiters,
    );
    notifyListeners();
  }

  /// Ponovo ucitava samo tabelu preporucivanih jela (promjena stranice, sortiranja, pretrage ili filtera).
  Future<void> loadRecommendationItems() async {
    final loadId = ++_itemsLoadId;
    recommendationItemsLoading = true;
    notifyListeners();
    try {
      final page = await apiClient.getPaged(
        '/api/statistics/recommendations/items',
        RecommendationItemStat.fromJson,
        query: _recommendationItemsQuery,
      );
      if (loadId != _itemsLoadId) return;
      recommendationItems = page;
      error = null;
    } catch (e) {
      if (loadId != _itemsLoadId) return;
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju preporučenih jela.';
    }
    recommendationItemsLoading = false;
    notifyListeners();
  }

  Future<void> load() async {
    final loadId = ++_loadId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final dates = _dates;
      recommendationItemsPage = 1;
      _itemsLoadId++;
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
        apiClient.get('/api/statistics/recommendations/summary', query: dates),
        apiClient.get('/api/statistics/recommendations/ctr-over-time', query: {
          ...dates,
          'period': granularity == RevenueGranularity.month ? 'Month' : 'Day',
        }),
        apiClient.getPaged(
          '/api/statistics/recommendations/items',
          RecommendationItemStat.fromJson,
          query: _recommendationItemsQuery,
        ),
        apiClient.get('/api/admin/recommender/status'),
        apiClient.get('/api/statistics/peak-hours', query: dates),
        apiClient.get('/api/statistics/waiters', query: dates),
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
        recommendationSummary: RecommendationSummary.fromJson(results[6] as JsonMap),
        recommendationCtr: list(results[7], RecommendationCtrPoint.fromJson),
        recommenderStatus: RecommenderStatus.fromJson(results[9] as JsonMap),
        peakHours: list(results[10], PeakHour.fromJson),
        waiters: list(results[11], WaiterStat.fromJson),
      );
      recommendationItems = results[8] as PagedResult<RecommendationItemStat>;
    } catch (e) {
      if (loadId != _loadId) return;
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju statistike.';
    }
    loading = false;
    notifyListeners();
  }
}
