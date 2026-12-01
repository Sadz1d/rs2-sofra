import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/promotion.dart';
import '../services/api_client.dart';

/// Promocije su ogranicen skup (rijetko vise od desetak odjednom) - ucitava se sve
/// i filtrira na klijentu, isti obrazac kao Zalihe. Mockup nema paginaciju.
class PromotionsProvider extends ChangeNotifier {
  PromotionsProvider({required this.apiClient});

  final ApiClient apiClient;

  bool loading = false;
  String? error;
  List<Promotion> promotions = [];

  Future<void> loadAll() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final page = await apiClient.getPaged('/api/promotions', Promotion.fromJson, query: {'pageSize': 100, 'sortBy': 'validFrom', 'sortDesc': true});
      promotions = page.items;
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju promocija.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> createPromotion({
    required String name,
    required String code,
    required DiscountType discountType,
    required double value,
    required PromotionScope scope,
    int? menuCategoryId,
    required DateTime validFrom,
    required DateTime validTo,
    int? maxUses,
    double? minOrderAmount,
    required bool isActive,
  }) async {
    await apiClient.post('/api/promotions', body: {
      'name': name,
      'code': code,
      'discountType': discountType.value,
      'value': value,
      'scope': scope.value,
      'menuCategoryId': menuCategoryId,
      'validFrom': validFrom.toUtc().toIso8601String(),
      'validTo': validTo.toUtc().toIso8601String(),
      'maxUses': maxUses,
      'minOrderAmount': minOrderAmount,
      'isActive': isActive,
    });
    await loadAll();
  }

  Future<void> updatePromotion(
    int id, {
    required String name,
    required String code,
    required DiscountType discountType,
    required double value,
    required PromotionScope scope,
    int? menuCategoryId,
    required DateTime validFrom,
    required DateTime validTo,
    int? maxUses,
    double? minOrderAmount,
    required bool isActive,
  }) async {
    await apiClient.put('/api/promotions/$id', body: {
      'name': name,
      'code': code,
      'discountType': discountType.value,
      'value': value,
      'scope': scope.value,
      'menuCategoryId': menuCategoryId,
      'validFrom': validFrom.toUtc().toIso8601String(),
      'validTo': validTo.toUtc().toIso8601String(),
      'maxUses': maxUses,
      'minOrderAmount': minOrderAmount,
      'isActive': isActive,
    });
    await loadAll();
  }

  Future<void> deletePromotion(int id) async {
    await apiClient.delete('/api/promotions/$id');
    await loadAll();
  }
}
