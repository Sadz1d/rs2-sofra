import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/api_exception.dart';
import '../models/auth_response.dart';
import '../models/paged_result.dart';
import 'token_store.dart';

typedef JsonMap = Map<String, dynamic>;

/// Jedini sloj u aplikaciji koji zna za HTTP. Dodaje Authorization header, parsira `PagedResult<T>` i
/// standardizovani ErrorResponse u tipizovanu [ApiException] i na 401 pokusava jedno osvjezavanje tokena
/// pa ponavlja zahtjev - ako ni to ne uspije, sesija se zavrsava (vidi [onSessionExpired]).
class ApiClient {
  ApiClient({required this.tokenStore, http.Client? client}) : _client = client ?? http.Client();

  final TokenStore tokenStore;
  final http.Client _client;

  /// Postavlja AuthProvider nakon konstrukcije (izbjegava kruznu zavisnost ApiClient-AuthProvider) -
  /// poziva se kad server odbije osvjezavanje tokena, tj. refresh token vise ne vazi.
  void Function()? onSessionExpired;

  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:5000');

  static const _timeout = Duration(seconds: 20);
  static const _tokenExpirySkew = Duration(seconds: 30);

  /// Zahtjevi koji istovremeno dobiju 401 dijele jedno osvjezavanje - refresh token se rotira, pa bi
  /// drugi paralelni refresh sa istim (vec potrosenim) tokenom bio odbijen i nepotrebno odjavio korisnika.
  Future<bool>? _refreshInFlight;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);

  Future<dynamic> post(String path, {Object? body}) => _send('POST', path, body: body);

  Future<dynamic> put(String path, {Object? body}) => _send('PUT', path, body: body);

  Future<void> delete(String path) async => _send('DELETE', path);

  /// Binarni odgovor (npr. PDF racun). Greske stizu kao [ApiException] iz istog standardizovanog odgovora.
  Future<Uint8List> getBytes(String path) async {
    final response = await _sendRaw('GET', path);
    // Uspjesan odgovor nije JSON, pa se ne parsira; greska stize u standardizovanom JSON obliku.
    if (response.statusCode < 200 || response.statusCode >= 300) _parseResponse(response);
    return response.bodyBytes;
  }

  /// Slanje datoteke (multipart/form-data) u polju [field], npr. slika profila. Isto kao ostali zahtjevi: na 401 jednom
  /// osvjezava token pa ponavlja slanje, a greske stizu kao [ApiException].
  Future<dynamic> uploadFile(
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    required MediaType contentType,
  }) async {
    final response = await _withRefresh(() async {
      final request = http.MultipartRequest('POST', _uri(path));
      final accessToken = tokenStore.accessToken;
      if (accessToken != null) request.headers['Authorization'] = 'Bearer $accessToken';
      request.files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename, contentType: contentType));
      return _guarded(() async => http.Response.fromStream(await _client.send(request)));
    });
    return _parseResponse(response);
  }

  Future<PagedResult<T>> getPaged<T>(String path, T Function(JsonMap) fromJson, {Map<String, dynamic>? query}) async {
    final json = await get(path, query: query) as JsonMap;
    return PagedResult.fromJson(json, fromJson);
  }

  /// Vazeci access token za SignalR: ako uskoro istice (ili je vec istekao), prvo ga osvjezi - hub ga cita
  /// pri svakom (ponovnom) spajanju, a to se desava i kad aplikacija dugo nije slala HTTP zahtjeve.
  Future<String> validAccessToken() async {
    final expiresAt = tokenStore.accessTokenExpiresAtUtc;
    final needsRefresh = expiresAt != null && expiresAt.isBefore(DateTime.now().toUtc().add(_tokenExpirySkew));
    if (needsRefresh && tokenStore.refreshToken != null) {
      await _refresh();
    }
    return tokenStore.accessToken ?? '';
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    // Lista postaje ponovljen parametar (status=1&status=2), kako ga ASP.NET veze na List<T>.
    final stringQuery = <String, dynamic>{
      for (final entry in (query ?? const <String, dynamic>{}).entries)
        if (entry.value is Iterable)
          entry.key: [for (final value in entry.value as Iterable) value.toString()]
        else if (entry.value != null)
          entry.key: entry.value.toString(),
    };
    return Uri.parse('$baseUrl$normalized').replace(queryParameters: stringQuery.isEmpty ? null : stringQuery);
  }

  Future<dynamic> _send(String method, String path, {Map<String, dynamic>? query, Object? body}) async =>
      _parseResponse(await _sendRaw(method, path, query: query, body: body));

  Future<http.Response> _sendRaw(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    final uri = _uri(path, query);
    final encodedBody = body == null ? null : jsonEncode(body);
    // Login/registracija/refresh sami odredjuju ishod 401 - tu osvjezavanje tokena nema smisla.
    return _withRefresh(() => _request(method, uri, encodedBody), canRefresh: !path.startsWith('/api/auth/'));
  }

  /// Salje zahtjev; na 401 jednom osvjezi token i ponovi slanje, a ako ni tada ne prode, sesija se zavrsava.
  Future<http.Response> _withRefresh(Future<http.Response> Function() send, {bool canRefresh = true}) async {
    var response = await send();
    if (response.statusCode == 401 && canRefresh && tokenStore.refreshToken != null) {
      if (await _refresh()) {
        response = await send();
        if (response.statusCode == 401) {
          await _endSession();
        }
      }
    }
    return response;
  }

  /// Pretvara istek roka i mrezne greske u [ApiException] s porukom za korisnika.
  Future<http.Response> _guarded(Future<http.Response> Function() send) async {
    try {
      return await send().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Server ne odgovara. Pokušajte ponovo.');
    } on http.ClientException {
      throw const ApiException('Nije moguće povezati se sa serverom. Provjerite konekciju.');
    }
  }

  Future<http.Response> _request(String method, Uri uri, String? encodedBody) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final accessToken = tokenStore.accessToken;
    if (accessToken != null) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    return _guarded(
      () => switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encodedBody),
        'PUT' => _client.put(uri, headers: headers, body: encodedBody),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError('Nepodrzana HTTP metoda: $method'),
      },
    );
  }

  Future<bool> _refresh() {
    return _refreshInFlight ??= _doRefresh().whenComplete(() => _refreshInFlight = null);
  }

  /// Server odbije refresh (istekao/opozvan token) -> sesija je gotova. Mrezni problem NIJE razlog za odjavu:
  /// tokeni ostaju, a pozivalac dobije mreznu gresku i moze pokusati ponovo.
  Future<bool> _doRefresh() async {
    final response = await _guarded(
      () => _client.post(
        _uri('/api/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': tokenStore.refreshToken}),
      ),
    );

    if (response.statusCode != 200) {
      await _endSession();
      return false;
    }

    final auth = AuthResponse.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap);
    await tokenStore.save(
      accessToken: auth.accessToken,
      refreshToken: auth.refreshToken,
      accessTokenExpiresAtUtc: auth.accessTokenExpiresAtUtc,
      user: auth.user,
    );
    return true;
  }

  Future<void> _endSession() async {
    await tokenStore.clear();
    onSessionExpired?.call();
  }

  dynamic _parseResponse(http.Response response) {
    final status = response.statusCode;
    final hasBody = response.bodyBytes.isNotEmpty;

    if (status >= 200 && status < 300) {
      return hasBody ? jsonDecode(utf8.decode(response.bodyBytes)) : null;
    }

    JsonMap? errorJson;
    if (hasBody) {
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is JsonMap) errorJson = decoded;
      } on FormatException {
        errorJson = null;
      }
    }

    final message = errorJson?['message'] as String? ?? _fallbackMessage(status);

    Map<String, List<String>>? fieldErrors;
    final errors = errorJson?['errors'];
    if (errors is JsonMap) {
      fieldErrors = {
        for (final entry in errors.entries) entry.key: (entry.value as List<dynamic>).map((e) => e.toString()).toList(),
      };
    }

    throw ApiException(message, statusCode: status, fieldErrors: fieldErrors);
  }

  String _fallbackMessage(int status) => switch (status) {
    400 => 'Zahtjev nije ispravan.',
    401 => 'Sesija je istekla. Prijavite se ponovo.',
    403 => 'Nemate dozvolu za ovu akciju.',
    404 => 'Traženi resurs ne postoji.',
    422 => 'Provjerite unesene podatke.',
    _ => 'Došlo je do greške na serveru. Pokušajte ponovo kasnije.',
  };
}
