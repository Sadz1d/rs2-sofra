import '../models/dining_table.dart';
import 'api_client.dart';

class TableService {
  TableService(this._api);

  final ApiClient _api;

  /// Sto za kod sa QR naljepnice (ili rucno unesen); 404 s razlogom ako kod ne postoji ili sto nije aktivan.
  Future<DiningTable> byCode(String code) async =>
      DiningTable.fromJson(await _api.get('/api/tables/by-code/${Uri.encodeComponent(code.trim())}') as JsonMap);
}
