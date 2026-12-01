import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/paged_result.dart';

typedef PageFetcher<T> = Future<PagedResult<T>> Function(int page, int pageSize);

/// Stanje paginirane liste (prva stranica, dohvat sljedecih, osvjezavanje, greske). Ekran drzi filtere i cita ih
/// u [fetch]; kad se filter promijeni, poziva `refresh(clear: true)`. Odgovori zastarjelih zahtjeva se odbacuju,
/// pa brza promjena pretrage ne moze prikazati rezultate starog upita.
class PagedListController<T> extends ChangeNotifier {
  PagedListController({required this.fetch, this.pageSize = 20});

  final PageFetcher<T> fetch;
  final int pageSize;

  List<T> items = [];
  int totalCount = 0;

  /// Prva stranica se (ponovo) ucitava; dok traje i nema stavki, lista prikazuje indikator ucitavanja.
  bool loading = true;
  bool loadingMore = false;

  /// Greska prve stranice - puni ekran s ponovnim pokusajem kad nema stavki, inace traka iznad liste.
  String? error;

  /// Greska dohvata sljedece stranice - red s ponovnim pokusajem na dnu liste.
  String? loadMoreError;

  int _page = 0;
  int _requestId = 0;
  bool _disposed = false;

  bool get hasMore => _page > 0 && items.length < totalCount;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  /// Ucitava prvu stranicu ispocetka. Sa `clear: true` (promjena pretrage/filtera) stare stavke se odmah uklanjaju;
  /// inace (povuci za osvjezavanje) ostaju vidljive dok ne stigne novi odgovor.
  Future<void> refresh({bool clear = false}) async {
    final requestId = ++_requestId;
    if (clear) {
      items = [];
      totalCount = 0;
      _page = 0;
    }
    loading = true;
    loadingMore = false;
    error = null;
    loadMoreError = null;
    _notify();

    try {
      final result = await fetch(1, pageSize);
      if (requestId != _requestId) return;
      items = result.items;
      totalCount = result.totalCount;
      _page = 1;
    } on ApiException catch (e) {
      if (requestId != _requestId) return;
      error = e.message;
    }
    loading = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore) return;
    final requestId = _requestId;
    loadingMore = true;
    loadMoreError = null;
    _notify();

    try {
      final result = await fetch(_page + 1, pageSize);
      if (requestId != _requestId) return;
      items = [...items, ...result.items];
      totalCount = result.totalCount;
      _page++;
    } on ApiException catch (e) {
      if (requestId != _requestId) return;
      loadMoreError = e.message;
    }
    loadingMore = false;
    _notify();
  }

  /// Zamjenjuje stavke koje zadovoljavaju [test] (npr. oznacena kao procitana) bez ponovnog dohvata liste.
  void update(bool Function(T item) test, T Function(T item) transform) {
    items = [for (final item in items) test(item) ? transform(item) : item];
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
