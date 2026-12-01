import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/reservation.dart';
import '../../models/reservation_status.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_pill.dart';
import 'reservation_actions.dart';
import 'widgets/reservation_card.dart';

/// Detalji jedne rezervacije: termin, broj osoba, zona i dodijeljeni sto, napomena, trajanje, a za odbijenu razlog i
/// predlozeni termin. Otkazivanje se nudi samo kad ga server dozvoljava (`allowedTransitions`).
class ReservationDetailScreen extends StatefulWidget {
  const ReservationDetailScreen({super.key, required this.reservationId});

  final int reservationId;

  @override
  State<ReservationDetailScreen> createState() => _ReservationDetailScreenState();
}

class _ReservationDetailScreenState extends State<ReservationDetailScreen> {
  late final ReservationService _service = context.read<ReservationService>();

  Reservation? _reservation;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final loaded = await _service.byId(widget.reservationId);
      if (mounted) setState(() => _reservation = loaded);
    } on ApiException catch (e) {
      if (mounted && _reservation == null) setState(() => _error = e.message);
    }
  }

  Future<void> _cancel(Reservation reservation) async {
    final cancelled = await cancelReservation(context, reservation);
    if (cancelled != null && mounted) setState(() => _reservation = cancelled);
  }

  @override
  Widget build(BuildContext context) {
    final reservation = _reservation;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rezervacija'),
        actions: [
          if (reservation != null) StatusPill.reservation(reservation.status),
          const SizedBox(width: AppSpacing.section),
        ],
      ),
      body: SafeArea(
        child: switch ((reservation, _error)) {
          (final reservation?, _) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: AppSpacing.screen,
              children: [
                _Info(reservation: reservation),
                if (reservation.status == ReservationStatus.rejected) ...[
                  const SizedBox(height: AppSpacing.section),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.section),
                      child: RejectionNote(reservation: reservation),
                    ),
                  ),
                ],
                if (reservation.isCancellable) ...[
                  const SizedBox(height: AppSpacing.section),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    onPressed: () => _cancel(reservation),
                    icon: const Icon(Icons.close),
                    label: Text(cancelLabel(reservation)),
                  ),
                ],
              ],
            ),
          ),
          (_, final error?) => ErrorView(message: error, onRetry: _load),
          _ => const LoadingView(),
        },
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.reservation});

  final Reservation reservation;

  @override
  Widget build(BuildContext context) {
    final at = reservation.reservationAt;
    final end = at.add(Duration(minutes: reservation.durationMinutes));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          children: [
            _Row(Icons.calendar_today_outlined, 'Datum', '${weekdayName(at)}, ${formatDate(at)}'),
            _Row(Icons.schedule, 'Vrijeme', '${formatTime(at)} – ${formatTime(end)}'),
            _Row(
              Icons.people_outline,
              'Gosti',
              '${reservation.guests} ${pluralize(reservation.guests, one: 'osoba', few: 'osobe', many: 'osoba')}',
            ),
            _Row(Icons.place_outlined, 'Zona', reservation.zoneName),
            _Row(
              Icons.table_restaurant_outlined,
              'Sto',
              reservation.tableNumber?.toString() ?? (reservation.status == ReservationStatus.pending ? 'Dodjeljuje se po potvrdi' : '—'),
            ),
            if (reservation.note != null) _Row(Icons.chat_bubble_outline, 'Napomena', reservation.note!),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
