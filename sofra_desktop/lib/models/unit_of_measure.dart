class UnitOfMeasure {
  const UnitOfMeasure({required this.id, required this.name, required this.abbreviation});

  final int id;
  final String name;
  final String abbreviation;

  factory UnitOfMeasure.fromJson(Map<String, dynamic> json) => UnitOfMeasure(
        id: json['id'] as int,
        name: json['name'] as String,
        abbreviation: json['abbreviation'] as String,
      );
}
