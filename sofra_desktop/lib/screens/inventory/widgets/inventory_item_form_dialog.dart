import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/inventory_item.dart';
import '../../../models/lookup_config.dart';
import '../../../widgets/lookup_dropdown.dart';
import '../../../providers/inventory_provider.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

/// Forma za kreiranje/izmjenu namirnice - kolicina se namjerno ne uredjuje ovdje,
/// mijenja se iskljucivo kroz Ulaz/Izlaz/Otpis (AdjustInventoryDialog).
class InventoryItemFormDialog extends StatefulWidget {
  const InventoryItemFormDialog({super.key, this.existing});

  final InventoryItem? existing;

  @override
  State<InventoryItemFormDialog> createState() => _InventoryItemFormDialogState();
}

class _InventoryItemFormDialogState extends State<InventoryItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _minQuantityController;
  late final TextEditingController _unitCostController;
  int? _categoryId;
  int? _unitId;
  late bool _isActive;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _minQuantityController = TextEditingController(text: existing != null ? _trimZeros(existing.minQuantity) : '');
    _unitCostController = TextEditingController(text: existing?.unitCost != null ? _trimZeros(existing!.unitCost!) : '');
    _categoryId = existing?.inventoryCategoryId;
    _unitId = existing?.unitOfMeasureId;
    _isActive = existing?.isActive ?? true;
  }

  String _trimZeros(double value) {
    var text = value.toStringAsFixed(3);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _minQuantityController.dispose();
    _unitCostController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });

    final inventoryProvider = context.read<InventoryProvider>();
    final name = _nameController.text.trim();
    final minQuantity = double.parse(_minQuantityController.text);
    final unitCostText = _unitCostController.text.trim();
    final unitCost = unitCostText.isEmpty ? null : double.parse(unitCostText);

    try {
      int? savedId = widget.existing?.id;
      if (widget.existing != null) {
        await inventoryProvider.updateItem(
          widget.existing!.id,
          name: name,
          inventoryCategoryId: _categoryId!,
          unitOfMeasureId: _unitId!,
          minQuantity: minQuantity,
          unitCost: unitCost,
          isActive: _isActive,
        );
      } else {
        savedId = await inventoryProvider.createItem(
          name: name,
          inventoryCategoryId: _categoryId!,
          unitOfMeasureId: _unitId!,
          minQuantity: minQuantity,
          unitCost: unitCost,
        );
      }
      if (mounted) {
        // Dijalog vraca Id snimljene namirnice (forma jela je tako odmah bira kao sastojak).
        Navigator.of(context).pop(savedId);
        showAppToast(context, widget.existing != null ? 'Namirnica "$name" je sačuvana.' : 'Namirnica "$name" je kreirana.');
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
    final inventoryProvider = context.watch<InventoryProvider>();
    final isEdit = widget.existing != null;

    return AppDialog(
      title: isEdit ? 'Uredi namirnicu ${widget.existing!.name}' : 'Nova namirnica',
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Naziv *'),
                  validator: (value) => (value == null || value.trim().isEmpty) ? 'Naziv je obavezan.' : null,
                ),
                FormErrorText(errors: _fieldErrors?['Name']),
                const SizedBox(height: 12),
                LookupDropdown<int>(
                  config: lookupConfigById('inventory-categories'),
                  reload: inventoryProvider.loadAll,
                  value: _categoryId,
                  label: 'Kategorija namirnice *',
                  options: [
                    for (final category in inventoryProvider.categories)
                      DropdownOption(category.id, category.name),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                  validator: (value) => value == null ? 'Kategorija je obavezna.' : null,
                ),
                FormErrorText(errors: _fieldErrors?['InventoryCategoryId']),
                const SizedBox(height: 12),
                LookupDropdown<int>(
                  config: lookupConfigById('units'),
                  reload: inventoryProvider.loadAll,
                  value: _unitId,
                  label: 'Jedinica mjere *',
                  options: [
                    for (final unit in inventoryProvider.units)
                      DropdownOption(unit.id, '${unit.name} (${unit.abbreviation})'),
                  ],
                  onChanged: (value) => setState(() => _unitId = value),
                  validator: (value) => value == null ? 'Jedinica mjere je obavezna.' : null,
                ),
                FormErrorText(errors: _fieldErrors?['UnitOfMeasureId']),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _minQuantityController,
                        decoration: const InputDecoration(labelText: 'Minimalna količina *'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (value) {
                          final parsed = double.tryParse(value ?? '');
                          if (parsed == null || parsed < 0) return 'Unesite validnu količinu.';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _unitCostController,
                        decoration: const InputDecoration(labelText: 'Nabavna cijena (KM)'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return null;
                          final parsed = double.tryParse(value);
                          if (parsed == null || parsed < 0) return 'Unesite validnu cijenu.';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                FormErrorText(errors: _fieldErrors?['MinQuantity'] ?? _fieldErrors?['UnitCost']),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    value: _isActive,
                    title: const Text('Aktivna'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                ],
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
              : Text(isEdit ? 'Sačuvaj' : 'Kreiraj'),
        ),
      ],
    );
  }
}
