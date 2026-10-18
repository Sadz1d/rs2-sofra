import 'package:flutter/material.dart';

/// Mora se poklapati sa Sofra.API/Enums/NotificationType.cs. REST vraca vrijednost kao broj,
/// a SignalR push kao naziv enuma - zato postoje oba ulaza.
enum NotificationType {
  orderStatus(0, 'OrderStatus', Icons.receipt_long_outlined),
  payment(1, 'Payment', Icons.payments_outlined),
  reservation(2, 'Reservation', Icons.event_available_outlined),
  promotion(3, 'Promotion', Icons.local_offer_outlined),
  news(4, 'News', Icons.campaign_outlined),
  lowStock(5, 'LowStock', Icons.inventory_2_outlined),
  review(6, 'Review', Icons.star_outline),
  system(7, 'System', Icons.info_outline);

  const NotificationType(this.value, this.apiName, this.icon);

  final int value;
  final String apiName;
  final IconData icon;

  static NotificationType fromValue(int value) =>
      NotificationType.values.firstWhere((e) => e.value == value, orElse: () => NotificationType.system);

  static NotificationType fromName(String name) =>
      NotificationType.values.firstWhere((e) => e.apiName == name, orElse: () => NotificationType.system);
}
