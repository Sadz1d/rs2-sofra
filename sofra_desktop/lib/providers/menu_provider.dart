import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/inventory_item.dart';
import '../models/lookup_option.dart';
import '../models/menu_item.dart';
import '../models/menu_item_ingredient.dart';
import '../models/paged_result.dart';
import '../models/serving_period.dart';
import '../services/api_client.dart';

class MenuProvider extends ChangeNotifier {
  MenuProvider({required this.apiClient});

  final ApiClient apiClient;

  // --- Sifarnici za filtere i formu (ucitaju se jednom) ---
  List<LookupOption> categories = [];
  List<LookupOption> allergens = [];
  List<LookupOption> dietaryTags = [];
  List<InventoryItem> inventoryOptions = [];
  bool lookupsLoading = false;
  String? lookupsError;

  Future<void> loadLookups() async {
    lookupsLoading = true;
    lookupsError = null;
    notifyListeners();
    try {
      final categoriesFuture = apiClient.getPaged('/api/menu-categories', LookupOption.fromJson, query: {'pageSize': 100});
      final allergensFuture = apiClient.getPaged('/api/allergens', LookupOption.fromJson, query: {'pageSize': 100});
      final tagsFuture = apiClient.getPaged('/api/dietary-tags', LookupOption.fromJson, query: {'pageSize': 100});
      final inventoryFuture = apiClient.getPaged(
        '/api/inventory-items',
        InventoryItem.fromJson,
        query: {'pageSize': 100, 'isActive': true, 'sortBy': 'name'},
      );
      final results = await Future.wait([categoriesFuture, allergensFuture, tagsFuture, inventoryFuture]);
      categories = (results[0] as PagedResult<LookupOption>).items;
      allergens = (results[1] as PagedResult<LookupOption>).items;
      dietaryTags = (results[2] as PagedResult<LookupOption>).items;
      inventoryOptions = (results[3] as PagedResult<InventoryItem>).items;
    } catch (e) {
      lookupsError = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju šifarnika.';
    } finally {
      lookupsLoading = false;
      notifyListeners();
    }
  }

  // --- Lista jela ---
  PagedResult<MenuItem>? page;
  bool listLoading = false;
  String? listError;

  int pageNumber = 1;
  String search = '';
  int? categoryId;
  bool? isAvailable;
  double? minPrice;
  double? maxPrice;
  int? allergenId;
  int? dietaryTagId;
  ServingPeriod? servingPeriod;

  Future<void> loadList() async {
    listLoading = true;
    listError = null;
    notifyListeners();
    try {
      page = await apiClient.getPaged(
        '/api/menu-items',
        MenuItem.fromJson,
        query: {
          'page': pageNumber,
          'pageSize': 10,
          if (search.isNotEmpty) 'search': search,
          if (categoryId != null) 'categoryId': categoryId,
          if (isAvailable != null) 'isAvailable': isAvailable,
          if (minPrice != null) 'minPrice': minPrice,
          if (maxPrice != null) 'maxPrice': maxPrice,
          if (allergenId != null) 'allergenId': allergenId,
          if (dietaryTagId != null) 'dietaryTagId': dietaryTagId,
          if (servingPeriod != null) 'servingPeriod': servingPeriod!.bit,
        },
      );
    } catch (e) {
      listError = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju menija.';
    } finally {
      listLoading = false;
      notifyListeners();
    }
  }

  void setPage(int p) {
    pageNumber = p;
    loadList();
  }

  void setFilters({
    String? search,
    int? categoryId,
    bool clearCategory = false,
    bool? isAvailable,
    bool clearAvailable = false,
    double? minPrice,
    double? maxPrice,
    int? allergenId,
    bool clearAllergen = false,
    int? dietaryTagId,
    bool clearDietaryTag = false,
    ServingPeriod? servingPeriod,
    bool clearServingPeriod = false,
  }) {
    if (search != null) this.search = search;
    if (clearCategory) {
      this.categoryId = null;
    } else if (categoryId != null) {
      this.categoryId = categoryId;
    }
    if (clearAvailable) {
      this.isAvailable = null;
    } else if (isAvailable != null) {
      this.isAvailable = isAvailable;
    }
    this.minPrice = minPrice;
    this.maxPrice = maxPrice;
    if (clearAllergen) {
      this.allergenId = null;
    } else if (allergenId != null) {
      this.allergenId = allergenId;
    }
    if (clearDietaryTag) {
      this.dietaryTagId = null;
    } else if (dietaryTagId != null) {
      this.dietaryTagId = dietaryTagId;
    }
    if (clearServingPeriod) {
      this.servingPeriod = null;
    } else if (servingPeriod != null) {
      this.servingPeriod = servingPeriod;
    }
    pageNumber = 1;
    loadList();
  }

  // --- CRUD ---
  Future<int> createItem({
    required String name,
    String? description,
    required double price,
    required int menuCategoryId,
    required Set<ServingPeriod> servingPeriods,
    required bool isAvailable,
    required List<int> allergenIds,
    required List<int> dietaryTagIds,
  }) async {
    final json = await apiClient.post('/api/menu-items', body: {
      'name': name,
      'description': description,
      'price': price,
      'menuCategoryId': menuCategoryId,
      'servingPeriods': ServingPeriod.toBitmask(servingPeriods),
      'isAvailable': isAvailable,
      'allergenIds': allergenIds,
      'dietaryTagIds': dietaryTagIds,
    }) as Map<String, dynamic>;
    await loadList();
    return json['id'] as int;
  }

  Future<void> updateItem(
    int id, {
    required String name,
    String? description,
    required double price,
    required int menuCategoryId,
    required Set<ServingPeriod> servingPeriods,
    required bool isAvailable,
    required List<int> allergenIds,
    required List<int> dietaryTagIds,
  }) async {
    await apiClient.put('/api/menu-items/$id', body: {
      'name': name,
      'description': description,
      'price': price,
      'menuCategoryId': menuCategoryId,
      'servingPeriods': ServingPeriod.toBitmask(servingPeriods),
      'isAvailable': isAvailable,
      'allergenIds': allergenIds,
      'dietaryTagIds': dietaryTagIds,
    });
    await loadList();
  }

  Future<void> deleteItem(int id) async {
    await apiClient.delete('/api/menu-items/$id');
    await loadList();
  }

  Future<void> uploadImage(int id, List<int> fileBytes, String filename) async {
    await apiClient.postMultipart(
      '/api/menu-items/$id/image',
      fileField: 'file',
      fileBytes: fileBytes,
      filename: filename,
    );
    await loadList();
  }

  // --- Normativ ---
  Future<List<MenuItemIngredient>> getIngredients(int id) async {
    final json = await apiClient.get('/api/menu-items/$id/ingredients') as List<dynamic>;
    return json.map((e) => MenuItemIngredient.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> updateIngredients(int id, List<({int inventoryItemId, double quantity})> lines) async {
    await apiClient.put('/api/menu-items/$id/ingredients', body: {
      'ingredients': [
        for (final line in lines) {'inventoryItemId': line.inventoryItemId, 'quantity': line.quantity},
      ],
    });
  }
}
