import '../models/promotion.dart';
import 'api_client.dart';

class PromotionService {
  PromotionService(this._api);

  final ApiClient _api;

  /// Promocije koje su sada stvarno iskoristive (aktivne, u periodu vazenja, s preostalim upotrebama) -
  /// to odlucuje server (`isCurrentlyValid`), klijent ne uporedjuje datume.
  Future<List<Promotion>> currentlyValid() async =>
      (await _api.getPaged('/api/promotions', Promotion.fromJson, query: {'isCurrentlyValid': true, 'pageSize': 10})).items;
}
