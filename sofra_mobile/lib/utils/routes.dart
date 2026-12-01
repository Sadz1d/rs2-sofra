import 'package:flutter/material.dart';

/// Imenovane rute aplikacije - jedino mjesto gdje se definisu nazivi, da se nigdje ne pisu kao string literali.
class AppRoutes {
  const AppRoutes._();

  /// Korijen: prema stanju prijave prikazuje splash, prijavu ili glavni ekran s donjom navigacijom.
  /// Opcioni argument je [MainTab] koji treba otvoriti.
  static const root = '/';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';

  /// Pregled menija i obavijesti bez prijave (neregistrovan gost).
  static const browse = '/browse';

  /// Argument: e-mail na koji je poslan kod ([String]).
  static const resetPassword = '/reset-password';
  static const changePassword = '/change-password';

  /// Izmjena podataka profila. Argument: trenutni profil ([UserProfile]); vraca azuriran [UserProfile] kad je sacuvano.
  static const editProfile = '/edit-profile';
  static const notifications = '/notifications';

  /// Argument: jelo koje se prikazuje ([MenuItem]).
  static const menuItem = '/menu-item';
  static const favorites = '/favorites';
  static const cart = '/cart';

  /// Odabir stola (QR skener ili rucni unos koda). Vraca odabrani [DiningTable] ili null ako gost odustane.
  static const selectTable = '/select-table';

  /// Argument: id vec kreirane narudzbe koju treba platiti ([int]); bez argumenta se narucuje i placa sadrzaj korpe.
  static const checkout = '/checkout';

  /// Lista obavijesti restorana.
  static const news = '/news';

  /// Argument: obavijest ([NewsItem]).
  static const newsDetail = '/news-detail';

  /// Argument: id narudzbe ([int]).
  static const orderTracking = '/order-tracking';

  /// Detalji zavrsene/otkazane narudzbe. Argument: id narudzbe ([int]).
  static const orderDetail = '/order-detail';

  /// Ocjenjivanje jela iz narudzbe. Argument: id narudzbe ([int]); vraca `true` kad je ocjena sacuvana.
  static const orderReview = '/order-review';

  /// PDF racun narudzbe. Argument: narudzba ([OrderDetail]).
  static const orderReceipt = '/order-receipt';

  /// Nova rezervacija; vraca `true` kad je zahtjev poslan.
  static const reservationNew = '/reservation-new';

  /// Detalji rezervacije. Argument: id rezervacije ([int]).
  static const reservationDetail = '/reservation-detail';
}

/// Tabovi donje navigacije, redoslijedom kako su prikazani.
enum MainTab {
  home('Početna', Icons.home_outlined, Icons.home),
  menu('Meni', Icons.restaurant_menu_outlined, Icons.restaurant_menu),
  reservations('Rezervacije', Icons.calendar_today_outlined, Icons.calendar_today),
  orders('Narudžbe', Icons.assignment_outlined, Icons.assignment),
  profile('Profil', Icons.person_outline, Icons.person);

  const MainTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
