import 'package:flutter/foundation.dart';

import '../constants/roles.dart';
import '../models/api_exception.dart';
import '../models/auth_response.dart';
import '../models/current_user.dart';
import '../services/auth_service.dart';
import '../services/signalr_service.dart';
import '../services/token_store.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// Drzi trenutnog korisnika i status prijave; ekrani ovo posmatraju preko provider-a i ne zovu AuthService
/// direktno. Greske formi (po poljima) se ne cuvaju ovdje - [ApiException] se baca pozivaocu da ih prikaze ispod polja.
class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.authService, required this.tokenStore, required this.signalRService});

  final AuthService authService;
  final TokenStore tokenStore;
  final SignalRService signalRService;

  AuthStatus status = AuthStatus.unknown;

  /// Poruka na login ekranu koja nije greska polja forme (istekla sesija, nije Gost, server nedostupan).
  String? lastError;

  /// Informativna poruka na login ekranu (npr. nakon promjene lozinke).
  String? lastNotice;

  CurrentUser? get currentUser => tokenStore.currentUser;
  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// Poziva se jednom pri pokretanju (iz main.dart): pokusava obnoviti prijavu iz sacuvanih tokena.
  Future<void> bootstrap() async {
    try {
      final restored = await authService.tryAutoLogin();
      if (restored == null || !await _acceptGuestOnly(restored)) {
        _setUnauthenticated();
        return;
      }
      _setAuthenticated();
    } on ApiException catch (e) {
      // Server trenutno nije dostupan: sesija ostaje sacuvana, korisnik moze ponovo pokusati.
      lastError = e.message;
      _setUnauthenticated();
    }
  }

  /// Baca [ApiException] (npr. 400 "Pogresno korisnicko ime ili lozinka.") - login ekran je prikazuje u formi.
  /// Vraca false kad je prijavljen korisnik koji nije Gost (poruka je u [lastError]).
  Future<bool> login({required String username, required String password}) async {
    _clearMessages();
    final auth = await authService.login(username: username, password: password);
    return _finishSignIn(auth);
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String? phone,
  }) async {
    _clearMessages();
    final auth = await authService.register(
      username: username,
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
      phone: phone,
    );
    return _finishSignIn(auth);
  }

  Future<void> forgotPassword(String email) => authService.forgotPassword(email);

  Future<void> resetPassword({required String email, required String code, required String newPassword}) async {
    await authService.resetPassword(email: email, code: code, newPassword: newPassword);
    lastNotice = 'Lozinka je promijenjena. Prijavite se novom lozinkom.';
    lastError = null;
    notifyListeners();
  }

  /// Server opoziva sve refresh tokene pri promjeni lozinke, pa se korisnik odmah vraca na login.
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    await authService.changePassword(currentPassword: currentPassword, newPassword: newPassword);
    await logout();
    lastNotice = 'Lozinka je promijenjena. Prijavite se novom lozinkom.';
    notifyListeners();
  }

  /// Poziva ga ProfileProvider (kasnije) nakon izmjene vlastitog profila da zaglavlje odmah prikaze nove podatke.
  Future<void> updateCurrentUser(CurrentUser user) async {
    await tokenStore.updateUser(user);
    notifyListeners();
  }

  Future<void> logout() async {
    await signalRService.disconnect();
    await authService.logout();
    lastError = null;
    lastNotice = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Poziva ga ApiClient kad server odbije osvjezavanje tokena usred zahtjeva - forsira odjavu i povratak
  /// na login. Tokeni su vec obrisani u TokenStore-u.
  void handleSessionExpired() {
    signalRService.disconnect();
    lastError = 'Sesija je istekla. Prijavite se ponovo.';
    lastNotice = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Stara poruka (istekla sesija, "nije gost") ne smije ostati na ekranu dok traje nova prijava.
  void _clearMessages() {
    if (lastError == null && lastNotice == null) return;
    lastError = null;
    lastNotice = null;
    notifyListeners();
  }

  Future<bool> _finishSignIn(AuthResponse auth) async {
    if (!await _acceptGuestOnly(auth)) {
      _setUnauthenticated();
      return false;
    }
    lastError = null;
    lastNotice = null;
    _setAuthenticated();
    return true;
  }

  /// Mobilna aplikacija je za goste: osoblje koristi desktop. Za drugu ulogu se sesija odmah zatvara (i na serveru).
  Future<bool> _acceptGuestOnly(AuthResponse auth) async {
    if (auth.user.hasRole(Roles.gost)) return true;
    await authService.logout();
    lastError =
        'Ova aplikacija je namijenjena gostima restorana. '
        'Osoblje se prijavljuje u desktop aplikaciju.';
    return false;
  }

  void _setAuthenticated() {
    status = AuthStatus.authenticated;
    notifyListeners();
    // Veza se podize u pozadini: pad SignalR-a ne smije blokirati ulazak u aplikaciju (servis sam ponavlja pokusaje).
    signalRService.connect();
  }

  void _setUnauthenticated() {
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
