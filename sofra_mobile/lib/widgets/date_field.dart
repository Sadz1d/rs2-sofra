import 'package:flutter/material.dart';

import '../utils/formatting.dart';
import 'form_error_text.dart';

/// Polje za datum: dodir otvara birac datuma (nikad rucni unos), a "X" ponistava izbor. Greska se prikazuje ispod polja.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.errorText,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? errorText;

  Future<void> _pick(BuildContext context) async {
    final initial = value ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : (initial.isAfter(lastDate) ? lastDate : initial),
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: label,
      cancelText: 'Odustani',
      confirmText: 'Odaberi',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final selected = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pick(context),
          child: InputDecorator(
            isEmpty: selected == null,
            decoration: InputDecoration(
              labelText: label,
              suffixIcon: selected == null
                  ? const Icon(Icons.calendar_today_outlined, size: 20)
                  : IconButton(icon: const Icon(Icons.close), tooltip: 'Ukloni datum', onPressed: () => onChanged(null)),
            ),
            child: Text(selected == null ? '' : formatDate(selected)),
          ),
        ),
        FormErrorText(errors: errorText == null ? null : [errorText!]),
      ],
    );
  }
}
