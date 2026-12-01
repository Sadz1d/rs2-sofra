import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sofra_mobile/models/current_user.dart';
import 'package:sofra_mobile/models/interaction_type.dart';
import 'package:sofra_mobile/services/interaction_service.dart';
import 'package:sofra_mobile/services/token_store.dart';

/// Odgovor sa JSON tijelom u UTF-8 (kao pravi API).
http.Response jsonResponse(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> authBody({
  String access = 'access-1',
  String refresh = 'refresh-1',
  List<String> roles = const ['Gost'],
  DateTime? expiresAt,
}) => {
  'accessToken': access,
  'refreshToken': refresh,
  'accessTokenExpiresAtUtc': (expiresAt ?? DateTime.now().toUtc().add(const Duration(minutes: 15))).toIso8601String(),
  'user': {
    'id': 7,
    'username': 'mobile',
    'email': 'mobile@sofra.ba',
    'firstName': 'Amina',
    'lastName': 'Hodžić',
    'phone': null,
    'imageUrl': null,
    'roles': roles,
  },
};

TokenStore newTokenStore([Map<String, String> initial = const {}]) {
  FlutterSecureStorage.setMockInitialValues(Map.of(initial));
  return TokenStore();
}

CurrentUser testUser() => CurrentUser.fromJson((authBody()['user'] as Map).cast<String, dynamic>());

/// Bilježi interakcije u memoriju umjesto da ih šalje serveru.
class RecordingInteractions implements InteractionService {
  final List<(InteractionType, int?, String?)> calls = [];

  @override
  void record(InteractionType type, {int? menuItemId, String? searchTerm}) => calls.add((type, menuItemId, searchTerm));
}
