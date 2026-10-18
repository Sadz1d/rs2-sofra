import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/current_user.dart';
import '../models/lookup_option.dart';
import '../models/staff_member.dart';
import '../services/api_client.dart';
import 'auth_provider.dart';

/// Vlastiti profil prijavljenog korisnika (/api/users/me). Nakon svake uspjesne izmjene
/// osvjezava i [AuthProvider.currentUser] da topbar odmah prikaze novo ime i sliku.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider({required this.apiClient, required this.authProvider});

  final ApiClient apiClient;
  final AuthProvider authProvider;

  bool loading = false;
  String? error;
  StaffMember? profile;
  List<LookupOption> cities = [];

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final (me, cityPage) = await (
        apiClient.get('/api/users/me'),
        apiClient.getPaged('/api/cities', LookupOption.fromJson, query: {'pageSize': 100}),
      ).wait;
      profile = StaffMember.fromJson(me as JsonMap);
      cities = cityPage.items;
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju profila.';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> changePassword({required String currentPassword, required String newPassword}) =>
      apiClient.post('/api/auth/change-password', body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });

  /// Snima lične podatke, pa (ako je odabrana) sliku - dva odvojena poziva. Profil i topbar se
  /// osvjezavaju nakon svakog koraka koji uspije, pa ostaju tacni i kad upload slike padne.
  Future<void> save({
    required String firstName,
    required String lastName,
    String? phone,
    int? cityId,
    List<int>? imageBytes,
    String? imageFileName,
  }) async {
    final updated = await apiClient.put('/api/users/me', body: {
      'firstName': firstName,
      'lastName': lastName,
      'phone': phone,
      'cityId': cityId,
    }) as JsonMap;
    await _apply(updated);

    if (imageBytes != null && imageFileName != null) {
      final withImage = await apiClient.postMultipart(
        '/api/users/me/image',
        fileField: 'file',
        fileBytes: imageBytes,
        filename: imageFileName,
      ) as JsonMap;
      await _apply(withImage);
    }
  }

  Future<void> _apply(JsonMap json) async {
    profile = StaffMember.fromJson(json);
    await authProvider.updateCurrentUser(CurrentUser.fromJson(json));
    notifyListeners();
  }
}
