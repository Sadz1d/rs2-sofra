import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/inventory_item.dart';
import '../../../models/inventory_transaction.dart';
import '../../../providers/inventory_provider.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

Future<void> showAdjustInventoryDialog(
  BuildContext context, {
  required InventoryItem item,
  required InventoryTransactionType initialType,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => AdjustInventoryDialog(item: item, initialType: initialType),
  );
}

class AdjustInventoryDialog extends StatefulWidget {
  const AdjustInventoryDialog({super.key, required this.item, required this.initialType});

  final InventoryItem item;
  final InventoryTransactionType initialType;

  @override
  State<AdjustInventoryDialog> createState() => _AdjustInventoryDialogState();
}

class _AdjustInventoryDialogState extends State<AdjustInventoryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  late InventoryTransactionType _type;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });
    final inventoryProvider = context.read<InventoryProvider>();
    try {
      await inventoryProvider.adjust(
        widget.item.id,
        type: _type,
        quantity: double.parse(_quantityController.text.replaceAll(',', '.')),
        note: _noteController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, 'Stanje namirnice "${widget.item.name}" je ažurirano.');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _fieldErrors = e.fieldErrors;
      });
      if (e.fieldErrors == null) showAppToast(context, e.message, isError: true);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Promjena stanja - ${widget.item.name}',
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Trenutno stanje: ${_formatQuantity(widget.item.quantity)} ${widget.item.unitOfMeasureAbbreviation}'),
              const SizedBox(height: 16),
              SegmentedButton<InventoryTransactionType>(
                segments: const [
                  ButtonSegment(value: InventoryTransactionType.inbound, label: Text('Ulaz'), icon: Icon(Icons.add)),
                  ButtonSegment(value: InventoryTransactionType.outbound, label: Text('Izlaz'), icon: Icon(Icons.remove)),
                  ButtonSegment(value: InventoryTransactionType.writeOff, label: Text('Otpis'), icon: Icon(Icons.delete_sweep_outlined)),
                ],
                selected: {_type},
                onSelectionChanged: (selection) => setState(() => _type = selection.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _quantityController,
                autofocus: true,
                decoration: InputDecoration(labelText: 'Količina *', suffixText: widget.item.unitOfMeasureAbbreviation),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                  if (parsed == null || parsed <= 0) return 'Unesite validnu količinu.';
                  return null;
                },
              ),
              FormErrorText(errors: _fieldErrors?['Quantity']),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(labelText: 'Razlog *'),
                maxLines: 2,
                validator: (value) => (value == null || value.trim().isEmpty) ? 'Razlog je obavezan.' : null,
              ),
              FormErrorText(errors: _fieldErrors?['Note']),
            ],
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
              : const Text('Potvrdi'),
        ),
      ],
    );
  }

  String _formatQuantity(double value) {
    var text = value.toStringAsFixed(3);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }
}
