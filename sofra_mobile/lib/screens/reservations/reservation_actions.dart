import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/reservation_status.dart';
import '../../services/reservation_service.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';

/// Tekst dugmeta za otkazivanje: potvrdjena rezervacija se "otkazuje", a zahtjev koji ceka odgovor se "povlaci".
String cancelLabel(Reservation reservation) =>
    reservation.status == ReservationStatus.pending ? 'Otkaži zahtjev' : 'Otkaži rezervaciju';

/// Otkazivanje rezervacije uz potvrdu (nepovratna akcija). Vraca azuriranu rezervaciju, ili null kad gost odustane ili
/// server odbije - razlog servera se tada prikazuje porukom.
Future<Reservation?> cancelReservation(BuildContext context, Reservation reservation) async {
  final service = context.read<ReservationService>();
  final confirmed = await showConfirmDialog(
    context,
    title: '${cancelLabel(reservation)}?',
    message:
        'Rezervacija za ${formatDate(reservation.reservationAt)} u ${formatTime(reservation.reservationAt)} '
        'bit će otkazana.',
    confirmLabel: cancelLabel(reservation),
    cancelLabel: 'Ne otkazuj',
    danger: true,
  );
  if (!confirmed || !context.mounted) return null;

  try {
    final cancelled = await service.cancel(reservation.id);
    if (context.mounted) {
      showAppToast(
        context,
        'Rezervacija za ${formatShortDate(reservation.reservationAt)} u ${formatTime(reservation.reservationAt)} je otkazana.',
      );
    }
    return cancelled;
  } on ApiException catch (e) {
    if (context.mounted) showAppToast(context, e.message, isError: true);
    return null;
  }
}
