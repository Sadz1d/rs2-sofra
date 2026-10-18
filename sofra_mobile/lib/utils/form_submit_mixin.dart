import 'package:flutter/material.dart';

import '../models/api_exception.dart';

/// Zajednicko slanje forme: provjeri validaciju, pokazi stanje "salje se", a gresku servera rasporedi - po poljima
/// ispod kontrola ([errorsFor]), a ostale u [formError] (prikazuje se unutar forme). Svaki ekran s formom koristi ovo
/// umjesto vlastitog try/catch-a.
mixin FormSubmitMixin<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool submitting = false;
  Map<String, List<String>>? _serverErrors;
  String? formError;

  List<String>? errorsFor(String field) {
    final errors = _serverErrors;
    if (errors == null) return null;
    final wanted = field.toLowerCase();
    for (final entry in errors.entries) {
      if (entry.key.toLowerCase() == wanted) return entry.value;
    }
    return null;
  }

  /// [messageField]: polje kojem pripada greska servera bez polja (npr. nevazeci kod za reset: "Kod je nevazeci").
  /// Vraca true samo ako je validacija prosla i [action] uspjela. Greska sa servera nije izuzetak za pozivaoca -
  /// ovdje se pretvara u stanje forme, a pozivalac samo dobije false.
  Future<bool> submitForm(Future<void> Function() action, {String? messageField}) async {
    if (!formKey.currentState!.validate()) return false;
    setState(() {
      submitting = true;
      _serverErrors = null;
      formError = null;
    });

    try {
      await action();
      return true;
    } on ApiException catch (e) {
      final belongsToField = messageField != null && e.fieldErrors == null && !e.isNetworkError;
      if (mounted) {
        setState(() {
          _serverErrors = belongsToField
              ? {
                  messageField: [e.message],
                }
              : e.fieldErrors;
          // Greska polja stoji ispod polja; bez polja ("Pogresno korisnicko ime ili lozinka.") ide u formu.
          formError = (e.fieldErrors == null && !belongsToField) ? e.message : null;
        });
      }
      return false;
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }
}
