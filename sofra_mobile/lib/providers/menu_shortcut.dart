import 'package:flutter/foundation.dart';

import '../models/menu_filter.dart';

/// Precica s pocetnog ekrana na tab "Meni": pretraga ili kategorija koju meni treba odmah primijeniti. Glavni ekran
/// sluša promjene i prebacuje tab, a meni preuzima filter jednom ([takePending]).
class MenuShortcut extends ChangeNotifier {
  MenuFilter? _pending;

  void open({String search = '', int? categoryId}) {
    _pending = MenuFilter(search: search.trim(), categoryId: categoryId);
    notifyListeners();
  }

  MenuFilter? takePending() {
    final filter = _pending;
    _pending = null;
    return filter;
  }
}
