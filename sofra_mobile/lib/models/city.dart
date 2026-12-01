/// Grad iz sifarnika (`CityResponse`); drzava se prikazuje uz naziv da se razlikuju istoimeni gradovi.
class City {
  const City({required this.id, required this.name, required this.countryName});

  final int id;
  final String name;
  final String countryName;

  factory City.fromJson(Map<String, dynamic> json) =>
      City(id: json['id'] as int, name: json['name'] as String, countryName: json['countryName'] as String);
}
