class StaffMember {
  const StaffMember({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.cityId,
    required this.cityName,
    required this.imageUrl,
    required this.isActive,
    required this.roles,
    required this.position,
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
  final bool isActive;
  final List<String> roles;
  final String? position;

  String get fullName => '$firstName $lastName';

  /// Prva uloga - Admin nikad nema vise od jedne (ekran Osoblje).
  String get role => roles.isEmpty ? '' : roles.first;

  factory StaffMember.fromJson(Map<String, dynamic> json) => StaffMember(
        id: json['id'] as int,
        username: json['username'] as String,
        email: json['email'] as String,
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        phone: json['phone'] as String?,
        cityId: json['cityId'] as int?,
        cityName: json['cityName'] as String?,
        imageUrl: json['imageUrl'] as String?,
        isActive: json['isActive'] as bool,
        roles: (json['roles'] as List<dynamic>).map((e) => e as String).toList(),
        position: json['position'] as String?,
      );
}
