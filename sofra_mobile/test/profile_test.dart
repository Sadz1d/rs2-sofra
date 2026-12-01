import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:http_parser/http_parser.dart';
import 'package:provider/provider.dart';
import 'package:sofra_mobile/models/user_profile.dart';
import 'package:sofra_mobile/providers/auth_provider.dart';
import 'package:sofra_mobile/providers/profile_provider.dart';
import 'package:sofra_mobile/screens/profile/edit_profile_screen.dart';
import 'package:sofra_mobile/screens/profile/profile_screen.dart';
import 'package:sofra_mobile/services/api_client.dart';
import 'package:sofra_mobile/services/auth_service.dart';
import 'package:sofra_mobile/services/photo_picker.dart';
import 'package:sofra_mobile/services/profile_service.dart';
import 'package:sofra_mobile/services/token_store.dart';
import 'package:sofra_mobile/theme/app_theme.dart';

import 'support/fake_signalr.dart';
import 'support/fakes.dart';
import 'support/menu_fixtures.dart';

class _FakePicker implements PhotoPicker {
  PickedPhoto? next;
  int calls = 0;

  @override
  Future<PickedPhoto?> pickFromGallery() async {
    calls++;
    return next;
  }
}

Map<String, dynamic> userJson({
  String firstName = 'Amina',
  String lastName = 'Hodžić',
  String? phone = '+387 61 123 456',
  int? cityId = 2,
  String? cityName = 'Mostar',
  String? imageUrl,
}) => {
  'id': 7,
  'username': 'mobile',
  'email': 'mobile@sofra.ba',
  'firstName': firstName,
  'lastName': lastName,
  'phone': phone,
  'cityId': cityId,
  'cityName': cityName,
  'imageUrl': imageUrl,
  'isActive': true,
  'roles': ['Gost'],
  'position': null,
};

Map<String, dynamic> cityJson(int id, String name) => {'id': id, 'name': name, 'countryId': 1, 'countryName': 'Bosna i Hercegovina'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late TokenStore tokens;
  late _FakePicker picker;

  ApiClient api() => ApiClient(
    tokenStore: tokens,
    client: MockClient((request) async {
      requests.add(request);
      final handler = routes['${request.method} ${request.url.path}'];
      return handler != null ? handler(request) : jsonResponse({'message': 'Nepoznata ruta.'}, 404);
    }),
  );

  AuthProvider auth(ApiClient client) =>
      AuthProvider(authService: AuthService(apiClient: client, tokenStore: tokens), tokenStore: tokens, signalRService: FakeSignalRService());

  setUp(() {
    requests = [];
    tokens = newTokenStore();
    picker = _FakePicker();
    routes = {
      'GET /api/users/me': (_) => jsonResponse(userJson()),
      'GET /api/cities': (_) => jsonResponse(pagedJson([cityJson(1, 'Sarajevo'), cityJson(2, 'Mostar')])),
    };
  });

  PickedPhoto photo() => PickedPhoto(
    bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]),
    filename: 'slika.jpg',
    contentType: MediaType('image', 'jpeg'),
  );

  group('ProfileService i provider', () {
    test('slika se otprema kao multipart u polju file, a profil i sesija dobijaju novi URL slike', () async {
      routes['POST /api/users/me/image'] = (_) => jsonResponse(userJson(imageUrl: '/images/uploads/users/abc.jpg'));
      final client = api();
      final authProvider = auth(client);
      await tokens.save(
        accessToken: 'a',
        refreshToken: 'r',
        accessTokenExpiresAtUtc: DateTime.now().toUtc().add(const Duration(minutes: 10)),
        user: testUser(),
      );
      final provider = ProfileProvider(service: ProfileService(client), picker: picker, auth: authProvider);
      picker.next = photo();

      final error = await provider.changePhoto();

      expect(error, isNull);
      final upload = requests.singleWhere((r) => r.url.path == '/api/users/me/image');
      expect(upload.headers['content-type'], startsWith('multipart/form-data'));
      expect(upload.headers['Authorization'], 'Bearer a');
      final body = latin1.decode(upload.bodyBytes);
      expect(body, contains('name="file"'));
      expect(body, contains('filename="slika.jpg"'));
      expect(body, contains('image/jpeg'));
      expect(provider.profile!.imageUrl, '/images/uploads/users/abc.jpg');
      expect(authProvider.currentUser!.imageUrl, '/images/uploads/users/abc.jpg');
      expect(provider.uploadingPhoto, isFalse);
    });

    test('odustajanje od izbora ne salje nista, a odbijena slika vraca poruku servera', () async {
      final provider = ProfileProvider(service: ProfileService(api()), picker: picker, auth: auth(api()));

      expect(await provider.changePhoto(), isNull);
      expect(requests, isEmpty);

      routes['POST /api/users/me/image'] = (_) => jsonResponse({'message': 'Slika može imati najviše 5 MB.'}, 400);
      picker.next = photo();
      expect(await provider.changePhoto(), 'Slika može imati najviše 5 MB.');
      expect(provider.uploadingPhoto, isFalse);
    });

    test('izmjena profila salje samo polja forme, a prazan telefon kao null', () async {
      routes['PUT /api/users/me'] = (_) => jsonResponse(userJson(phone: null, cityId: null, cityName: null));

      final updated = await ProfileService(api()).update(firstName: 'Amina', lastName: 'Hodžić', phone: null, cityId: null);

      expect(jsonDecode(requests.single.body), {'firstName': 'Amina', 'lastName': 'Hodžić', 'phone': null, 'cityId': null});
      expect(updated.phone, isNull);
      expect(updated.toCurrentUser().roles, ['Gost']);
    });

    test('inicijali profila bez slike', () {
      expect(UserProfile.fromJson(userJson()).initials, 'AH');
    });
  });

  group('ekrani', () {
    Future<void> open(WidgetTester tester, Widget screen, {Object? popResult}) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = api();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ProfileService>.value(value: ProfileService(client)),
            Provider<PhotoPicker>.value(value: picker),
            ChangeNotifierProvider<AuthProvider>.value(value: auth(client)),
          ],
          child: MaterialApp(theme: AppTheme.light, home: screen),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('profil prikazuje podatke gosta, grad i dugme za izmjenu slike', (tester) async {
      await open(tester, const ProfileScreen());

      expect(find.text('Amina Hodžić'), findsOneWidget);
      expect(find.text('mobile@sofra.ba'), findsOneWidget);
      expect(find.text('+387 61 123 456'), findsOneWidget);
      expect(find.text('Mostar'), findsOneWidget);
      expect(find.text('Omiljena jela'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
    });

    testWidgets('profil: greska prvog ucitavanja ima ponovni pokusaj', (tester) async {
      routes['GET /api/users/me'] = (_) => jsonResponse({'message': 'Server nije dostupan.'}, 500);

      await open(tester, const ProfileScreen());

      expect(find.text('Server nije dostupan.'), findsOneWidget);
      expect(find.text('Pokušaj ponovo'), findsOneWidget);
    });

    testWidgets('izmjena: forma je popunjena, grad je dropdown iz baze, a validacija je ispod polja bez zahtjeva', (tester) async {
      await open(tester, EditProfileScreen(profile: UserProfile.fromJson(userJson())));

      expect(find.widgetWithText(TextFormField, 'Amina'), findsOneWidget);
      expect(find.text('Mostar (Bosna i Hercegovina)'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Amina'), '');
      await tester.enterText(find.widgetWithText(TextFormField, '+387 61 123 456'), '12');
      await tester.tap(find.text('Sačuvaj promjene'));
      await tester.pumpAndSettle();

      expect(find.text('Ime je obavezno.'), findsOneWidget);
      expect(find.text('Broj telefona nije u ispravnom formatu.'), findsOneWidget);
      expect(requests.where((r) => r.method == 'PUT'), isEmpty);
    });

    testWidgets('izmjena: greska servera za polje stoji ispod polja', (tester) async {
      routes['PUT /api/users/me'] = (_) => jsonResponse({
        'message': 'Provjerite unesene podatke.',
        'errors': {
          'Phone': ['Broj telefona nije u ispravnom formatu.'],
        },
      }, 422);
      await open(tester, EditProfileScreen(profile: UserProfile.fromJson(userJson())));

      await tester.tap(find.text('Sačuvaj promjene'));
      await tester.pumpAndSettle();

      expect(find.text('Broj telefona nije u ispravnom formatu.'), findsOneWidget);
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('izmjena: uspjesno cuvanje salje podatke i vraca azuriran profil', (tester) async {
      routes['PUT /api/users/me'] = (_) => jsonResponse(userJson(firstName: 'Amna'));
      UserProfile? result;
      final client = api();
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [Provider<ProfileService>.value(value: ProfileService(client))],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await Navigator.of(context).push<UserProfile>(
                  MaterialPageRoute(builder: (_) => EditProfileScreen(profile: UserProfile.fromJson(userJson()))),
                ),
                child: const Text('otvori'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('otvori'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Amina'), 'Amna');
      await tester.tap(find.text('Sačuvaj promjene'));
      await tester.pumpAndSettle();

      final put = requests.singleWhere((r) => r.method == 'PUT');
      expect(jsonDecode(put.body), containsPair('firstName', 'Amna'));
      expect(jsonDecode(put.body), containsPair('cityId', 2));
      expect(result!.firstName, 'Amna');
      expect(find.byType(EditProfileScreen), findsNothing);
    });
  });
}
