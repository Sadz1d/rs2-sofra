import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/shift.dart';
import '../../../providers/staff_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_toast.dart';

Future<void> showShiftFormDialog(
  BuildContext context, {
  Shift? existing,
  int? initialUserId,
  DateTime? initialDate,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => ShiftFormDialog(existing: existing, initialUserId: initialUserId, initialDate: initialDate),
  );
}

class ShiftFormDialog extends StatefulWidget {
  const ShiftFormDialog({super.key, this.existing, this.initialUserId, this.initialDate});

  final Shift? existing;
  final int? initialUserId;
  final DateTime? initialDate;

  @override
  State<ShiftFormDialog> createState() => _ShiftFormDialogState();
}

class _ShiftFormDialogState extends State<ShiftFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  int? _userId;
  DateTime? _date;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _saving = false;
  String? _generalError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _userId = existing?.userId ?? widget.initialUserId;
    _date = existing?.date ?? widget.initialDate;
    _startTime = existing?.startTime;
    _endTime = existing?.endTime;
    _noteController.text = existing?.note ?? '';
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _startTime : _endTime) ?? const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_userId == null || _date == null || _startTime == null || _endTime == null) {
      setState(() => _generalError = 'Popunite zaposlenika, datum i vrijeme smjene.');
      return;
    }
    if (!(_endTime!.hour * 60 + _endTime!.minute > _startTime!.hour * 60 + _startTime!.minute)) {
      setState(() => _generalError = 'Kraj smjene mora biti poslije početka.');
      return;
    }

    setState(() {
      _saving = true;
      _generalError = null;
    });

    final staffProvider = context.read<StaffProvider>();
    final note = _noteController.text.trim().isEmpty ? null : _noteController.text.trim();

    try {
      if (widget.existing != null) {
        await staffProvider.updateShift(
          widget.existing!.id,
          userId: _userId!,
          date: _date!,
          startTime: formatTimeOfDay(_startTime!),
          endTime: formatTimeOfDay(_endTime!),
          note: note,
        );
      } else {
        await staffProvider.createShift(
          userId: _userId!,
          date: _date!,
          startTime: formatTimeOfDay(_startTime!),
          endTime: formatTimeOfDay(_endTime!),
          note: note,
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, widget.existing != null ? 'Smjena je sačuvana.' : 'Smjena je dodana.');
      }
    } on ApiException catch (e) {
      // Poruka o preklapanju smjena treba biti vidljiva u formi, ne samo kao toast.
      setState(() {
        _generalError = e.message;
        _saving = false;
      });
    } catch (e) {
      setState(() {
        _generalError = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final staffProvider = context.watch<StaffProvider>();
    final isEdit = widget.existing != null;

    return AppDialog(
      title: isEdit ? 'Uredi smjenu' : 'Dodaj smjenu',
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_generalError != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(_generalError!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
                  ),
                AppDropdown<int>(
                  value: _userId,
                  label: 'Zaposlenik *',
                  options: [
                    for (final member in staffProvider.staff)
                      DropdownOption(member.id, member.fullName),
                  ],
                  onChanged: (value) => setState(() => _userId = value),
                  validator: (value) => value == null ? 'Zaposlenik je obavezan.' : null,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(_date != null ? formatDate(_date!) : 'Datum *'),
                  onPressed: _pickDate,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(_startTime != null ? _startTime!.format(context) : 'Početak *'),
                        onPressed: () => _pickTime(isStart: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(_endTime != null ? _endTime!.format(context) : 'Kraj *'),
                        onPressed: () => _pickTime(isStart: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Napomena'),
                  maxLines: 2,
                ),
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
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Sačuvaj'),
        ),
      ],
    );
  }
}
