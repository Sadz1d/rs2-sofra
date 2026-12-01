import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/order_detail.dart';
import '../models/order_status.dart';
import '../models/review.dart';
import '../services/order_service.dart';
import '../services/review_service.dart';

/// Jedna zavrsena (ili otkazana) narudzba s ocjenama koje je gost za nju vec dao - detalji narudzbe i ekran
/// ocjenjivanja dijele ovo stanje. Narudzba i recenzije se ucitavaju zajedno.
class OrderDetailProvider extends ChangeNotifier {
  OrderDetailProvider({required this.orderId, required this._orders, required this._reviews});

  final int orderId;
  final OrderService _orders;
  final ReviewService _reviews;
  bool _disposed = false;

  OrderDetail? order;
  List<Review> reviews = const [];
  bool loading = true;

  /// Greska prvog ucitavanja (nema sta da se prikaze). Greska osvjezavanja ne brise vec prikazanu narudzbu.
  String? error;

  /// Jela iz narudzbe koja je gost vec ocijenio.
  Set<int> get reviewedItemIds => {for (final review in reviews) ?review.menuItemId};

  Review? reviewFor(int menuItemId) => reviews.where((r) => r.menuItemId == menuItemId).firstOrNull;

  /// Jela iz narudzbe koja se mogu (jos) ocijeniti - svako jelo se broji jednom, bez obzira na kolicinu.
  int get unratedCount {
    final current = order;
    if (current == null || current.status != OrderStatus.completed) return 0;
    final ids = {for (final line in current.items) line.menuItemId};
    return ids.difference(reviewedItemIds).length;
  }

  /// Zasto se narudzba ne moze ocijeniti, ili null ako moze.
  String? get reviewBlocker {
    final current = order;
    if (current == null) return null;
    if (current.status != OrderStatus.completed) return 'Ocjenjivanje je moguće samo za završene narudžbe.';
    if (unratedCount == 0) return 'Sva jela iz ove narudžbe su već ocijenjena.';
    return null;
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final results = await Future.wait<Object>([_orders.byId(orderId), _reviews.forOrder(orderId)]);
      order = results[0] as OrderDetail;
      reviews = results[1] as List<Review>;
      error = null;
    } on ApiException catch (e) {
      if (order == null) error = e.message;
    }
    loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
