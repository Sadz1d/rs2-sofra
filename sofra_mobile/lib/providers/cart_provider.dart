import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/cart_line.dart';
import '../models/dining_table.dart';
import '../models/menu_item.dart';
import '../models/order_quote.dart';
import '../models/order_detail.dart';
import '../models/order_request.dart';
import '../models/order_type.dart';
import '../services/cart_storage.dart';
import '../services/menu_service.dart';
import '../services/order_service.dart';

/// Sta nije u redu sa stavkom korpe nakon provjere naspram aktuelnog menija.
sealed class CartItemIssue {
  const CartItemIssue();

  /// Jelo se ne moze naruciti dok se ne ukloni iz korpe.
  bool get blocksCheckout => true;
}

/// Jelo je i dalje u meniju, ali ga restoran trenutno ne nudi.
class UnavailableIssue extends CartItemIssue {
  const UnavailableIssue();
}

/// Jelo vise ne postoji u meniju.
class RemovedIssue extends CartItemIssue {
  const RemovedIssue();
}

/// Cijena je promijenjena od trenutka dodavanja; stavka vec nosi novu cijenu, a gost mora vidjeti razliku.
class PriceChangedIssue extends CartItemIssue {
  const PriceChangedIssue({required this.from, required this.to});

  final double from;
  final double to;

  @override
  bool get blocksCheckout => false;
}

/// Ishod ponovnog narucivanja iz historije: koliko je stavki stiglo u korpu i koja jela nisu (vise) dostupna.
class ReorderResult {
  const ReorderResult({required this.added, required this.skipped});

  final int added;

  /// Nazivi jela koja su preskocena jer ih restoran trenutno ne nudi ili ih vise nema u meniju.
  final List<String> skipped;
}

/// Korpa gosta: stavke, tip narudzbe (za stolom / za ponijeti), sto, promo kod i napomena. Stanje se cuva lokalno i
/// preziviljava restart. Iznose nikad ne racuna klijent - uz svaku promjenu trazi se rekapitulacija od servera
/// (`/api/orders/quote`), a prikazuje se tacno ono sto vrati.
class CartProvider extends ChangeNotifier {
  CartProvider({required this._orders, required this._menu, required this._storage});

  static const maxQuantity = 99;
  static const maxItemNoteLength = 300;
  static const maxOrderNoteLength = 500;

  final OrderService _orders;
  final MenuService _menu;
  final CartStorage _storage;

  int? _userId;
  bool _disposed = false;

  /// Svaka nova provjera iznosa poništava prethodnu koja je jos u toku (vazi samo posljednji odgovor).
  int _quoteSequence = 0;

  List<CartLine> _lines = const [];
  OrderType _type = OrderType.dineIn;
  DiningTable? _table;
  String? _promoCode;
  String _note = '';

  Map<int, CartItemIssue> _issues = const {};
  OrderQuote? _quote;
  bool _quoting = false;
  String? _quoteError;
  String? _promoNotice;
  bool _checking = false;

  List<CartLine> get lines => _lines;
  OrderType get type => _type;
  DiningTable? get table => _table;

  /// Promo kod koji je server prihvatio (i koji se salje uz narudzbu).
  String? get promoCode => _promoCode;
  String get note => _note;
  Map<int, CartItemIssue> get issues => _issues;
  OrderQuote? get quote => _quote;
  bool get quoting => _quoting;

  /// Greska rekapitulacije koja nije vezana za promo kod (npr. nema veze sa serverom).
  String? get quoteError => _quoteError;

  /// Obavijest da je promo kod prestao vaziti nakon promjene korpe, s razlogom sa servera.
  String? get promoNotice => _promoNotice;

  /// Provjera stavki naspram aktuelnog menija je u toku.
  bool get checking => _checking;

  bool get isEmpty => _lines.isEmpty;

  /// Ukupan broj komada, za oznaku na ikoni korpe.
  int get itemCount => _lines.fold(0, (sum, line) => sum + line.quantity);

  bool get hasBlockingIssues => _issues.values.any((issue) => issue.blocksCheckout);

  /// Razlog zbog kojeg se ne moze nastaviti na placanje, ili null ako se moze. Prikazuje se uz onemoguceno dugme.
  String? get checkoutBlocker {
    if (_lines.isEmpty) return 'Korpa je prazna.';
    if (_checking) return 'Provjera jela u toku…';
    if (hasBlockingIssues) return 'Uklonite nedostupna jela iz korpe.';
    if (_type == OrderType.dineIn && _table == null) return 'Odaberite sto: skenirajte QR kod ili unesite kod stola.';
    if (_quoting || (_quote == null && _quoteError == null)) return 'Računanje iznosa u toku…';
    if (_quoteError != null || _quote == null) return 'Iznos se trenutno ne može izračunati.';
    return null;
  }

  /// Narudzba spremna za slanje, ili null dok korpa nije potpuna.
  OrderRequest? buildRequest() {
    if (_lines.isEmpty || checkoutBlocker != null) return null;
    return _request(_lines, promo: _promoCode);
  }

  OrderRequest _request(List<CartLine> lines, {String? promo}) => OrderRequest(
    // Cijene ne zavise od tipa narudzbe, a server za "za stolom" trazi sto - dok sto nije odabran, iznos se
    // ipak mora moci prikazati, pa se rekapitulacija tada trazi kao za ponijeti (narudzba se bez stola ne salje).
    type: _type == OrderType.dineIn && _table == null ? OrderType.takeaway : _type,
    tableCode: _type == OrderType.dineIn ? _table?.qrCode : null,
    promoCode: promo,
    note: _note.trim().isEmpty ? null : _note.trim(),
    items: [
      for (final line in lines) OrderRequestLine(menuItemId: line.menuItemId, quantity: line.quantity, note: line.note),
    ],
  );

  /// Pozvati pri prijavi (id gosta) i odjavi (null): ucitava korpu tog gosta, odnosno prazni memoriju. Sacuvana
  /// korpa ostaje na uredjaju i vraca se pri sljedecoj prijavi istog gosta.
  Future<void> bindUser(int? userId) async {
    if (userId == _userId) return;
    _userId = userId;
    _quoteSequence++;
    _issues = const {};
    _quote = null;
    _quoteError = null;
    _promoNotice = null;
    _quoting = false;
    if (userId == null) {
      _lines = const [];
      _type = OrderType.dineIn;
      _table = null;
      _promoCode = null;
      _note = '';
    } else {
      final snapshot = await _storage.load(userId);
      if (_userId != userId) return;
      _lines = snapshot.lines;
      _type = snapshot.type;
      _table = snapshot.table;
      _promoCode = snapshot.promoCode;
      _note = snapshot.note;
    }
    _notify();
  }

  Future<void> add(MenuItem item, {int quantity = 1, String? note}) async {
    if (!item.isAvailable) return;
    _merge(item, quantity, note);
    await _changed();
  }

  /// Puni korpu stavkama ranije narudzbe po AKTUELNIM podacima iz menija (cijena je danasnja, ne ona iz
  /// narudzbe). Jela koja vise nisu dostupna se preskacu i vracaju u [ReorderResult.skipped]. Greska mreze se
  /// propusta kao [ApiException] - tada u korpu nista ne ulazi.
  Future<ReorderResult> addFromOrder(List<OrderLine> orderLines) async {
    final ids = {for (final line in orderLines) line.menuItemId}.toList();
    final fetched = await Future.wait(ids.map(_fetchOrThrow));
    final menu = {for (var i = 0; i < ids.length; i++) ids[i]: fetched[i]};

    final skipped = <String>[];
    var added = 0;
    for (final line in orderLines) {
      final item = menu[line.menuItemId];
      if (item == null || !item.isAvailable) {
        if (!skipped.contains(line.name)) skipped.add(line.name);
        continue;
      }
      _merge(item, line.quantity, line.note);
      added++;
    }
    if (added > 0) await _changed();
    return ReorderResult(added: added, skipped: skipped);
  }

  /// Jelo iz menija ili null kad ga vise nema (404); ostale greske se propustaju.
  Future<MenuItem?> _fetchOrThrow(int id) async {
    try {
      return await _menu.item(id);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  void _merge(MenuItem item, int quantity, String? note) {
    final line = CartLine.forItem(item, quantity: quantity.clamp(1, maxQuantity), note: note);
    final index = _lines.indexWhere((existing) => existing.key == line.key);
    if (index < 0) {
      _lines = [..._lines, line];
    } else {
      final merged = _lines[index].copyWith(
        quantity: (_lines[index].quantity + line.quantity).clamp(1, maxQuantity),
        unitPrice: item.price,
      );
      _lines = [..._lines]..[index] = merged;
    }
  }

  Future<void> setQuantity(CartLine line, int quantity) async {
    if (quantity < 1) return remove(line);
    _lines = [
      for (final existing in _lines)
        existing.key == line.key ? existing.copyWith(quantity: quantity.clamp(1, maxQuantity)) : existing,
    ];
    await _changed();
  }

  Future<void> remove(CartLine line) async {
    _lines = [
      for (final existing in _lines)
        if (existing.key != line.key) existing,
    ];
    _dropIssuesWithoutLines();
    await _changed();
  }

  /// Uklanja stavke cija jela vise nije moguce naruciti.
  Future<void> removeUnavailable() async {
    _lines = [
      for (final line in _lines)
        if (!(_issues[line.menuItemId]?.blocksCheckout ?? false)) line,
    ];
    _dropIssuesWithoutLines();
    await _changed();
  }

  Future<void> clear() async {
    _lines = const [];
    _promoCode = null;
    _note = '';
    _issues = const {};
    _promoNotice = null;
    await _changed();
  }

  Future<void> setType(OrderType type) async {
    if (type == _type) return;
    _type = type;
    await _changed();
  }

  Future<void> setTable(DiningTable? table) async {
    _table = table;
    await _changed();
  }

  /// Napomena za kuhinju nema uticaja na iznos, pa se samo cuva.
  void setNote(String note) {
    _note = note;
    _persist();
  }

  /// Zaboravlja obavijest o promo kodu koji je prestao vaziti i upozorenje o promjeni cijene jela.
  void dismissNotices() {
    _promoNotice = null;
    _issues = {
      for (final entry in _issues.entries)
        if (entry.value.blocksCheckout) entry.key: entry.value,
    };
    _notify();
  }

  /// Provjerava promo kod kod servera. Vraca razlog odbijanja (za prikaz ispod polja) ili null ako je primijenjen.
  Future<String?> applyPromo(String code) async {
    final candidate = code.trim();
    if (candidate.isEmpty) return 'Unesite promo kod.';
    final lines = _orderableLines;
    if (lines.isEmpty) return 'Dodajte jela u korpu prije unosa promo koda.';

    try {
      final quote = await _orders.quote(_request(lines, promo: candidate));
      _quoteSequence++;
      _quote = quote;
      _quoteError = null;
      _promoNotice = null;
      _promoCode = quote.promotionCode ?? candidate;
      _notify();
      _persist();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<void> removePromo() async {
    _promoCode = null;
    _promoNotice = null;
    await _changed();
  }

  /// Poredi stavke sa aktuelnim menijem (nedostupno jelo, uklonjeno jelo, nova cijena) i osvjezava rekapitulaciju.
  /// Poziva se pri otvaranju korpe.
  Future<void> refresh() async {
    if (_lines.isEmpty) return;
    _checking = true;
    _notify();

    final ids = {for (final line in _lines) line.menuItemId}.toList();
    final fresh = await Future.wait(ids.map(_fetchItem));

    final issues = <int, CartItemIssue>{};
    var lines = _lines;
    for (var i = 0; i < ids.length; i++) {
      final id = ids[i];
      final result = fresh[i];
      if (result == null) continue;

      final item = result.item;
      if (item == null) {
        issues[id] = const RemovedIssue();
        continue;
      }

      final snapshotPrice = lines.firstWhere((line) => line.menuItemId == id).unitPrice;
      if (!item.isAvailable) {
        issues[id] = const UnavailableIssue();
      } else if (snapshotPrice != item.price) {
        issues[id] = PriceChangedIssue(from: snapshotPrice, to: item.price);
      }
      lines = [
        for (final line in lines)
          line.menuItemId == id ? line.copyWith(unitPrice: item.price, name: item.name, imageUrl: item.imageUrl) : line,
      ];
    }

    _lines = lines;
    _issues = issues;
    _checking = false;
    _persist();
    await _requestQuote();
  }

  Future<({MenuItem? item, bool removed})?> _fetchItem(int id) async {
    try {
      return (item: await _menu.item(id), removed: false);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return (item: null, removed: true);
      // Privremena greska mreze ne znaci da je jelo nestalo - stavka ostaje kakva jeste, a iznos provjerava server.
      return null;
    }
  }

  Future<void> retryQuote() => _requestQuote();

  List<CartLine> get _orderableLines => [
    for (final line in _lines)
      if (!(_issues[line.menuItemId]?.blocksCheckout ?? false)) line,
  ];

  void _dropIssuesWithoutLines() {
    final ids = {for (final line in _lines) line.menuItemId};
    _issues = {
      for (final entry in _issues.entries)
        if (ids.contains(entry.key)) entry.key: entry.value,
    };
  }

  Future<void> _changed() async {
    _notify();
    _persist();
    await _requestQuote();
  }

  Future<void> _requestQuote() async {
    final sequence = ++_quoteSequence;
    final lines = _orderableLines;
    if (lines.isEmpty) {
      _quote = null;
      _quoteError = null;
      _quoting = false;
      _notify();
      return;
    }

    _quoting = true;
    _quoteError = null;
    _notify();

    OrderQuote? quote;
    String? error;
    try {
      quote = await _orders.quote(_request(lines, promo: _promoCode));
    } on ApiException catch (e) {
      error = e.message;
      if (_promoCode != null && !e.isNetworkError) {
        // Kod koji je ranije vazio moze prestati vaziti (npr. iznos pao ispod minimuma) - iznos se tada racuna
        // bez koda, a gost dobije razlog sa servera.
        try {
          quote = await _orders.quote(_request(lines));
          _promoNotice = 'Promo kod ${_promoCode!} više ne važi: ${e.message}';
          _promoCode = null;
          error = null;
          _persist();
        } on ApiException catch (retry) {
          error = retry.message;
        }
      }
    }

    if (sequence != _quoteSequence) return;
    _quote = quote;
    _quoteError = error;
    _quoting = false;
    _notify();
  }

  void _persist() {
    final userId = _userId;
    if (userId == null) return;
    final snapshot = CartSnapshot(lines: _lines, type: _type, table: _table, promoCode: _promoCode, note: _note);
    _storage.save(userId, snapshot).catchError((Object error) {
      debugPrint('Korpa: cuvanje stanja nije uspjelo: $error');
    });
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
