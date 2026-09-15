/// Zajednicki id+name zapis za sifarnicke dropdowne (kategorija menija, alergen,
/// prehrambena oznaka, kategorija namirnice) - oblik im je identican.
class LookupOption {
  const LookupOption({required this.id, required this.name});

  final int id;
  final String name;

  factory LookupOption.fromJson(Map<String, dynamic> json) => LookupOption(
        id: json['id'] as int,
        name: json['name'] as String,
      );
}
