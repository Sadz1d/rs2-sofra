/// Klijentske provjere polja forme. Poruke i pravila odgovaraju FluentValidation validatorima na serveru
/// (RegisterRequestValidator, MeetsPasswordPolicy) - server ostaje mjerodavan, ovo samo ranije javlja gresku.
class Validators {
  const Validators._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _username = RegExp(r'^[a-zA-Z0-9._-]+$');
  static final _phone = RegExp(r'^\+?[0-9\s\-]{6,30}$');

  static String? required(String? value, String message) => (value == null || value.trim().isEmpty) ? message : null;

  static String? username(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Korisničko ime je obavezno.';
    if (text.length < 3 || text.length > 50) return 'Korisničko ime mora imati između 3 i 50 znakova.';
    if (!_username.hasMatch(text)) {
      return 'Korisničko ime smije sadržavati samo slova, brojeve, tačku, crticu i donju crtu.';
    }
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'E-mail je obavezan.';
    if (!_email.hasMatch(text)) return 'E-mail mora biti u ispravnom formatu (npr. ime@domena.com).';
    if (text.length > 256) return 'E-mail može imati najviše 256 znakova.';
    return null;
  }

  static String? name(String? value, String label) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label je obavezno.';
    if (text.length > 100) return '$label može imati najviše 100 znakova.';
    return null;
  }

  /// Telefon je opcionalan, ali ako je unesen mora biti u ispravnom formatu.
  static String? optionalPhone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return _phone.hasMatch(text) ? null : 'Broj telefona nije u ispravnom formatu.';
  }

  /// Ista politika kao registracija i promjena lozinke na serveru: najmanje 8 znakova, veliko i malo slovo, cifra.
  /// Iznos u KM s tackom ili zarezom kao decimalnim separatorom; prazno polje daje null (nije uneseno).
  static double? parseAmount(String? value) => double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  /// Opcioni iznos: prazno je u redu, ali uneseno mora biti nenegativan broj.
  static String? optionalAmount(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    final amount = parseAmount(value);
    if (amount == null || amount < 0) return 'Unesite iznos u KM, npr. 12,50.';
    return null;
  }

  static String? newPassword(String? value, {String requiredMessage = 'Lozinka je obavezna.'}) {
    final text = value ?? '';
    if (text.isEmpty) return requiredMessage;
    if (text.length < 8) return 'Lozinka mora imati najmanje 8 znakova.';
    if (!text.contains(RegExp('[A-Z]'))) return 'Lozinka mora sadržavati najmanje jedno veliko slovo.';
    if (!text.contains(RegExp('[a-z]'))) return 'Lozinka mora sadržavati najmanje jedno malo slovo.';
    if (!text.contains(RegExp('[0-9]'))) return 'Lozinka mora sadržavati najmanje jednu cifru.';
    return null;
  }

  static String? passwordConfirmation(String? value, String original) =>
      value == original ? null : 'Lozinke se ne poklapaju.';

  /// Kod za reset lozinke je sestocifren (vidi AuthService.ForgotPasswordAsync).
  static String? resetCode(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Kod je obavezan.';
    if (!RegExp(r'^\d{6}$').hasMatch(text)) return 'Kod se sastoji od 6 cifara.';
    return null;
  }

  static const passwordHint = 'Najmanje 8 znakova, veliko i malo slovo i cifra.';
}
