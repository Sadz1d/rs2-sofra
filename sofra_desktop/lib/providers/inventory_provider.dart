import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/inventory_item.dart';
import '../models/inventory_transaction.dart';
import '../models/lookup_option.dart';
import '../models/paged_result.dart';
import '../models/unit_of_measure.dart';
import '../services/api_client.dart';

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
      final itemsFuture = apiClient.getPaged(
        '/api/inventory-items',
        InventoryItem.fromJson,
        query: {'pageSize': 100, 'isActive': true, 'sortBy': 'name'},
      );
      final categoriesFuture = apiClient.getPaged('/api/inventory-categories', LookupOption.fromJson, query: {'pageSize': 100});
      final unitsFuture = apiClient.getPaged('/api/units', UnitOfMeasure.fromJson, query: {'pageSize': 100});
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

  Future<void> createItem({
    required String name,
    required int inventoryCategoryId,
    required int unitOfMeasureId,
    required double minQuantity,
    double? unitCost,
  }) async {
    await apiClient.post('/api/inventory-items', body: {
      'name': name,
      'inventoryCategoryId': inventoryCategoryId,
      'unitOfMeasureId': unitOfMeasureId,
      'minQuantity': minQuantity,
      'unitCost': unitCost,
      'isActive': true,
    });
    await loadAll();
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

  Future<PagedResult<InventoryTransaction>> getTransactions(int id, {int page = 1}) => apiClient.getPaged(
        '/api/inventory-items/$id/transactions',
        InventoryTransaction.fromJson,
        query: {'page': page, 'pageSize': 10},
      );
}
