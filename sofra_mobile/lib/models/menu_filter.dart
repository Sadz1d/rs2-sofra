/// Sortiranje menija; `sortBy`/`sortDesc` su vrijednosti koje `GET /api/menu-items` prepoznaje (name, price, rating, popularity).
enum MenuSort {
  nameAsc('Naziv (A–Z)', 'name', false),
  nameDesc('Naziv (Z–A)', 'name', true),
  priceAsc('Cijena: najniža', 'price', false),
  priceDesc('Cijena: najviša', 'price', true),
  popularityDesc('Popularnost', 'popularity', true),
  ratingDesc('Ocjena: najbolja', 'rating', true),
  ratingAsc('Ocjena: najslabija', 'rating', false);

  const MenuSort(this.label, this.sortBy, this.descending);

  final String label;
  final String sortBy;
  final bool descending;
}

/// Svi uslovi pregleda menija. Nepromjenjiv: ekran pri svakoj promjeni pravi novi filter i ponovo ucitava listu.
class MenuFilter {
  const MenuFilter({
    this.search = '',
    this.categoryId,
    this.onlyAvailable = false,
    this.minPrice,
    this.maxPrice,
    this.allergenId,
    this.dietaryTagId,
    this.sort = MenuSort.nameAsc,
  });

  final String search;
  final int? categoryId;
  final bool onlyAvailable;
  final double? minPrice;
  final double? maxPrice;

  /// Iskljucuje jela koja sadrze ovaj alergen ("bez glutena").
  final int? allergenId;
  final int? dietaryTagId;
  final MenuSort sort;

  /// Broj aktivnih naprednih filtera (oni iz dijaloga "Filteri"; pretraga, kategorija i sortiranje se ne racunaju).
  int get activeFilterCount =>
      (onlyAvailable ? 1 : 0) +
      (minPrice != null ? 1 : 0) +
      (maxPrice != null ? 1 : 0) +
      (allergenId != null ? 1 : 0) +
      (dietaryTagId != null ? 1 : 0);

  MenuFilter withSearch(String value) => _copy(search: value);

  MenuFilter withCategory(int? id) => _copy(categoryId: id, keepCategory: false);

  MenuFilter withSort(MenuSort value) => _copy(sort: value);

  /// Zamjenjuje sve napredne filtere odjednom (rezultat dijaloga "Filteri").
  MenuFilter withDetails({
    required bool onlyAvailable,
    double? minPrice,
    double? maxPrice,
    int? allergenId,
    int? dietaryTagId,
  }) => MenuFilter(
    search: search,
    categoryId: categoryId,
    onlyAvailable: onlyAvailable,
    minPrice: minPrice,
    maxPrice: maxPrice,
    allergenId: allergenId,
    dietaryTagId: dietaryTagId,
    sort: sort,
  );

  MenuFilter withoutAvailability() =>
      withDetails(onlyAvailable: false, minPrice: minPrice, maxPrice: maxPrice, allergenId: allergenId, dietaryTagId: dietaryTagId);

  MenuFilter withoutMinPrice() => withDetails(
    onlyAvailable: onlyAvailable,
    maxPrice: maxPrice,
    allergenId: allergenId,
    dietaryTagId: dietaryTagId,
  );

  MenuFilter withoutMaxPrice() => withDetails(
    onlyAvailable: onlyAvailable,
    minPrice: minPrice,
    allergenId: allergenId,
    dietaryTagId: dietaryTagId,
  );

  MenuFilter withoutAllergen() =>
      withDetails(onlyAvailable: onlyAvailable, minPrice: minPrice, maxPrice: maxPrice, dietaryTagId: dietaryTagId);

  MenuFilter withoutDietaryTag() =>
      withDetails(onlyAvailable: onlyAvailable, minPrice: minPrice, maxPrice: maxPrice, allergenId: allergenId);

  /// Parametri upita za `GET /api/menu-items` (stranicenje dodaje servis).
  Map<String, dynamic> toQuery() => {
    if (search.isNotEmpty) 'search': search,
    'categoryId': categoryId,
    if (onlyAvailable) 'isAvailable': true,
    'minPrice': minPrice,
    'maxPrice': maxPrice,
    'allergenId': allergenId,
    'dietaryTagId': dietaryTagId,
    'sortBy': sort.sortBy,
    'sortDesc': sort.descending,
  };

  MenuFilter _copy({String? search, int? categoryId, bool keepCategory = true, MenuSort? sort}) => MenuFilter(
    search: search ?? this.search,
    categoryId: keepCategory ? this.categoryId : categoryId,
    onlyAvailable: onlyAvailable,
    minPrice: minPrice,
    maxPrice: maxPrice,
    allergenId: allergenId,
    dietaryTagId: dietaryTagId,
    sort: sort ?? this.sort,
  );
}
