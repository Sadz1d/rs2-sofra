class MenuCategory {
  const MenuCategory({required this.id, required this.name, required this.sortOrder});

  final int id;
  final String name;
  final int sortOrder;

  factory MenuCategory.fromJson(Map<String, dynamic> json) =>
      MenuCategory(id: json['id'] as int, name: json['name'] as String, sortOrder: json['sortOrder'] as int);
}
