import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/lookup_config.dart';
import '../models/lookup_option.dart';
import '../models/paged_result.dart';
import '../services/api_client.dart';

/// Stanje jedinog ekrana "Sifarnici": odabrani sifarnik, njegova trenutna stranica, pretraga
/// i (samo za gradove) filter po drzavi. CRUD ide kroz iste metode za sve sifarnike.
class LookupsProvider extends ChangeNotifier {
  LookupsProvider({required this.apiClient});

  static const pageSize = 15;

  final ApiClient apiClient;

  LookupConfig selected = kLookups.first;
  List<JsonMap> items = [];
  int page = 1;
  int totalCount = 0;
  String search = '';
  int? countryFilter;
  bool loading = false;
  String? error;

  List<LookupOption> countries = [];
  String? countriesError;

  int _loadId = 0;

  int get totalPages => (totalCount / pageSize).ceil();

  Future<void> select(LookupConfig config) {
    if (config.id == selected.id) return Future.value();
    selected = config;
    page = 1;
    search = '';
    countryFilter = null;
    items = [];
    totalCount = 0;
    return load();
  }

  Future<void> setSearch(String value) {
    search = value.trim();
    page = 1;
    return load();
  }

  Future<void> setCountryFilter(int? countryId) {
    countryFilter = countryId;
    page = 1;
    return load();
  }

  Future<void> goToPage(int newPage) {
    page = newPage;
    return load();
  }

  Future<void> load() async {
    final loadId = ++_loadId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await _fetchPage();
      if (loadId != _loadId) return;
      items = result.items;
      totalCount = result.totalCount;
    } catch (e) {
      if (loadId != _loadId) return;
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju šifarnika.';
    }
    loading = false;
    notifyListeners();
  }

  Future<PagedResult<JsonMap>> _fetchPage() {
    return apiClient.getPaged<JsonMap>(
      selected.path,
      (json) => json,
      query: {
        'page': page,
        'pageSize': pageSize,
        if (search.isNotEmpty) 'search': search,
        if (selected.filtersByCountry && countryFilter != null) 'countryId': countryFilter,
      },
    );
  }

  Future<void> loadCountries() async {
    try {
      final result = await apiClient.getPaged('/api/countries', LookupOption.fromJson, query: {'pageSize': 100});
      countries = result.items;
      countriesError = null;
    } catch (e) {
      countriesError = e is ApiException ? e.message : 'Države nije moguće učitati.';
    }
    notifyListeners();
  }

  /// Kreira (id == null) ili mijenja zapis; slika (samo kategorije jela) se salje poslije snimanja
  /// i lista se osvjezava tek nakon uploada.
  Future<JsonMap> save(
    LookupConfig config, {
    int? id,
    required Map<String, dynamic> body,
    List<int>? imageBytes,
    String? imageFileName,
  }) async {
    var saved = (id == null
        ? await apiClient.post(config.path, body: body)
        : await apiClient.put('${config.path}/$id', body: body)) as JsonMap;

    try {
      if (config.hasImage && imageBytes != null && imageFileName != null) {
        saved = await apiClient.postMultipart(
          '${config.path}/${saved['id']}/image',
          fileField: 'file',
          fileBytes: imageBytes,
          filename: imageFileName,
        ) as JsonMap;
      }
    } finally {
      await _refreshAfterChange(config);
    }
    return saved;
  }

  Future<void> delete(LookupConfig config, int id) async {
    await apiClient.delete('${config.path}/$id');
    if (config.id == selected.id && items.length == 1 && page > 1) page--;
    await _refreshAfterChange(config);
  }

  Future<void> _refreshAfterChange(LookupConfig config) async {
    await Future.wait([
      if (config.id == selected.id) load(),
      if (config.id == kCountriesLookup.id) loadCountries(),
    ]);
  }
}
