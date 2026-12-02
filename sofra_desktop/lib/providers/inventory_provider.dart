import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;

import '../models/api_exception.dart';
import '../models/inventory_item.dart';
import '../models/inventory_transaction.dart';
import '../models/lookup_option.dart';
import '../models/paged_result.dart';
import '../models/unit_of_measure.dart';
import '../services/api_client.dart';
import '../utils/formatting.dart';

/// Zalihe su ograničen šifarnik (desetine artikala, ne rastuca transakciona lista) - ucitava se
/// cijela odjednom i filtrira na klijentu, isti obrazac kao TablesProvider za stolove.
class InventoryProvider extends ChangeNotifier {
  InventoryProvider({required this.apiClient});

  final ApiClient apiClient;

  bool loading = false;
  String? error;
  List<InventoryItem> items = [];
  List<LookupOption> categories = [];
  List<UnitOfMeasure> units = [];

  Future<void> loadAll() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final itemsFuture = apiClient.getAllPages(
        '/api/inventory-items',
        InventoryItem.fromJson,
        query: {'isActive': true, 'sortBy': 'name'});
      final categoriesFuture = apiClient.getAllPages('/api/inventory-categories', LookupOption.fromJson);
      final unitsFuture = apiClient.getAllPages('/api/units', UnitOfMeasure.fromJson);
      final results = await Future.wait([itemsFuture, categoriesFuture, unitsFuture]);
      items = (results[0] as PagedResult<InventoryItem>).items;
      categories = (results[1] as PagedResult<LookupOption>).items;
      units = (results[2] as PagedResult<UnitOfMeasure>).items;
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju zaliha.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Vraca Id nove namirnice (forma jela je odmah bira kao sastojak).
  Future<int> createItem({
    required String name,
    required int inventoryCategoryId,
    required int unitOfMeasureId,
    required double minQuantity,
    double? unitCost,
  }) async {
    final json = await apiClient.post('/api/inventory-items', body: {
      'name': name,
      'inventoryCategoryId': inventoryCategoryId,
      'unitOfMeasureId': unitOfMeasureId,
      'minQuantity': minQuantity,
      'unitCost': unitCost,
      'isActive': true,
    }) as JsonMap;
    await loadAll();
    return json['id'] as int;
  }

  Future<void> updateItem(
    int id, {
    required String name,
    required int inventoryCategoryId,
    required int unitOfMeasureId,
    required double minQuantity,
    double? unitCost,
    required bool isActive,
  }) async {
    await apiClient.put('/api/inventory-items/$id', body: {
      'name': name,
      'inventoryCategoryId': inventoryCategoryId,
      'unitOfMeasureId': unitOfMeasureId,
      'minQuantity': minQuantity,
      'unitCost': unitCost,
      'isActive': isActive,
    });
    await loadAll();
  }

  Future<void> deleteItem(int id) async {
    await apiClient.delete('/api/inventory-items/$id');
    await loadAll();
  }

  Future<void> adjust(int id, {required InventoryTransactionType type, required double quantity, String? note}) async {
    await apiClient.post('/api/inventory-items/$id/adjust', body: {
      'type': type.value,
      'quantity': quantity,
      'note': note,
    });
    await loadAll();
  }

  /// Historija kretanja svih artikala; period se salje kao raspon datuma (uključivo).
  Future<PagedResult<InventoryMovement>> getMovements({
    required int page,
    required int pageSize,
    String search = '',
    int? categoryId,
    InventoryTransactionType? type,
    DateTimeRange? range,
  }) =>
      apiClient.getPaged(
        '/api/inventory-items/movements',
        InventoryMovement.fromJson,
        query: {
          'page': page,
          'pageSize': pageSize,
          if (search.isNotEmpty) 'search': search,
          'inventoryCategoryId': ?categoryId,
          if (type != null) 'type': type.value,
          if (range != null) ...{'dateFrom': apiDateOnly(range.start), 'dateTo': apiDateOnly(range.end)},
        },
      );

  Future<PagedResult<InventoryTransaction>> getTransactions(int id, {int page = 1}) => apiClient.getPaged(
        '/api/inventory-items/$id/transactions',
        InventoryTransaction.fromJson,
        query: {'page': page, 'pageSize': 10},
      );
}
