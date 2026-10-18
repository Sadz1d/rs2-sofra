import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../models/api_exception.dart';
import '../../../models/lookup_config.dart';
import '../../../providers/lookups_provider.dart';
import '../../../services/api_client.dart';
import '../../../utils/image_url.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

/// Forma sifarnika sastavljena iz [LookupConfig.fields] - ista za bocni panel, dijalog na uzim
/// prozorima i brzo dodavanje drzave unutar forme grada.
class LookupForm extends StatefulWidget {
  const LookupForm({super.key, required this.config, this.existing, required this.onSaved, required this.onCancel});

  final LookupConfig config;
  final JsonMap? existing;
  final ValueChanged<JsonMap> onSaved;
  final VoidCallback onCancel;

  @override
  State<LookupForm> createState() => _LookupFormState();
}

class _LookupFormState extends State<LookupForm> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _flags = {};
  int? _countryId;
  List<int>? _imageBytes;
  String? _imageName;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    for (final field in widget.config.fields) {
      switch (field.type) {
        case LookupFieldType.text || LookupFieldType.multilineText || LookupFieldType.integer:
          final initial = existing?[field.key];
          _controllers[field.key] = TextEditingController(text: initial == null ? '' : '$initial');
        case LookupFieldType.boolean:
          _flags[field.key] = existing?[field.key] as bool? ?? true;
        case LookupFieldType.country:
          _countryId = existing?[field.key] as int?;
      }
    }
    if (widget.config.fields.any((f) => f.type == LookupFieldType.country)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.read<LookupsProvider>().loadCountries());
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _imageName = file.name;
    });
  }

  String? _validateText(LookupField field, String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return field.required ? 'Polje "${field.label}" je obavezno.' : null;
    }
    if (field.type == LookupFieldType.integer) {
      final parsed = int.tryParse(text);
      final min = field.minValue;
      if (parsed == null || (min != null && parsed < min)) {
        return 'Polje "${field.label}" mora biti cijeli broj${min != null ? ' veći ili jednak $min' : ''}.';
      }
    }
    final max = field.maxLength;
    if (max != null && text.length > max) {
      return 'Polje "${field.label}" može imati najviše $max znakova.';
    }
    return null;
  }

  Map<String, dynamic> _buildBody() {
    final body = <String, dynamic>{};
    for (final field in widget.config.fields) {
      switch (field.type) {
        case LookupFieldType.text || LookupFieldType.multilineText:
          final text = _controllers[field.key]!.text.trim();
          body[field.key] = text.isEmpty ? null : text;
        case LookupFieldType.integer:
          body[field.key] = int.parse(_controllers[field.key]!.text.trim());
        case LookupFieldType.boolean:
          body[field.key] = _flags[field.key];
        case LookupFieldType.country:
          body[field.key] = _countryId;
      }
    }
    if (widget.config.hasImage) body['imageUrl'] = widget.existing?['imageUrl'];
    return body;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _fieldErrors = null;
    });
    try {
      final saved = await context.read<LookupsProvider>().save(
            widget.config,
            id: widget.existing?['id'] as int?,
            body: _buildBody(),
            imageBytes: _imageBytes,
            imageFileName: _imageName,
          );
      if (!mounted) return;
      showAppToast(context, 'Zapis "${saved['name']}" je sačuvan u šifarniku "${widget.config.title}".');
      widget.onSaved(saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors == null) showAppToast(context, e.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, 'Zapis nije sačuvan: $e', isError: true);
    }
  }

  Future<void> _addCountry() async {
    final created = await showDialog<JsonMap>(
      context: context,
      builder: (_) => LookupFormDialog(config: kCountriesLookup),
    );
    if (created != null && mounted) setState(() => _countryId = created['id'] as int);
  }

  @override
  Widget build(BuildContext context) {
    final lookups = context.watch<LookupsProvider>();
    final fields = widget.config.fields;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.config.hasImage) ...[
            _ImagePicker(
              pickedBytes: _imageBytes,
              existingUrl: widget.existing?['imageUrl'] as String?,
              onPick: _pickImage,
            ),
            const SizedBox(height: 16),
          ],
          for (final field in fields) ...[
            _buildField(field, lookups),
            FormErrorText(errors: _fieldErrors?[field.errorKey]),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: _saving ? null : widget.onCancel, child: const Text('Odustani')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check, size: 18),
                  label: const Text('Sačuvaj'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildField(LookupField field, LookupsProvider lookups) {
    final label = field.required ? '${field.label} *' : field.label;
    switch (field.type) {
      case LookupFieldType.text || LookupFieldType.multilineText || LookupFieldType.integer:
        return TextFormField(
          controller: _controllers[field.key],
          decoration: InputDecoration(labelText: label, hintText: field.hint),
          minLines: field.type == LookupFieldType.multilineText ? 2 : 1,
          maxLines: field.type == LookupFieldType.multilineText ? 4 : 1,
          keyboardType: field.type == LookupFieldType.integer ? TextInputType.number : null,
          inputFormatters: field.type == LookupFieldType.integer ? [FilteringTextInputFormatter.digitsOnly] : null,
          validator: (value) => _validateText(field, value),
        );
      case LookupFieldType.boolean:
        return SwitchListTile(
          value: _flags[field.key]!,
          title: Text(field.label),
          dense: true,
          contentPadding: EdgeInsets.zero,
          onChanged: (value) => setState(() => _flags[field.key] = value),
        );
      case LookupFieldType.country:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppDropdown<int>(
                    label: label,
                    value: _countryId,
                    options: [for (final country in lookups.countries) DropdownOption(country.id, country.name)],
                    onChanged: (value) => setState(() => _countryId = value),
                    validator: (value) => value == null ? 'Odaberite državu.' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Dodaj novu državu',
                  child: IconButton.outlined(onPressed: _addCountry, icon: const Icon(Icons.add)),
                ),
              ],
            ),
            FormErrorText(errors: lookups.countriesError == null ? null : [lookups.countriesError!]),
          ],
        );
    }
  }
}

class _ImagePicker extends StatelessWidget {
  const _ImagePicker({required this.pickedBytes, required this.existingUrl, required this.onPick});

  final List<int>? pickedBytes;
  final String? existingUrl;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveImageUrl(existingUrl);
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: const Color(0xFFF0EBE3),
            image: pickedBytes != null
                ? DecorationImage(image: MemoryImage(Uint8List.fromList(pickedBytes!)), fit: BoxFit.cover)
                : resolvedUrl != null
                    ? DecorationImage(image: CachedNetworkImageProvider(resolvedUrl), fit: BoxFit.cover)
                    : null,
          ),
          child: (pickedBytes == null && resolvedUrl == null) ? const Icon(Icons.image_outlined, color: Colors.black26) : null,
        ),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.upload_outlined, size: 16),
          label: const Text('Promijeni sliku'),
          onPressed: onPick,
        ),
      ],
    );
  }
}

/// Dijalog sa formom sifarnika i "X" gore desno - koristi se na uzim prozorima i za brzo dodavanje
/// drzave bez napustanja forme grada. Zatvara se sa snimljenim zapisom (ili null).
class LookupFormDialog extends StatelessWidget {
  const LookupFormDialog({super.key, required this.config, this.existing});

  final LookupConfig config;
  final JsonMap? existing;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
      title: Row(
        children: [
          Expanded(child: Text(existing == null ? config.newTitle : config.editTitle)),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Zatvori',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: LookupForm(
            config: config,
            existing: existing,
            onSaved: (saved) => Navigator.of(context).pop(saved),
            onCancel: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}
