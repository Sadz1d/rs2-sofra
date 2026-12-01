import '../models/city.dart';
import '../models/user_profile.dart';
import 'api_client.dart';
import 'photo_picker.dart';

/// Vlastiti profil gosta (`/api/users/me`) i sifarnik gradova za njegovu izmjenu.
class ProfileService {
  ProfileService(this._api);

  /// Najvise sto API vraca u jednoj stranici; gradova je malo, pa staju u jednu.
  static const _lookupPageSize = 100;

  final ApiClient _api;

  Future<UserProfile> me() async => UserProfile.fromJson(await _api.get('/api/users/me') as JsonMap);

  Future<UserProfile> update({required String firstName, required String lastName, String? phone, int? cityId}) async =>
      UserProfile.fromJson(
        await _api.put(
              '/api/users/me',
              body: {'firstName': firstName, 'lastName': lastName, 'phone': phone, 'cityId': cityId},
            )
            as JsonMap,
      );

  Future<UserProfile> uploadImage(PickedPhoto photo) async => UserProfile.fromJson(
    await _api.uploadFile(
          '/api/users/me/image',
          field: 'file',
          bytes: photo.bytes,
          filename: photo.filename,
          contentType: photo.contentType,
        )
        as JsonMap,
  );

  Future<List<City>> cities() async =>
      (await _api.getPaged('/api/cities', City.fromJson, query: {'pageSize': _lookupPageSize})).items;
}
