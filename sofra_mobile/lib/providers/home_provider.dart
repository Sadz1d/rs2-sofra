import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/interaction_type.dart';
import '../models/menu_category.dart';
import '../models/news_item.dart';
import '../models/order_summary.dart';
import '../models/promotion.dart';
import '../models/recommendation.dart';
import '../models/signalr_event.dart';
import '../services/interaction_service.dart';
import '../services/menu_service.dart';
import '../services/news_service.dart';
import '../services/order_service.dart';
import '../services/promotion_service.dart';
import '../services/recommendation_service.dart';
import '../services/signalr_service.dart';

/// Stanje jedne sekcije pocetnog ekrana. Svaka sekcija se ucitava i pada nezavisno - ako promocije ne stignu,
/// preporuke i obavijesti se ipak prikazuju. Greska pri osvjezavanju ne brise vec prikazane podatke.
class SectionState<T> {
  const SectionState({this.items, this.loading = false, this.error});

  final List<T>? items;
  final bool loading;
  final String? error;

  bool get hasData => items != null;
}

/// Podaci pocetnog ekrana: narudzbe u toku, promocije koje trenutno vaze, personalizovane preporuke, jela koja su
/// ove sedmice najnarucivanija i obavijesti restorana. Prikaz i klik na preporuku se belezi kao signal za recommender.
class HomeProvider extends ChangeNotifier {
  HomeProvider({
    required this._menu,
    required this._recommendations,
    required this._interactions,
    required this._promotions,
    required this._news,
    required this._orders,
    required SignalRService signalR,
  }) {
    // Kartica narudzbe prati status uzivo: svaka promjena statusa ponovo ucitava narudzbe u toku.
    _orderEvents = signalR.rawEvents.where((event) => event.method == 'orderStatusChanged').listen((_) => loadOrders());
  }

  final MenuService _menu;
  final RecommendationService _recommendations;
  final InteractionService _interactions;
  final PromotionService _promotions;
  final NewsService _news;
  final OrderService _orders;
  late final StreamSubscription<SignalREvent> _orderEvents;
  bool _disposed = false;

  /// Jela cije je prikazivanje u ovom ucitavanju vec zabiljezeno (kartica se pri skrolanju moze vise puta izgraditi).
  final Set<int> _shownRecommendations = {};

  SectionState<OrderSummary> activeOrders = const SectionState();
  SectionState<Promotion> promotions = const SectionState();
  SectionState<MenuCategory> categories = const SectionState();
  SectionState<Recommendation> recommended = const SectionState();
  SectionState<PopularItem> popular = const SectionState();
  SectionState<NewsItem> news = const SectionState();

  /// Ucitava sve sekcije istovremeno.
  Future<void> loadAll() => Future.wait([loadOrders(), loadPromotions(), loadCategories(), loadRecommended(), loadPopular(), loadNews()]);

  Future<void> loadOrders() => _load(_orders.inProgress, () => activeOrders, (s) => activeOrders = s);

  Future<void> loadPromotions() => _load(_promotions.currentlyValid, () => promotions, (s) => promotions = s);

  Future<void> loadCategories() => _load(_menu.categories, () => categories, (s) => categories = s);

  Future<void> loadRecommended() async {
    _shownRecommendations.clear();
    await _load(_recommendations.forYou, () => recommended, (s) => recommended = s);
  }

  Future<void> loadPopular() => _load(_recommendations.popularThisWeek, () => popular, (s) => popular = s);

  Future<void> loadNews() => _load(_news.latest, () => news, (s) => news = s);

  Future<void> _load<T>(
    Future<List<T>> Function() fetch,
    SectionState<T> Function() read,
    void Function(SectionState<T>) write,
  ) async {
    write(SectionState(items: read().items, loading: true));
    _notify();
    try {
      write(SectionState(items: await fetch()));
    } on ApiException catch (e) {
      write(SectionState(items: read().items, error: e.message));
    }
    _notify();
  }

  /// Kartica preporuke je prikazana gostu; belezi se jednom po jelu za svako ucitavanje liste.
  void recommendationShown(int menuItemId) {
    if (_shownRecommendations.add(menuItemId)) {
      _interactions.record(InteractionType.recommendationShown, menuItemId: menuItemId);
    }
  }

  void recommendationClicked(int menuItemId) =>
      _interactions.record(InteractionType.recommendationClicked, menuItemId: menuItemId);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _orderEvents.cancel();
    super.dispose();
  }
}
