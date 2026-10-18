import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_line.dart';
import '../models/dining_table.dart';
import '../models/order_type.dart';

/// Sve sto korpa pamti izmedju pokretanja aplikacije.
class CartSnapshot {
  const CartSnapshot({this.lines = const [], this.type = OrderType.dineIn, this.table, this.promoCode, this.note = ''});

  final List<CartLine> lines;
  final OrderType type;
  final DiningTable? table;
  final String? promoCode;
  final String note;

  factory CartSnapshot.fromJson(Map<String, dynamic> json) => CartSnapshot(
    lines: (json['lines'] as List<dynamic>).map((e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
    type: OrderType.values[json['type'] as int],
    table: json['table'] == null ? null : DiningTable.fromJson(json['table'] as Map<String, dynamic>),
    promoCode: json['promoCode'] as String?,
    note: json['note'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'lines': lines.map((line) => line.toJson()).toList(),
    'type': type.value,
    'table': table?.toJson(),
    'promoCode': promoCode,
    'note': note,
  };
}

/// Lokalno cuvanje korpe (ne na serveru), zasebno za svakog gosta - korpa jednog gosta se ne pojavljuje drugom
/// na istom uredjaju.
class CartStorage {
  static String _key(int userId) => 'cart.v1.$userId';

  Future<CartSnapshot> load(int userId) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key(userId));
      if (raw == null) return const CartSnapshot();
      return CartSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object catch (error) {
      // Ostecen ili stariji zapis ne smije blokirati narucivanje - korpa tada krece prazna.
      debugPrint('Korpa: citanje sacuvanog stanja nije uspjelo: $error');
      return const CartSnapshot();
    }
  }

  Future<void> save(int userId, CartSnapshot snapshot) async {
    final preferences = await SharedPreferences.getInstance();
    if (snapshot.lines.isEmpty && snapshot.promoCode == null && snapshot.table == null && snapshot.note.isEmpty) {
      await preferences.remove(_key(userId));
    } else {
      await preferences.setString(_key(userId), jsonEncode(snapshot.toJson()));
    }
  }
}
