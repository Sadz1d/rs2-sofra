import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/interaction_type.dart';
import 'api_client.dart';

/// Bilježi interakcije gosta sa menijem (otvoren detalj jela, pretraga, dodavanje u omiljena) kao signal za sistem
/// preporuke. Namjerno "baci i zaboravi": ekran nikad ne čeka odgovor, a greška (nema mreže, server pao) se samo
/// zapiše u debug log - interakcija je signal, ne podatak zbog kojeg smije stradati korisnikov tok.
/// Šalje se samo tip i jelo ili tekst pretrage; korisnika server uzima iz tokena.
class InteractionService {
  InteractionService(this._api);

  final ApiClient _api;

  void record(InteractionType type, {int? menuItemId, String? searchTerm}) {
    unawaited(_send(type, menuItemId, searchTerm));
  }

  Future<void> _send(InteractionType type, int? menuItemId, String? searchTerm) async {
    try {
      await _api.post(
        '/api/interactions',
        body: {'type': type.value, 'menuItemId': ?menuItemId, 'searchTerm': ?searchTerm},
      );
    } on ApiException catch (e) {
      debugPrint('Interakcija ${type.name} nije zabilježena: ${e.message}');
    }
  }
}
