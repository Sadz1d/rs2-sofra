import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/reservation_slot.dart';
import '../../models/zone.dart';
import '../../providers/reservation_booking_provider.dart';
import '../../services/reservation_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/form_error_text.dart';
import '../../widgets/form_message.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/state_views.dart';
import '../../widgets/submit_button.dart';

/// Nova rezervacija (m09): datum u kalendaru, broj gostiju i zona, pa slobodni termini sa servera - zahtjev se moze
/// poslati tek kad je izabran konkretan termin. Zatvara se s `true` kad je zahtjev poslan.
class ReservationScreen extends StatelessWidget {
  const ReservationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ReservationBookingProvider(context.read<ReservationService>())..load(),
      child: const _BookingView(),
    );
  }
}

class _BookingView extends StatefulWidget {
  const _BookingView();

  @override
  State<_BookingView> createState() => _BookingViewState();
}

class _BookingViewState extends State<_BookingView> {
  static const _daysAhead = 90;

  final _note = TextEditingController();
  ApiException? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit(ReservationBookingProvider booking) async {
    final slot = booking.selectedSlot!;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Poslati zahtjev za rezervaciju?',
      message:
          '${booking.guests} ${pluralize(booking.guests, one: 'osoba', few: 'osobe', many: 'osoba')} · '
          '${weekdayName(slot.start)} ${formatDate(slot.start)} u ${formatTime(slot.start)} · ${booking.zone!.name}. '
          'Restoran će zahtjev potvrditi ili odbiti.',
      confirmLabel: 'Pošalji zahtjev',
    );
    if (!confirmed || !mounted) return;

    setState(() => _error = null);
    try {
      await booking.submit(note: _note.text);
      if (!mounted) return;
      showAppToast(
        context,
        'Zahtjev za rezervaciju je poslan. Obavijest o ishodu stiže putem notifikacije i e-maila.',
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<ReservationBookingProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Rezervacija stola')),
      body: SafeArea(child: _content(context, booking)),
    );
  }

  Widget _content(BuildContext context, ReservationBookingProvider booking) {
    if (booking.zonesLoading && booking.zones.isEmpty) return const LoadingView();
    if (booking.zonesError != null && booking.zones.isEmpty) {
      return ErrorView(message: booking.zonesError!, onRetry: booking.load);
    }

    final theme = Theme.of(context);
    final blocker = booking.submitBlocker;
    final today = DateTime.now();
    final firstDay = DateTime(today.year, today.month, today.day);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              Card(
                child: CalendarDatePicker(
                  initialDate: booking.date,
                  firstDate: firstDay,
                  lastDate: firstDay.add(const Duration(days: _daysAhead)),
                  onDateChanged: booking.setDate,
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _GuestsField(booking: booking, errors: _error?.errorsFor('Guests'))),
                  const SizedBox(width: AppSpacing.gap),
                  Expanded(child: _ZoneField(booking: booking, errors: _error?.errorsFor('ZoneId'))),
                ],
              ),
              const SizedBox(height: AppSpacing.section),
              Text('Vrijeme *', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.gap),
              _Slots(booking: booking),
              FormErrorText(errors: _error?.errorsFor('ReservationAt')),
              const SizedBox(height: AppSpacing.section),
              TextField(
                controller: _note,
                maxLength: ReservationBookingProvider.maxNoteLength,
                maxLines: 2,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Napomena',
                  hintText: 'npr. rođendan, sto uz ogradu',
                  prefixIcon: Icon(Icons.chat_bubble_outline),
                ),
              ),
              FormErrorText(errors: _error?.errorsFor('Note')),
              if (booking.selectedSlot case final slot?) ...[
                const SizedBox(height: AppSpacing.gap),
                FormMessage.success(_availabilityText(booking, slot)),
              ],
              const SizedBox(height: AppSpacing.gap),
              Text(
                'Rezervacija se šalje restoranu na potvrdu. Obavijest o ishodu stiže putem notifikacije i e-maila.',
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
              ),
              if (_error != null && _error!.fieldErrors == null) ...[
                const SizedBox(height: AppSpacing.gap),
                FormMessage.error(_error!.message),
              ],
            ],
          ),
        ),
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.gap, AppSpacing.screenInset, AppSpacing.gap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (blocker != null) ...[
                Text(blocker, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 6),
              ],
              SubmitButton(
                label: 'Pošalji zahtjev za rezervaciju',
                submitting: booking.submitting,
                onPressed: blocker == null ? () => _submit(booking) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _availabilityText(ReservationBookingProvider booking, ReservationSlot slot) {
    final tables = '${slot.availableTables} ${pluralize(slot.availableTables, one: 'sto', few: 'stola', many: 'stolova')}';
    final persons = '${booking.guests} ${pluralize(booking.guests, one: 'osobu', few: 'osobe', many: 'osoba')}';
    return 'Za $persons u ${weekdayName(slot.start)} ${formatShortDate(slot.start)} u ${formatTime(slot.start)} '
        'slobodno: $tables u zoni ${booking.zone!.name}.';
  }
}

class _GuestsField extends StatelessWidget {
  const _GuestsField({required this.booking, required this.errors});

  final ReservationBookingProvider booking;
  final List<String>? errors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Broj gostiju *', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 6),
        SizedBox(
          height: 56,
          child: QuantityStepper(
            quantity: booking.guests,
            onDecrease: booking.guests > 1 ? () => booking.setGuests(booking.guests - 1) : null,
            onIncrease: booking.guests < booking.maxGuests ? () => booking.setGuests(booking.guests + 1) : null,
          ),
        ),
        FormErrorText(errors: errors),
      ],
    );
  }
}

class _ZoneField extends StatelessWidget {
  const _ZoneField({required this.booking, required this.errors});

  final ReservationBookingProvider booking;
  final List<String>? errors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDropdown<Zone>(
          label: 'Zona *',
          value: booking.zone,
          options: [for (final zone in booking.zones) DropdownOption(zone, zone.name)],
          onChanged: booking.setZone,
        ),
        FormErrorText(errors: errors),
      ],
    );
  }
}

/// Slobodni termini kao cipovi; prije izbora uslova, tokom ucitavanja i kad ih nema prikazuje odgovarajucu poruku.
class _Slots extends StatelessWidget {
  const _Slots({required this.booking});

  final ReservationBookingProvider booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted);

    if (booking.slotsLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.gap),
        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (booking.slotsError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormMessage.error(booking.slotsError!),
          TextButton.icon(
            onPressed: booking.retrySlots,
            icon: const Icon(Icons.refresh),
            label: const Text('Pokušaj ponovo'),
          ),
        ],
      );
    }
    if (booking.slots.isEmpty) {
      return Text(
        'Nema slobodnih termina za odabrani datum, broj gostiju i zonu. Pokušajte drugi datum ili zonu.',
        style: muted,
      );
    }
    return Wrap(
      spacing: AppSpacing.gap - 4,
      runSpacing: 0,
      children: [
        for (final slot in booking.slots)
          ChoiceChip(
            label: Text(formatTime(slot.start)),
            selected: booking.selectedSlot == slot,
            showCheckmark: false,
            labelStyle: TextStyle(color: booking.selectedSlot == slot ? Colors.white : AppColors.dark),
            onSelected: (selected) => booking.selectSlot(selected ? slot : null),
          ),
      ],
    );
  }
}
