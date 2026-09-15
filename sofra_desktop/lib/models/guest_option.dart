class GuestOption {
  const GuestOption({required this.id, required this.fullName, this.phone});

  final int id;
  final String fullName;
  final String? phone;

  factory GuestOption.fromJson(Map<String, dynamic> json) => GuestOption(
        id: json['id'] as int,
        fullName: json['fullName'] as String,
        phone: json['phone'] as String?,
      );
}
