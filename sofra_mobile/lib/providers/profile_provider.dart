import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/user_profile.dart';
import '../services/photo_picker.dart';
import '../services/profile_service.dart';
import 'auth_provider.dart';

/// Stanje ekrana profila: podaci gosta sa servera, izmjena slike i podataka. Svaka izmjena osvjezava i sesiju
/// ([AuthProvider.updateCurrentUser]), pa novo ime i slika odmah stizu u zaglavlje pocetnog ekrana.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({required this._service, required this._picker, required this._auth});

  final ProfileService _service;
  final PhotoPicker _picker;
  final AuthProvider _auth;
  bool _disposed = false;

  UserProfile? profile;
  bool loading = true;

  /// Greska prvog ucitavanja (nema sta da se prikaze). Greska osvjezavanja ne brise vec prikazan profil.
  String? error;
  bool uploadingPhoto = false;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      await applyUpdated(await _service.me());
      error = null;
    } on ApiException catch (e) {
      if (profile == null) error = e.message;
    }
    loading = false;
    _notify();
  }

  /// Prima profil nakon izmjene (iz forme ili otpremanja slike) i prenosi ga u sesiju.
  Future<void> applyUpdated(UserProfile updated) async {
    profile = updated;
    _notify();
    await _auth.updateCurrentUser(updated.toCurrentUser());
  }

  /// Bira sliku iz galerije i otprema je kao sliku profila. Vraca poruku greske servera, ili null kad je sve u redu
  /// ili je korisnik odustao od izbora.
  Future<String?> changePhoto() async {
    final photo = await _picker.pickFromGallery();
    if (photo == null) return null;

    uploadingPhoto = true;
    _notify();
    try {
      await applyUpdated(await _service.uploadImage(photo));
      return null;
    } on ApiException catch (e) {
      return e.errorsFor('file')?.first ?? e.message;
    } finally {
      uploadingPhoto = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
