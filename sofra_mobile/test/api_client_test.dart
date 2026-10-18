import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/token_store.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TokenStore tokens;

  setUp(() async {
    tokens = newTokenStore();
    await tokens.save(
      accessToken: 'old-access',
      refreshToken: 'old-refresh',
      accessTokenExpiresAtUtc: DateTime.now().toUtc().add(const Duration(minutes: 10)),
      user: testUser(),
    );
  });

  test('dodaje Authorization header i parsira PagedResult', () async {
    final seen = <http.Request>[];
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        seen.add(request);
        return jsonResponse({
          'items': [
            {'name': 'a'},
            {'name': 'b'},
          ],
          'totalCount': 5,
          'page': 1,
          'pageSize': 2,
        });
      }),
    );

    final result = await client.getPaged(
      '/api/menu-items',
      (json) => json['name'] as String,
      query: {'search': 'ćevapi', 'page': 1, 'skipped': null},
    );

    expect(result.items, ['a', 'b']);
    expect(result.totalCount, 5);
    expect(result.hasMore, isTrue);
    expect(seen.single.headers['Authorization'], 'Bearer old-access');
    expect(seen.single.url.queryParameters, {'search': 'ćevapi', 'page': '1'});
  });

  test('lista u upitu postaje ponovljen parametar', () async {
    late Uri seen;
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        seen = request.url;
        return jsonResponse({});
      }),
    );

    await client.get('/api/orders', query: {'status': [1, 2], 'pageSize': 5});

    expect(seen.queryParametersAll['status'], ['1', '2']);
    expect(seen.queryParameters['pageSize'], '5');
  });

  test('422 postaje ApiException s greskama po poljima', () async {
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient(
        (_) async => jsonResponse({
          'message': 'Jedan ili više unesenih podataka nisu ispravni.',
          'errors': {
            'Email': ['E-mail mora biti u ispravnom formatu (npr. ime@domena.com).'],
          },
        }, 422),
      ),
    );

    await expectLater(
      client.post('/api/auth/register', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.errorsFor('email'), 'errorsFor', [
              'E-mail mora biti u ispravnom formatu (npr. ime@domena.com).',
            ])
            .having((e) => e.isNetworkError, 'isNetworkError', isFalse),
      ),
    );
  });

  test('poruka bez polja (400) se prosljedjuje korisniku', () async {
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient(
        (_) async => jsonResponse({'message': 'Kod je nevažeći ili je istekao.', 'errors': null}, 400),
      ),
    );

    await expectLater(
      client.post('/api/auth/reset-password', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', 'Kod je nevažeći ili je istekao.')
            .having((e) => e.fieldErrors, 'fieldErrors', isNull),
      ),
    );
  });

  test('401 -> jedno osvjezavanje tokena pa ponovljen zahtjev s novim tokenom', () async {
    final calls = <String>[];
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        calls.add('${request.method} ${request.url.path} ${request.headers['Authorization'] ?? ''}');
        if (request.url.path == '/api/auth/refresh') {
          expect(jsonDecode(request.body), {'refreshToken': 'old-refresh'});
          return jsonResponse(authBody(access: 'new-access', refresh: 'new-refresh'));
        }
        return request.headers['Authorization'] == 'Bearer new-access'
            ? jsonResponse({'ok': true})
            : jsonResponse({'message': 'x'}, 401);
      }),
    );

    final result = await client.get('/api/orders') as Map<String, dynamic>;

    expect(result['ok'], isTrue);
    expect(calls, [
      'GET /api/orders Bearer old-access',
      'POST /api/auth/refresh ',
      'GET /api/orders Bearer new-access',
    ]);
    expect(tokens.accessToken, 'new-access');
    expect(tokens.refreshToken, 'new-refresh');
  });

  test('vise istovremenih 401 dijeli jedno osvjezavanje', () async {
    var refreshCalls = 0;
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return jsonResponse(authBody(access: 'new-access', refresh: 'new-refresh'));
        }
        return request.headers['Authorization'] == 'Bearer new-access'
            ? jsonResponse({'ok': true})
            : jsonResponse({'message': 'x'}, 401);
      }),
    );

    await Future.wait([client.get('/api/a'), client.get('/api/b'), client.get('/api/c')]);

    expect(refreshCalls, 1);
  });

  test('server odbije refresh -> sesija zavrsena, tokeni obrisani, korisnik odjavljen', () async {
    var sessionExpired = 0;
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') {
          return jsonResponse({'message': 'Refresh token nije validan ili je istekao.'}, 400);
        }
        return jsonResponse({'message': 'x'}, 401);
      }),
    )..onSessionExpired = () => sessionExpired++;

    await expectLater(
      client.get('/api/orders'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );

    expect(sessionExpired, 1);
    expect(tokens.accessToken, isNull);
    expect(tokens.refreshToken, isNull);
  });

  test('prekid mreze nije razlog za odjavu', () async {
    var sessionExpired = 0;
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((_) async => throw http.ClientException('nema mreze')),
    )..onSessionExpired = () => sessionExpired++;

    await expectLater(
      client.get('/api/orders'),
      throwsA(isA<ApiException>().having((e) => e.isNetworkError, 'network', isTrue)),
    );

    expect(sessionExpired, 0);
    expect(tokens.refreshToken, 'old-refresh');
  });

  test('401 na /api/auth/* ne pokrece osvjezavanje (pogresna lozinka ostaje gresla forme)', () async {
    var refreshCalls = 0;
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') refreshCalls++;
        return jsonResponse({'message': 'Pogrešno korisničko ime ili lozinka.'}, 401);
      }),
    );

    await expectLater(client.post('/api/auth/login', body: {}), throwsA(isA<ApiException>()));
    expect(refreshCalls, 0);
  });

  test('validAccessToken osvjezava token koji uskoro istice (SignalR reconnect)', () async {
    await tokens.save(
      accessToken: 'stari',
      refreshToken: 'old-refresh',
      accessTokenExpiresAtUtc: DateTime.now().toUtc().add(const Duration(seconds: 5)),
      user: testUser(),
    );
    final client = ApiClient(
      tokenStore: tokens,
      client: MockClient((_) async => jsonResponse(authBody(access: 'svjez', refresh: 'new-refresh'))),
    );

    expect(await client.validAccessToken(), 'svjez');
  });

  test('validAccessToken ne dira vazeci token', () async {
    final client = ApiClient(tokenStore: tokens, client: MockClient((_) async => fail('nema poziva')));

    expect(await client.validAccessToken(), 'old-access');
  });
}
