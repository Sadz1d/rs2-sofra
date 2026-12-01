import 'package:flutter/material.dart';

import '../../../models/reservation.dart';
import '../../../models/reservation_status.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/status_pill.dart';
import '../reservation_actions.dart';

/// Kartica rezervacije (m10): datum, vrijeme, status, broj osoba i zona; za odbijenu razlog i predlozeni termin, a
/// dugme otkazivanja samo kad ga server dozvoljava (`allowedTransitions`).
class ReservationCard extends StatelessWidget {
  const ReservationCard({super.key, required this.reservation, required this.onTap, required this.onCancel});

  final Reservation reservation;
  final VoidCallback onTap;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = reservation.reservationAt;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _DateTile(date: at),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(formatTime(at), style: theme.textTheme.titleMedium)),
                            StatusPill.reservation(reservation.status),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.people_outline, size: 16, color: AppColors.muted),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                reservation.summary,
                                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (reservation.status == ReservationStatus.rejected) ...[
                const SizedBox(height: AppSpacing.gap),
                RejectionNote(reservation: reservation),
              ],
              if (reservation.isCancellable) ...[
                const SizedBox(height: AppSpacing.gap),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    backgroundColor: reservation.status == ReservationStatus.confirmed
                        ? AppColors.danger.withValues(alpha: 0.08)
                        : null,
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
                  ),
                  onPressed: onCancel,
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(cancelLabel(reservation)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Razlog odbijanja i, ako ga restoran nudi, termin koji predlaze umjesto trazenog.
class RejectionNote extends StatelessWidget {
  const RejectionNote({super.key, required this.reservation});

  final Reservation reservation;

  @override
  Widget build(BuildContext context) {
    final alternative = reservation.alternativeAt;
    final reason = reservation.rejectReason;
    final text = [
      if (reason != null) 'Razlog: $reason',
      if (alternative != null) 'Predlažemo ${formatDayAndTimeSuggestion(alternative, reservation.reservationAt)}.',
    ].join(' ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 16, color: AppColors.danger),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text.isEmpty ? 'Restoran je odbio ovaj zahtjev.' : text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.danger),
          ),
        ),
      ],
    );
  }
}

/// Predlozeni termin: samo vrijeme kad je istog dana kao trazeni, inace datum i vrijeme.
String formatDayAndTimeSuggestion(DateTime alternative, DateTime requested) {
  final sameDay =
      alternative.year == requested.year && alternative.month == requested.month && alternative.day == requested.day;
  return sameDay ? formatTime(alternative) : '${formatDate(alternative)} u ${formatTime(alternative)}';
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.dark.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        children: [
          Text(weekdayShortName(date), style: theme.textTheme.labelSmall?.copyWith(color: AppColors.muted)),
          Text('${date.day}', style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }
}
