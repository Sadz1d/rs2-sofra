import 'current_user.dart';

/// Profil prijavljenog gosta (`UserResponse` sa `/api/users/me`). Korisnicko ime i e-mail se u aplikaciji samo
/// prikazuju - server ih ne dozvoljava mijenjati kroz vlastiti profil.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.cityId,
    required this.cityName,
    required this.imageUrl,
    required this.roles,
  });

  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String? phone;
  final int? cityId;
  final String? cityName;
  final String? imageUrl;
  final List<String> roles;

  /// Oblik koji drzi sesija (zaglavlje, avatar) - ovo se azurira nakon svake izmjene profila.
  CurrentUser toCurrentUser() => CurrentUser(
    id: id,
    username: username,
    email: email,
    firstName: firstName,
    lastName: lastName,
    phone: phone,
    imageUrl: imageUrl,
    roles: roles,
  );

  String get fullName => '$firstName $lastName';

  /// Inicijali za avatar kad slike nema ("AH" za Amina Hodzic).
  String get initials => '${_first(firstName)}${_first(lastName)}'.toUpperCase();

  static String _first(String value) => value.isEmpty ? '' : value.substring(0, 1);

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'] as int,
    username: json['username'] as String,
    email: json['email'] as String,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    phone: json['phone'] as String?,
    cityId: json['cityId'] as int?,
    cityName: json['cityName'] as String?,
    imageUrl: json['imageUrl'] as String?,
    roles: (json['roles'] as List<dynamic>).map((e) => e as String).toList(),
  );
}
