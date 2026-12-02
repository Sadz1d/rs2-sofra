import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/lookup_config.dart';
import '../../../widgets/lookup_dropdown.dart';
import '../../../widgets/app_dialog.dart';
import '../../../models/api_exception.dart';
import '../../../models/inventory_item.dart';
import '../../../models/menu_item.dart';
import '../../../models/serving_period.dart';
import '../../../providers/inventory_provider.dart';
import '../../../providers/menu_provider.dart';
import '../../inventory/widgets/inventory_item_form_dialog.dart';
import '../../../utils/image_url.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

class MenuItemFormDialog extends StatefulWidget {
  const MenuItemFormDialog({super.key, this.existing});

  final MenuItem? existing;

  @override
  State<MenuItemFormDialog> createState() => _MenuItemFormDialogState();
}

class _IngredientRow {
  _IngredientRow({this.inventoryItemId, String quantity = ''}) : quantityController = TextEditingController(text: quantity);

  int? inventoryItemId;
  final TextEditingController quantityController;
}

class _MenuItemFormDialogState extends State<MenuItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  int? _categoryId;
  final Set<ServingPeriod> _servingPeriods = {};
  String? _periodsError;
  String? _ingredientsError;
  late bool _isAvailable;
  final Set<int> _allergenIds = {};
  final Set<int> _dietaryTagIds = {};
  final List<_IngredientRow> _ingredients = [];

  List<int>? _pickedImageBytes;
  String? _pickedImageName;

  bool _ingredientsLoading = false;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _descriptionController = TextEditingController(text: existing?.description ?? '');
    _priceController = TextEditingController(text: existing != null ? existing.price.toStringAsFixed(2) : '');
    _categoryId = existing?.menuCategoryId;
    _servingPeriods.addAll(existing?.servingPeriods ?? const {});
    _isAvailable = existing?.isAvailable ?? true;
    _allergenIds.addAll(existing?.allergens.map((a) => a.id) ?? const []);
    _dietaryTagIds.addAll(existing?.dietaryTags.map((d) => d.id) ?? const []);

    if (existing != null) {
      _ingredientsLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadIngredients(existing.id));
    }
  }

  Future<void> _loadIngredients(int id) async {
    final menuProvider = context.read<MenuProvider>();
    try {
      final ingredients = await menuProvider.getIngredients(id);
      if (!mounted) return;
      setState(() {
        for (final ingredient in ingredients) {
          _ingredients.add(_IngredientRow(inventoryItemId: ingredient.inventoryItemId, quantity: _trimZeros(ingredient.quantity)));
        }
        _ingredientsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _ingredientsLoading = false);
      showAppToast(context, 'Normativ nije moguće učitati.', isError: true);
    }
  }

  String _trimZeros(double value) {
    var text = value.toStringAsFixed(3);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    for (final row in _ingredients) {
      row.quantityController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImageBytes = bytes;
      _pickedImageName = file.name;
    });
  }

  /// Nova namirnica se dodaje kroz modal bez napustanja forme jela; nakon snimanja se osvjezavaju opcije i namirnica se odmah bira.
  Future<void> _addInventoryItem(_IngredientRow row) async {
    final inventory = context.read<InventoryProvider>();
    if (inventory.categories.isEmpty || inventory.units.isEmpty) await inventory.loadAll();
    if (!mounted) return;
    final createdId = await showDialog<int>(context: context, builder: (_) => const InventoryItemFormDialog());
    if (createdId == null || !mounted) return;
    await context.read<MenuProvider>().loadLookups();
    if (mounted) {
      setState(() {
        row.inventoryItemId = createdId;
        _ingredientsError = null;
      });
    }
  }

  void _addIngredientRow() {
    setState(() => _ingredients.add(_IngredientRow()));
  }

  void _removeIngredientRow(_IngredientRow row) {
    setState(() {
      _ingredients.remove(row);
      row.quantityController.dispose();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_servingPeriods.isEmpty) {
      setState(() => _periodsError = 'Odaberite barem jedan period posluživanja.');
      return;
    }

    final ingredientIds = _ingredients.where((r) => r.inventoryItemId != null).map((r) => r.inventoryItemId).toList();
    if (ingredientIds.toSet().length != ingredientIds.length) {
      setState(() => _ingredientsError = 'Ista namirnica se ne može navesti dva puta u normativu.');
      return;
    }

    setState(() {
      _saving = true;
      _fieldErrors = null;
      _periodsError = null;
      _ingredientsError = null;
    });

    final menuProvider = context.read<MenuProvider>();
    try {
      final int id;
      if (widget.existing != null) {
        id = widget.existing!.id;
        await menuProvider.updateItem(
          id,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
          price: double.parse(_priceController.text),
          menuCategoryId: _categoryId!,
          servingPeriods: _servingPeriods,
          isAvailable: _isAvailable,
          allergenIds: _allergenIds.toList(),
          dietaryTagIds: _dietaryTagIds.toList(),
        );
      } else {
        id = await menuProvider.createItem(
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
          price: double.parse(_priceController.text),
          menuCategoryId: _categoryId!,
          servingPeriods: _servingPeriods,
          isAvailable: _isAvailable,
          allergenIds: _allergenIds.toList(),
          dietaryTagIds: _dietaryTagIds.toList(),
        );
      }

      if (_pickedImageBytes != null) {
        await menuProvider.uploadImage(id, _pickedImageBytes!, _pickedImageName!);
      }

      final lines = [
        for (final row in _ingredients)
          if (row.inventoryItemId != null && row.quantityController.text.trim().isNotEmpty)
            (inventoryItemId: row.inventoryItemId!, quantity: double.parse(row.quantityController.text)),
      ];
      await menuProvider.updateIngredients(id, lines);

      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, widget.existing != null ? 'Jelo "${_nameController.text.trim()}" je sačuvano.' : 'Jelo "${_nameController.text.trim()}" je kreirano.');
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

    return AppDialog(
      title: isEdit ? 'Uredi jelo' : 'Novo jelo',
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ImagePicker(
                  existingUrl: widget.existing?.imageUrl,
                  pickedBytes: _pickedImageBytes,
                  onPick: _pickImage,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Naziv *'),
                  validator: (value) => (value == null || value.trim().isEmpty) ? 'Naziv je obavezan.' : null,
                ),
                FormErrorText(errors: _fieldErrors?['Name']),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: LookupDropdown<int>(
                        config: lookupConfigById('menu-categories'),
                        reload: menuProvider.loadLookups,
                        value: _categoryId,
                        label: 'Kategorija *',
                        options: [
                          for (final category in menuProvider.categories)
                            DropdownOption(category.id, category.name),
                        ],
                        onChanged: (value) => setState(() => _categoryId = value),
                        validator: (value) => value == null ? 'Kategorija je obavezna.' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        decoration: const InputDecoration(labelText: 'Cijena (KM) *'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (value) {
                          final parsed = double.tryParse(value ?? '');
                          if (parsed == null || parsed <= 0) return 'Unesite validnu cijenu.';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                FormErrorText(errors: _fieldErrors?['MenuCategoryId'] ?? _fieldErrors?['Price']),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(labelText: 'Opis'),
                  maxLines: 3,
                ),
                FormErrorText(errors: _fieldErrors?['Description']),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Period dana *', style: Theme.of(context).textTheme.titleSmall),
                          for (final period in ServingPeriod.values)
                            CheckboxListTile(
                              value: _servingPeriods.contains(period),
                              title: Text(period.label),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (checked) => setState(() {
                                _periodsError = null;
                                if (checked ?? false) {
                                  _servingPeriods.add(period);
                                } else {
                                  _servingPeriods.remove(period);
                                }
                              }),
                            ),
                          FormErrorText(errors: _periodsError == null ? null : [_periodsError!]),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SwitchListTile(
                        value: _isAvailable,
                        title: const Text('Dostupno gostima'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (value) => setState(() => _isAvailable = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Alergeni', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final allergen in menuProvider.allergens)
                      FilterChip(
                        label: Text(allergen.name),
                        selected: _allergenIds.contains(allergen.id),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _allergenIds.add(allergen.id);
                          } else {
                            _allergenIds.remove(allergen.id);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Prehrambene oznake', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in menuProvider.dietaryTags)
                      FilterChip(
                        label: Text(tag.name),
                        selected: _dietaryTagIds.contains(tag.id),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _dietaryTagIds.add(tag.id);
                          } else {
                            _dietaryTagIds.remove(tag.id);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text('Normativ (utrošak namirnica po porciji)', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    TextButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Dodaj namirnicu'),
                      onPressed: _addIngredientRow,
                    ),
                  ],
                ),
                if (_ingredientsLoading) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
                for (final row in _ingredients) _IngredientRowWidget(
                      row: row,
                      options: menuProvider.inventoryOptions,
                      onChanged: (id) => setState(() {
                        row.inventoryItemId = id;
                        _ingredientsError = null;
                      }),
                      onAddItem: () => _addInventoryItem(row),
                      onRemove: () => _removeIngredientRow(row),
                    ),
                FormErrorText(errors: [?_ingredientsError, ...?_fieldErrors?['Ingredients']]),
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
        FilledButton.icon(
          icon: const Icon(Icons.check, size: 18),
          onPressed: _saving ? null : _submit,
          label: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Sačuvaj promjene'),
        ),
      ],
    );
  }
}

class _ImagePicker extends StatelessWidget {
  const _ImagePicker({required this.existingUrl, required this.pickedBytes, required this.onPick});

  final String? existingUrl;
  final List<int>? pickedBytes;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(existingUrl);
    return Row(
      children: [
        Container(
          width: 96,
          height: 72,
          decoration: BoxDecoration(
            color: const Color(0xFFF0EBE3),
            borderRadius: BorderRadius.circular(8),
            image: pickedBytes != null
                ? DecorationImage(image: MemoryImage(Uint8List.fromList(pickedBytes!)), fit: BoxFit.cover)
                : resolvedUrl != null
                    ? DecorationImage(image: CachedNetworkImageProvider(resolvedUrl), fit: BoxFit.cover)
                    : null,
          ),
          child: (pickedBytes == null && resolvedUrl == null) ? const Icon(Icons.restaurant, color: Colors.black26) : null,
        ),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.upload_outlined, size: 16),
          label: const Text('Promijeni sliku'),
          onPressed: onPick,
        ),
        const SizedBox(width: 8),
        Text('JPG/PNG/WEBP do 5 MB', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _IngredientRowWidget extends StatelessWidget {
  const _IngredientRowWidget({
    required this.row,
    required this.options,
    required this.onChanged,
    required this.onAddItem,
    required this.onRemove,
  });

  final _IngredientRow row;
  final List<InventoryItem> options;
  final ValueChanged<int?> onChanged;
  final VoidCallback onAddItem;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    String? selectedUnit;
    for (final option in options) {
      if (option.id == row.inventoryItemId) {
        selectedUnit = option.unitOfMeasureAbbreviation;
        break;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: AppDropdown<int>(
              value: row.inventoryItemId,
              dense: true,
              label: 'Namirnica',
              options: [
                for (final option in options) DropdownOption(option.id, option.name),
              ],
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Dodaj novu namirnicu',
            child: IconButton.outlined(onPressed: onAddItem, icon: const Icon(Icons.add, size: 18)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: row.quantityController,
              decoration: InputDecoration(labelText: 'Količina', suffixText: selectedUnit, isDense: true),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
