import 'package:flutter/material.dart';

import '../../../models/lookup_option.dart';
import '../../../models/menu_filter.dart';
import '../../../utils/validators.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_text_field.dart';

/// Dijalog "Filteri": dostupnost, raspon cijene, alergen i oznaka. Alergeni i oznake dolaze iz baze. Vraca novi
/// filter (ili null ako se dijalog zatvori "X"-om).
Future<MenuFilter?> showMenuFilterDialog(
  BuildContext context, {
  required MenuFilter filter,
  required List<LookupOption> allergens,
  required List<LookupOption> dietaryTags,
}) {
  return showDialog<MenuFilter>(
    context: context,
    builder: (_) => _MenuFilterDialog(filter: filter, allergens: allergens, dietaryTags: dietaryTags),
  );
}

class _MenuFilterDialog extends StatefulWidget {
  const _MenuFilterDialog({required this.filter, required this.allergens, required this.dietaryTags});

  final MenuFilter filter;
  final List<LookupOption> allergens;
  final List<LookupOption> dietaryTags;

  @override
  State<_MenuFilterDialog> createState() => _MenuFilterDialogState();
}

class _MenuFilterDialogState extends State<_MenuFilterDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _minPrice = TextEditingController(text: _amountText(widget.filter.minPrice));
  late final _maxPrice = TextEditingController(text: _amountText(widget.filter.maxPrice));
  late bool _onlyAvailable = widget.filter.onlyAvailable;
  late int? _allergenId = widget.filter.allergenId;
  late int? _dietaryTagId = widget.filter.dietaryTagId;

  static String _amountText(double? value) => value == null ? '' : value.toStringAsFixed(2).replaceAll('.', ',');

  @override
  void dispose() {
    _minPrice.dispose();
    _maxPrice.dispose();
    super.dispose();
  }

  String? _maxPriceError(String? value) {
    final error = Validators.optionalAmount(value);
    if (error != null) return error;
    final min = Validators.parseAmount(_minPrice.text);
    final max = Validators.parseAmount(value);
    if (min != null && max != null && max < min) return 'Najveća cijena ne može biti manja od najmanje.';
    return null;
  }

  void _apply() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      widget.filter.withDetails(
        onlyAvailable: _onlyAvailable,
        minPrice: Validators.parseAmount(_minPrice.text),
        maxPrice: Validators.parseAmount(_maxPrice.text),
        allergenId: _allergenId,
        dietaryTagId: _dietaryTagId,
      ),
    );
  }

  void _reset() => Navigator.of(context).pop(widget.filter.withDetails(onlyAvailable: false));

  List<DropdownOption<int?>> _options(List<LookupOption> lookups, String anyLabel) => [
    DropdownOption<int?>(null, anyLabel),
    for (final lookup in lookups) DropdownOption<int?>(lookup.id, lookup.name),
  ];

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Filteri',
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Samo dostupna jela'),
              value: _onlyAvailable,
              onChanged: (value) => setState(() => _onlyAvailable = value),
            ),
            const SizedBox(height: 8),
            Text('Raspon cijene (KM)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'Od',
                    controller: _minPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: Validators.optionalAmount,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'Do',
                    controller: _maxPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    validator: _maxPriceError,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppDropdown<int?>(
              label: 'Bez alergena',
              value: _allergenId,
              options: _options(widget.allergens, 'Bez ograničenja'),
              onChanged: (value) => setState(() => _allergenId = value),
            ),
            const SizedBox(height: 16),
            AppDropdown<int?>(
              label: 'Oznaka',
              value: _dietaryTagId,
              options: _options(widget.dietaryTags, 'Sve oznake'),
              onChanged: (value) => setState(() => _dietaryTagId = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _reset, child: const Text('Poništi filtere')),
        FilledButton(onPressed: _apply, child: const Text('Primijeni')),
      ],
    );
  }
}
