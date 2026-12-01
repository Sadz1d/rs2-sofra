import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/lookup_config.dart';
import '../../../widgets/lookup_dropdown.dart';
import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/guest_option.dart';
import '../../../models/reservation_slot.dart';
import '../../../providers/reservations_provider.dart';
import '../../../providers/tables_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

const List<int> _durationOptions = [60, 90, 120, 150, 180, 240];

Future<void> showNewReservationDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const NewReservationDialog(),
  );
}

class NewReservationDialog extends StatefulWidget {
  const NewReservationDialog({super.key});

  @override
  State<NewReservationDialog> createState() => _NewReservationDialogState();
}

class _NewReservationDialogState extends State<NewReservationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _guestsController = TextEditingController(text: '2');
  final _noteController = TextEditingController();

  GuestOption? _guest;
  int? _zoneId;
  DateTime? _date;
  int _durationMinutes = 120;

  bool _checkingSlots = false;
  String? _slotsError;
  List<ReservationSlot> _slots = [];
  ReservationSlot? _selectedSlot;

  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void dispose() {
    _guestsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _resetSlots() {
    setState(() {
      _slots = [];
      _selectedSlot = null;
      _slotsError = null;
    });
  }

  Future<void> _pickGuest() async {
    final picked = await showGuestPickerDialog(context);
    if (picked != null && mounted) {
      setState(() => _guest = picked);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
      _resetSlots();
    }
  }

  Future<void> _checkAvailability() async {
    final guests = int.tryParse(_guestsController.text);
    if (_zoneId == null || _date == null || guests == null || guests <= 0) return;

    final reservationsProvider = context.read<ReservationsProvider>();
    setState(() {
      _checkingSlots = true;
      _slotsError = null;
      _selectedSlot = null;
    });
    try {
      final slots = await reservationsProvider.getAvailability(
        date: _date!,
        guests: guests,
        zoneId: _zoneId!,
        durationMinutes: _durationMinutes,
      );
      if (mounted) setState(() => _slots = slots);
    } catch (e) {
      if (mounted) setState(() => _slotsError = e is ApiException ? e.message : 'Greška pri provjeri dostupnosti.');
    } finally {
      if (mounted) setState(() => _checkingSlots = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_guest == null || _selectedSlot == null) return;

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });

    final reservationsProvider = context.read<ReservationsProvider>();
    try {
      await reservationsProvider.createForGuest(
        userId: _guest!.id,
        reservationAt: _selectedSlot!.slotStart,
        durationMinutes: _durationMinutes,
        guests: int.parse(_guestsController.text),
        zoneId: _zoneId!,
        note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, 'Rezervacija za ${_guest!.fullName} je kreirana.');
      }
    } on ApiException catch (e) {
      setState(() {
        _fieldErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors == null && mounted) {
        showAppToast(context, e.message, isError: true);
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zones = context.watch<TablesProvider>().zones;
    final canCheck = _zoneId != null && _date != null && (int.tryParse(_guestsController.text) ?? 0) > 0;

    return AppDialog(
      title: 'Nova rezervacija',
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Gost', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: Icon(_guest == null ? Icons.person_search_outlined : Icons.person_outline),
                  label: Text(_guest?.fullName ?? 'Odaberi gosta'),
                  onPressed: _pickGuest,
                ),
                FormErrorText(errors: _fieldErrors?['UserId']),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LookupDropdown<int>(
                        config: lookupConfigById('zones'),
                        reload: context.read<TablesProvider>().loadAll,
                        value: _zoneId,
                        label: 'Zona',
                        options: [for (final zone in zones) DropdownOption(zone.id, zone.name)],
                        onChanged: (value) {
                          setState(() => _zoneId = value);
                          _resetSlots();
                        },
                        validator: (value) => value == null ? 'Zona je obavezna.' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _guestsController,
                        decoration: const InputDecoration(labelText: 'Broj gostiju'),
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _resetSlots(),
                        validator: (value) =>
                            (value == null || int.tryParse(value) == null || int.parse(value) <= 0)
                                ? 'Unesite validan broj gostiju.'
                                : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(_date != null ? formatDate(_date!) : 'Datum'),
                        onPressed: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppDropdown<int>(
                        value: _durationMinutes,
                        label: 'Trajanje',
                        options: [
                          for (final minutes in _durationOptions)
                            DropdownOption(minutes, '$minutes min'),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _durationMinutes = value);
                          _resetSlots();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: Tooltip(
                    message: canCheck ? 'Provjeri dostupnost za odabranu zonu, datum i broj gostiju' : 'Odaberite zonu, datum i broj gostiju.',
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.search),
                      label: const Text('Prikaži slobodne termine'),
                      onPressed: canCheck && !_checkingSlots ? _checkAvailability : null,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_checkingSlots) const Center(child: CircularProgressIndicator()),
                if (_slotsError != null)
                  Text(_slotsError!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
                if (!_checkingSlots && _slotsError == null && _slots.isEmpty && _selectedSlot == null)
                  Text(
                    'Provjerite dostupnost da vidite slobodne termine.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_slots.isNotEmpty) ...[
                  Text('Slobodni termini', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in _slots)
                        ChoiceChip(
                          label: Text('${formatTime(slot.slotStart)} (${slot.availableTables} sto/ova)'),
                          selected: _selectedSlot == slot,
                          onSelected: (_) => setState(() => _selectedSlot = slot),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Napomena (opcionalno)'),
                ),
                FormErrorText(errors: _fieldErrors?['ReservationAt']),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: (_saving || _guest == null || _selectedSlot == null) ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kreiraj rezervaciju'),
        ),
      ],
    );
  }
}

Future<GuestOption?> showGuestPickerDialog(BuildContext context) {
  return showDialog<GuestOption>(
    context: context,
    builder: (_) => const _GuestPickerDialog(),
  );
}

class _GuestPickerDialog extends StatefulWidget {
  const _GuestPickerDialog();

  @override
  State<_GuestPickerDialog> createState() => _GuestPickerDialogState();
}

class _GuestPickerDialogState extends State<_GuestPickerDialog> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _loading = true;
  String? _error;
  List<GuestOption> _results = [];

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String value) async {
    final reservationsProvider = context.read<ReservationsProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await reservationsProvider.searchGuests(value);
      if (mounted) setState(() => _results = results);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Greška pri pretrazi gostiju.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Odaberi gosta',
      content: SizedBox(
        width: 380,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Pretraga po imenu ili prezimenu...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _onChanged,
            ),
            const SizedBox(height: 12),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Odustani'),
        ),
      ],
    );
  }

  Widget _buildResults() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: AppColors.danger)));
    }
    if (_results.isEmpty) {
      return const Center(child: Text('Nema pronađenih gostiju.'));
    }
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) {
        final guest = _results[index];
        return ListTile(
          title: Text(guest.fullName),
          subtitle: guest.phone != null ? Text(guest.phone!) : null,
          onTap: () => Navigator.of(context).pop(guest),
        );
      },
    );
  }
}
