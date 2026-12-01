import 'package:flutter/material.dart';

import '../models/lookup_config.dart';
import '../services/api_client.dart';
import '../screens/lookups/widgets/lookup_form.dart';
import 'app_dropdown.dart';

/// Dropdown za strani kljuc (zona, kategorija, grad...) s dugmetom "+" koje otvara formu sifarnika u modalu.
/// Tako se nedostajuci zapis dodaje bez napustanja forme: nakon snimanja [reload] osvjezava opcije, a novi zapis se
/// odmah bira.
class LookupDropdown<T extends int?> extends StatelessWidget {
  const LookupDropdown({
    super.key,
    required this.config,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.reload,
    this.validator,
  });

  final LookupConfig config;
  final String label;
  final T? value;
  final List<DropdownOption<T>> options;
  final ValueChanged<T?> onChanged;

  /// Ponovo ucitava opcije u provideru koji ih drzi; poziva se nakon dodavanja novog zapisa.
  final Future<void> Function() reload;
  final FormFieldValidator<T>? validator;

  Future<void> _add(BuildContext context) async {
    final created = await showDialog<JsonMap>(
      context: context,
      builder: (_) => LookupFormDialog(config: config),
    );
    if (created == null) return;
    await reload();
    if (context.mounted) onChanged(created['id'] as T);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AppDropdown<T>(
            label: label,
            value: value,
            options: options,
            onChanged: onChanged,
            validator: validator,
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: config.addLabel,
          child: IconButton.outlined(onPressed: () => _add(context), icon: const Icon(Icons.add)),
        ),
      ],
    );
  }
}
