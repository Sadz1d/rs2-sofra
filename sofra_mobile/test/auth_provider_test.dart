import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sofra_mobile/models/api_exception.dart';
import 'package:sofra_mobile/providers/auth_provider.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/auth_service.dart';
import 'package:sofra_mobile/services/token_store.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;
  late FakeSignalRService signalR;

  AuthProvider build(TokenStore tokens, http.Response Function(http.Request request) respond) {
    requests = [];
    signalR = FakeSignalRService();
    final apiClient = ApiClient(
      tokenStore: tokens,
      client: MockClient((request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    return AuthProvider(
      authService: AuthService(apiClient: apiClient, tokenStore: tokens),
      tokenStore: tokens,
      signalRService: signalR,
    );
  }

  Iterable<String> paths() => requests.map((r) => r.url.path);

  group('prijava', () {
    test('gost se prijavljuje, tokeni se cuvaju, SignalR se podize', () async {
      final tokens = newTokenStore();
      final auth = build(tokens, (_) => jsonResponse(authBody()));

      final ok = await auth.login(username: 'mobile', password: 'test');

      expect(ok, isTrue);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.currentUser?.fullName, 'Amina Hodžić');
      expect(tokens.refreshToken, 'refresh-1');
      expect(signalR.connectCalls, 1);
    });

    test('korisnik koji nije Gost dobija poruku i odjavljuje se (i na serveru)', () async {
      final tokens = newTokenStore();
      final auth = build(tokens, (request) {
        return request.url.path == '/api/auth/login'
            ? jsonResponse(authBody(roles: ['Konobar']))
            : http.Response('', 204);
      });

      final ok = await auth.login(username: 'konobar', password: 'test');

      expect(ok, isFalse);
      expect(auth.status, AuthStatus.unauthenticated);
      expect(auth.lastError, contains('namijenjena gostima'));
      expect(tokens.accessToken, isNull);
      expect(paths(), contains('/api/auth/logout'));
      expect(signalR.connectCalls, 0);
    });

    test('pogresna lozinka baca ApiException, a stanje ostaje neprijavljeno', () async {
      final auth = build(
        newTokenStore(),
        (_) => jsonResponse({'message': 'Pogrešno korisničko ime ili lozinka.'}, 400),
      );

      await expectLater(
        auth.login(username: 'x', password: 'y'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Pogrešno korisničko ime ili lozinka.')),
      );
      expect(auth.isAuthenticated, isFalse);
    });
  });

  test('registracija ne salje ulogu i prijavljuje gosta', () async {
    final auth = build(newTokenStore(), (_) => jsonResponse(authBody()));

    await auth.register(
      username: 'novi.gost',
      email: 'novi@sofra.ba',
      password: 'Test1234',
      firstName: 'Novi',
      lastName: 'Gost',
      phone: '',
    );

    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body.keys, unorderedEquals(['username', 'email', 'password', 'firstName', 'lastName']));
    expect(auth.status, AuthStatus.authenticated);
  });

  group('automatska prijava pri pokretanju', () {
    const stored = {
      'sofra_access_token': 'stari-access',
      'sofra_refresh_token': 'stari-refresh',
      'sofra_current_user': '{"id":7,"username":"mobile","email":"mobile@sofra.ba","firstName":"Amina","lastName":"Hodžić","roles":["Gost"]}',
    };

    test('bez sacuvane sesije -> prijava', () async {
      final auth = build(newTokenStore(), (_) => fail('nema poziva'));

      await auth.bootstrap();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(requests, isEmpty);
    });

    test('sacuvana sesija se potvrdi osvjezavanjem i korisnik ulazi bez prijave', () async {
      final tokens = newTokenStore(stored);
      final auth = build(tokens, (_) => jsonResponse(authBody(access: 'a2', refresh: 'r2')));

      await auth.bootstrap();

      expect(auth.status, AuthStatus.authenticated);
      expect(tokens.refreshToken, 'r2');
      expect(signalR.connectCalls, 1);
    });

    test('server odbije refresh token -> prijava, tokeni obrisani', () async {
      final tokens = newTokenStore(stored);
      final auth = build(tokens, (_) => jsonResponse({'message': 'Refresh token nije validan ili je istekao.'}, 400));

      await auth.bootstrap();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(tokens.refreshToken, isNull);
    });

    test('server nedostupan -> prijava s porukom, ali sesija ostaje sacuvana', () async {
      final tokens = newTokenStore(stored);
      final auth = build(tokens, (_) => throw http.ClientException('nema mreze'));

      await auth.bootstrap();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(auth.lastError, contains('povezati'));
      expect(tokens.refreshToken, 'stari-refresh');
    });
  });

  test('promjena lozinke odjavljuje korisnika i ostavlja poruku za login ekran', () async {
    final tokens = newTokenStore();
    final auth = build(tokens, (request) {
      return request.url.path == '/api/auth/login' ? jsonResponse(authBody()) : http.Response('', 204);
    });
    await auth.login(username: 'mobile', password: 'Test1234');

    await auth.changePassword(currentPassword: 'Test1234', newPassword: 'Novalozinka1');

    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.lastNotice, contains('Lozinka je promijenjena'));
    expect(tokens.accessToken, isNull);
    expect(signalR.disconnectCalls, 1);
    final change = requests.firstWhere((r) => r.url.path == '/api/auth/change-password');
    expect(jsonDecode(change.body), {'currentPassword': 'Test1234', 'newPassword': 'Novalozinka1'});
  });

  test('reset lozinke salje e-mail, kod i novu lozinku', () async {
    final auth = build(newTokenStore(), (_) => http.Response('', 204));

    await auth.resetPassword(email: 'mobile@sofra.ba', code: '123456', newPassword: 'Novalozinka1');

    expect(jsonDecode(requests.single.body), {
      'email': 'mobile@sofra.ba',
      'code': '123456',
      'newPassword': 'Novalozinka1',
    });
    expect(auth.lastNotice, isNotNull);
  });

  test('istekla sesija usred rada vraca na prijavu i zaustavlja SignalR', () async {
    final auth = build(newTokenStore(), (_) => jsonResponse(authBody()));
    await auth.login(username: 'mobile', password: 'test');

    auth.handleSessionExpired();

    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.lastError, contains('Sesija je istekla'));
    expect(signalR.disconnectCalls, 1);
  });
}
