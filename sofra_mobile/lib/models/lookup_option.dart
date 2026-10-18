/// Zajednicki id + naziv zapis sifarnika (alergen, prehrambena oznaka) - oblik im je identican.
class LookupOption {
  const LookupOption({required this.id, required this.name});

  final int id;
  final String name;

  factory LookupOption.fromJson(Map<String, dynamic> json) =>
      LookupOption(id: json['id'] as int, name: json['name'] as String);
}
