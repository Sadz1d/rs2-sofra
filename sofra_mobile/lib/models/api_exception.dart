/// Standardizovana greska iz API-ja - poruka za korisnika i, ako je validacijska (422),
/// greske po poljima da ih forme mogu prikazati ispod odgovarajuce kontrole.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.fieldErrors});

  final String message;

  /// Null kad zahtjev nije ni stigao do servera (nema mreze, istekao rok).
  final int? statusCode;

  /// Kljucevi su nazivi polja onako kako ih server vraca (PascalCase, npr. "NewPassword").
  final Map<String, List<String>>? fieldErrors;

  bool get isNetworkError => statusCode == null;

  /// Greske za polje bez obzira na velika/mala slova ("email" i "Email" su isto polje).
  List<String>? errorsFor(String field) {
    final errors = fieldErrors;
    if (errors == null) return null;
    final wanted = field.toLowerCase();
    for (final entry in errors.entries) {
      if (entry.key.toLowerCase() == wanted) return entry.value;
    }
    return null;
  }

  @override
  String toString() => message;
}
