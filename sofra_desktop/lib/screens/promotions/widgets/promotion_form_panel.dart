import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/api_exception.dart';
import '../../../models/promotion.dart';
import '../../../providers/menu_provider.dart';
import '../../../providers/promotions_provider.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

class PromotionFormPanel extends StatefulWidget {
  const PromotionFormPanel({super.key, this.existing, required this.onClose});

  final Promotion? existing;
  final VoidCallback onClose;

  @override
  State<PromotionFormPanel> createState() => _PromotionFormPanelState();
}

class _PromotionFormPanelState extends State<PromotionFormPanel> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _valueController;
  late final TextEditingController _maxUsesController;
  late final TextEditingController _minOrderController;
  DiscountType _discountType = DiscountType.percentage;
  PromotionScope _scope = PromotionScope.allItems;
  int? _menuCategoryId;
  DateTime? _validFrom;
  DateTime? _validTo;
  late bool _isActive;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _codeController = TextEditingController(text: existing?.code ?? '');
    _valueController = TextEditingController(text: existing != null ? _trimZeros(existing.value) : '');
    _maxUsesController = TextEditingController(text: existing?.maxUses?.toString() ?? '');
    _minOrderController = TextEditingController(text: existing?.minOrderAmount != null ? _trimZeros(existing!.minOrderAmount!) : '');
    _discountType = existing?.discountType ?? DiscountType.percentage;
    _scope = existing?.scope ?? PromotionScope.allItems;
    _menuCategoryId = existing?.menuCategoryId;
    _validFrom = existing?.validFrom;
    _validTo = existing?.validTo;
    _isActive = existing?.isActive ?? true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final menuProvider = context.read<MenuProvider>();
      if (menuProvider.categories.isEmpty) menuProvider.loadLookups();
    });
  }

  String _trimZeros(double value) {
    var text = value.toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _valueController.dispose();
    _maxUsesController.dispose();
    _minOrderController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _validFrom : _validTo) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isFrom) {
          _validFrom = picked;
        } else {
          _validTo = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_validFrom == null || _validTo == null) {
      showAppToast(context, 'Odaberite period važenja.', isError: true);
      return;
    }

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });

    final promotionsProvider = context.read<PromotionsProvider>();
    final name = _nameController.text.trim();
    final maxUsesText = _maxUsesController.text.trim();
    final minOrderText = _minOrderController.text.trim();

    try {
      if (widget.existing != null) {
        await promotionsProvider.updatePromotion(
          widget.existing!.id,
          name: name,
          code: _codeController.text.trim().toUpperCase(),
          discountType: _discountType,
          value: double.parse(_valueController.text),
          scope: _scope,
          menuCategoryId: _scope == PromotionScope.category ? _menuCategoryId : null,
          validFrom: _validFrom!,
          validTo: _validTo!,
          maxUses: maxUsesText.isEmpty ? null : int.parse(maxUsesText),
          minOrderAmount: minOrderText.isEmpty ? null : double.parse(minOrderText),
          isActive: _isActive,
        );
      } else {
        await promotionsProvider.createPromotion(
          name: name,
          code: _codeController.text.trim().toUpperCase(),
          discountType: _discountType,
          value: double.parse(_valueController.text),
          scope: _scope,
          menuCategoryId: _scope == PromotionScope.category ? _menuCategoryId : null,
          validFrom: _validFrom!,
          validTo: _validTo!,
          maxUses: maxUsesText.isEmpty ? null : int.parse(maxUsesText),
          minOrderAmount: minOrderText.isEmpty ? null : double.parse(minOrderText),
          isActive: _isActive,
        );
      }
      if (mounted) {
        widget.onClose();
        showAppToast(context, widget.existing != null ? 'Promocija "$name" je sačuvana.' : 'Promocija "$name" je kreirana.');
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
    final menuProvider = context.watch<MenuProvider>();
    final isEdit = widget.existing != null;

    return Container(
      width: 380,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: Color(0x1A000000))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(isEdit ? 'Uredi promociju' : 'Nova promocija', style: Theme.of(context).textTheme.titleLarge),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Naziv *'),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Naziv je obavezan.' : null,
                    ),
                    FormErrorText(errors: _fieldErrors?['Name']),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codeController,
                      decoration: const InputDecoration(labelText: 'Promo kod *', helperText: 'Velika slova i brojevi'),
                      textCapitalization: TextCapitalization.characters,
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Kod je obavezan.' : null,
                    ),
                    FormErrorText(errors: _fieldErrors?['Code']),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<DiscountType>(
                            initialValue: _discountType,
                            decoration: const InputDecoration(labelText: 'Tip popusta *'),
                            items: [for (final type in DiscountType.values) DropdownMenuItem(value: type, child: Text(type.label))],
                            onChanged: (value) => setState(() => _discountType = value!),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _valueController,
                            decoration: const InputDecoration(labelText: 'Vrijednost *'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (value) {
                              final parsed = double.tryParse(value ?? '');
                              if (parsed == null || parsed <= 0) return 'Unesite validnu vrijednost.';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    FormErrorText(errors: _fieldErrors?['Value']),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<PromotionScope>(
                      initialValue: _scope,
                      decoration: const InputDecoration(labelText: 'Primjena na *'),
                      items: [for (final scope in PromotionScope.values) DropdownMenuItem(value: scope, child: Text(scope.label))],
                      onChanged: (value) => setState(() => _scope = value!),
                    ),
                    if (_scope == PromotionScope.category) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: _menuCategoryId,
                        decoration: const InputDecoration(labelText: 'Kategorija *'),
                        items: [
                          for (final category in menuProvider.categories)
                            DropdownMenuItem(value: category.id, child: Text(category.name)),
                        ],
                        onChanged: (value) => setState(() => _menuCategoryId = value),
                        validator: (value) => value == null ? 'Kategorija je obavezna za ovaj opseg.' : null,
                      ),
                    ],
                    FormErrorText(errors: _fieldErrors?['MenuCategoryId']),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: Text(_validFrom != null ? formatDate(_validFrom!) : 'Vrijedi od *'),
                            onPressed: () => _pickDate(isFrom: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: Text(_validTo != null ? formatDate(_validTo!) : 'Vrijedi do *'),
                            onPressed: () => _pickDate(isFrom: false),
                          ),
                        ),
                      ],
                    ),
                    FormErrorText(errors: _fieldErrors?['ValidTo']),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _maxUsesController,
                            decoration: const InputDecoration(labelText: 'Max. broj upotreba'),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return null;
                              final parsed = int.tryParse(value);
                              if (parsed == null || parsed <= 0) return 'Unesite validan broj.';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _minOrderController,
                            decoration: const InputDecoration(labelText: 'Min. iznos narudžbe (KM)'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return null;
                              final parsed = double.tryParse(value);
                              if (parsed == null || parsed < 0) return 'Unesite validan iznos.';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    FormErrorText(errors: _fieldErrors?['MaxUses'] ?? _fieldErrors?['MinOrderAmount']),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      value: _isActive,
                      title: const Text('Aktivna odmah po spremanju'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : widget.onClose,
                    child: const Text('Odustani'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.check, size: 18),
                    onPressed: _saving ? null : _submit,
                    label: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Sačuvaj'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
