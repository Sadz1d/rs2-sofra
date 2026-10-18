import '../models/api_exception.dart';
import '../models/auth_response.dart';
import 'api_client.dart';
import 'token_store.dart';

/// Poziva /api/auth/* i cuva rezultat u TokenStore. AuthProvider ovo omotava u stanje koje UI moze
/// posmatrati (ChangeNotifier); ovaj servis ne zna za widgete.
class AuthService {
  AuthService({required this.apiClient, required this.tokenStore});

  final ApiClient apiClient;
  final TokenStore tokenStore;

  Future<AuthResponse> login({required String username, required String password}) async {
    final json = await apiClient.post('/api/auth/login', body: {'username': username, 'password': password});
    return _saveSession(AuthResponse.fromJson(json as JsonMap));
  }

  /// Uloga se ne salje: server svakog registrovanog korisnika upisuje kao Gost.
  Future<AuthResponse> register({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String? phone,
  }) async {
    final json = await apiClient.post(
      '/api/auth/register',
      body: {
        'username': username,
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
    );
    return _saveSession(AuthResponse.fromJson(json as JsonMap));
  }

  Future<void> forgotPassword(String email) => apiClient.post('/api/auth/forgot-password', body: {'email': email});

  Future<void> resetPassword({required String email, required String code, required String newPassword}) =>
      apiClient.post('/api/auth/reset-password', body: {'email': email, 'code': code, 'newPassword': newPassword});

  Future<void> changePassword({required String currentPassword, required String newPassword}) => apiClient.post(
    '/api/auth/change-password',
    body: {'currentPassword': currentPassword, 'newPassword': newPassword},
  );

  Future<void> logout() async {
    final refreshToken = tokenStore.refreshToken;
    try {
      await apiClient.post('/api/auth/logout', body: {'refreshToken': refreshToken});
    } on ApiException {
      // Sesija je vec nevazeca na serveru ili je nema mreze - lokalna odjava se svakako izvrsava ispod.
    }
    await tokenStore.clear();
  }

  /// Automatska prijava pri pokretanju: ucita sacuvane tokene i potvrdi ih osvjezavanjem (refresh token je mogao
  /// isteci ili biti opozvan). Vraca null kad nema sacuvane sesije ili je server odbio token; mrezna greska se
  /// propusta dalje, a tokeni ostaju - korisnik ne gubi sesiju samo zato sto server trenutno nije dostupan.
  Future<AuthResponse?> tryAutoLogin() async {
    if (!await tokenStore.loadFromStorage()) return null;

    try {
      final json = await apiClient.post('/api/auth/refresh', body: {'refreshToken': tokenStore.refreshToken});
      return await _saveSession(AuthResponse.fromJson(json as JsonMap));
    } on ApiException catch (e) {
      if (e.isNetworkError) rethrow;
      await tokenStore.clear();
      return null;
    }
  }

  Future<AuthResponse> _saveSession(AuthResponse auth) async {
    await tokenStore.save(
      accessToken: auth.accessToken,
      refreshToken: auth.refreshToken,
      accessTokenExpiresAtUtc: auth.accessTokenExpiresAtUtc,
      user: auth.user,
    );
    return auth;
  }
}
