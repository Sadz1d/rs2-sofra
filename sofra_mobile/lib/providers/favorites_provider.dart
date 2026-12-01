import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/menu_item.dart';
import '../models/interaction_type.dart';
import '../services/favorite_service.dart';
import '../services/interaction_service.dart';

/// Zajednicko stanje srca: isto jelo prikazano na meniju, detaljima i u omiljenim uvijek ima isto srce.
/// Promjena je optimisticna - srce se mijenja odmah, a ako server odbije, vraca se na staro.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider(this._service, this._interactions);

  final FavoriteService _service;
  final InteractionService _interactions;

  /// Stanja koja je gost promijenio u ovoj sesiji; imaju prednost nad onim sto je stiglo uz jelo s liste.
  final Map<int, bool> _overrides = {};
  final Set<int> _pending = {};

  bool isFavorite(MenuItem item) => _overrides[item.id] ?? item.isFavorite;

  /// Mijenja stanje srca. Vraca poruku greske ako server nije prihvatio promjenu (srce je tada vraceno), inace
  /// null. Dok je zahtjev za isto jelo u toku, novi dodir se ignorise da zahtjevi ne bi stigli obrnutim redom.
  Future<String?> toggle(MenuItem item) async {
    if (_pending.contains(item.id)) return null;

    final previous = isFavorite(item);
    final wanted = !previous;
    _pending.add(item.id);
    _overrides[item.id] = wanted;
    notifyListeners();

    try {
      await (wanted ? _service.add(item.id) : _service.remove(item.id));
      // Dodavanje u omiljena je signal za preporuke (uklanjanje se ne belezi).
      if (wanted) _interactions.record(InteractionType.favorite, menuItemId: item.id);
      return null;
    } on ApiException catch (e) {
      _overrides[item.id] = previous;
      final outcome = wanted ? 'nije dodano u omiljena' : 'nije uklonjeno iz omiljenih';
      return 'Jelo „${item.name}“ $outcome. ${e.message}';
    } finally {
      _pending.remove(item.id);
      notifyListeners();
    }
  }

  /// Poziva se pri odjavi - sljedeci gost ne smije naslijediti tudja stanja.
  void reset() {
    _overrides.clear();
    _pending.clear();
    notifyListeners();
  }
}
