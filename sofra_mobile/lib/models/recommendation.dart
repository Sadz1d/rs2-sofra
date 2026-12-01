import 'menu_item.dart';

/// Preporuceno jelo sa kratkim objasnjenjem zasto se preporucuje (npr. "Popularno kod gostiju").
class Recommendation {
  const Recommendation({required this.item, required this.reason, required this.isColdStart});

  final MenuItem item;
  final String reason;

  /// Gost jos nema dovoljno historije, pa su preporuke popularna i dobro ocijenjena jela.
  final bool isColdStart;

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
    item: MenuItem.fromJson(json['item'] as Map<String, dynamic>),
    reason: json['reason'] as String,
    isColdStart: json['isColdStart'] as bool,
  );
}

/// Jelo koje se cesto naruci uz drugo jelo ("Cesto se naruci uz").
class PairedItem {
  const PairedItem({required this.item, required this.pairCount});

  final MenuItem item;

  /// U koliko narudzbi su ova dva jela bila zajedno.
  final int pairCount;

  factory PairedItem.fromJson(Map<String, dynamic> json) =>
      PairedItem(item: MenuItem.fromJson(json['item'] as Map<String, dynamic>), pairCount: json['pairCount'] as int);
}

/// Jelo na listi najnarucivanijih ove sedmice.
class PopularItem {
  const PopularItem({required this.item, required this.orders, required this.rank});

  final MenuItem item;
  final int orders;
  final int rank;

  factory PopularItem.fromJson(Map<String, dynamic> json) => PopularItem(
    item: MenuItem.fromJson(json['item'] as Map<String, dynamic>),
    orders: json['orders'] as int,
    rank: json['rank'] as int,
  );
}

/// Argumenti ekrana detalja kad se jelo otvara iz preporuka: uz jelo ide i razlog preporuke.
class RecommendedItemArgs {
  const RecommendedItemArgs({required this.item, required this.reason});

  final MenuItem item;
  final String reason;
}
