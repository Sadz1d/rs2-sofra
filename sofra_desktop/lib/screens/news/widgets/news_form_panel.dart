import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/api_exception.dart';
import '../../../models/news_item.dart';
import '../../../providers/news_provider.dart';
import '../../../utils/formatting.dart';
import '../../../utils/image_url.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';
import '../../../widgets/side_panel.dart';

class NewsFormPanel extends StatefulWidget {
  const NewsFormPanel({super.key, this.existing, required this.onClose});

  final NewsItem? existing;
  final VoidCallback onClose;

  @override
  State<NewsFormPanel> createState() => _NewsFormPanelState();
}

class _NewsFormPanelState extends State<NewsFormPanel> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _textController;
  DateTime? _publishDate;
  TimeOfDay? _publishTime;
  DateTime? _expiresDate;
  TimeOfDay? _expiresTime;
  late bool _sendPush;
  List<int>? _pickedImageBytes;
  String? _imageError;
  String? _publishError;
  String? _expiresError;
  String? _pickedImageName;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _textController = TextEditingController(text: existing?.text ?? '');
    final publishAt = existing?.publishAt.toLocal();
    _publishDate = publishAt != null ? DateTime(publishAt.year, publishAt.month, publishAt.day) : null;
    _publishTime = publishAt != null ? TimeOfDay(hour: publishAt.hour, minute: publishAt.minute) : null;
    final expiresAt = existing?.expiresAt?.toLocal();
    _expiresDate = expiresAt != null ? DateTime(expiresAt.year, expiresAt.month, expiresAt.day) : null;
    _expiresTime = expiresAt != null ? TimeOfDay(hour: expiresAt.hour, minute: expiresAt.minute) : null;
    _sendPush = existing?.sendPush ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _textController.dispose();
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
      _imageError = null;
    });
  }

  Future<void> _pickDate({required bool isPublish}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isPublish ? _publishDate : _expiresDate) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() {
        _publishError = null;
        _expiresError = null;
        if (isPublish) {
          _publishDate = picked;
        } else {
          _expiresDate = picked;
        }
      });
    }
  }

  Future<void> _pickTime({required bool isPublish}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isPublish ? _publishTime : _expiresTime) ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isPublish) {
          _publishTime = picked;
        } else {
          _expiresTime = picked;
        }
      });
    }
  }

  Future<void> _submit({required bool publish}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_publishDate == null || (widget.existing == null && _pickedImageBytes == null)) {
      setState(() {
        _publishError = _publishDate == null ? 'Odaberite datum objave.' : null;
        _imageError = (widget.existing == null && _pickedImageBytes == null) ? 'Slika je obavezna (JPG, PNG ili WEBP do 5 MB).' : null;
      });
      return;
    }

    final publishAt = DateTime(
      _publishDate!.year, _publishDate!.month, _publishDate!.day,
      _publishTime?.hour ?? 0, _publishTime?.minute ?? 0,
    );
    DateTime? expiresAt;
    if (_expiresDate != null) {
      expiresAt = DateTime(
        _expiresDate!.year, _expiresDate!.month, _expiresDate!.day,
        _expiresTime?.hour ?? 23, _expiresTime?.minute ?? 59,
      );
      if (!expiresAt.isAfter(publishAt)) {
        setState(() => _expiresError = 'Kraj prikaza mora biti poslije datuma objave.');
        return;
      }
    }

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });

    final newsProvider = context.read<NewsProvider>();
    final title = _titleController.text.trim();

    try {
      final int id;
      if (widget.existing != null) {
        id = widget.existing!.id;
        await newsProvider.updateNews(
          id,
          title: title,
          text: _textController.text.trim(),
          publishAt: publishAt,
          expiresAt: expiresAt,
          isPublished: publish,
          sendPush: _sendPush,
        );
      } else {
        id = await newsProvider.createNews(
          title: title,
          text: _textController.text.trim(),
          publishAt: publishAt,
          expiresAt: expiresAt,
          isPublished: publish,
          sendPush: _sendPush,
        );
      }

      if (_pickedImageBytes != null) {
        await newsProvider.uploadImage(id, _pickedImageBytes!, _pickedImageName!);
      }

      if (mounted) {
        widget.onClose();
        showAppToast(context, publish ? 'Obavijest "$title" je objavljena.' : 'Nacrt "$title" je sačuvan.');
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
    final isEdit = widget.existing != null;
    final resolvedUrl = resolveImageUrl(widget.existing?.imageUrl);

    return SidePanel(
      width: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
            child: Row(
              children: [
                Expanded(child: Text(isEdit ? 'Uredi obavijest' : 'Nova obavijest', style: Theme.of(context).textTheme.titleLarge)),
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
                      controller: _titleController,
                      decoration: const InputDecoration(labelText: 'Naslov *'),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Naslov je obavezan.' : null,
                    ),
                    FormErrorText(errors: _fieldErrors?['Title']),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _textController,
                      decoration: const InputDecoration(labelText: 'Tekst *'),
                      maxLines: 4,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'Tekst je obavezan.';
                        if (value.trim().length < 20) return 'Tekst mora imati najmanje 20 znakova.';
                        return null;
                      },
                    ),
                    FormErrorText(errors: _fieldErrors?['Text']),
                    const SizedBox(height: 16),
                    Text('Slika ${isEdit ? '' : '*'}', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 96,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0EBE3),
                            borderRadius: BorderRadius.circular(8),
                            image: _pickedImageBytes != null
                                ? DecorationImage(image: MemoryImage(Uint8List.fromList(_pickedImageBytes!)), fit: BoxFit.cover)
                                : resolvedUrl != null
                                    ? DecorationImage(image: CachedNetworkImageProvider(resolvedUrl), fit: BoxFit.cover)
                                    : null,
                          ),
                          child: (_pickedImageBytes == null && resolvedUrl == null)
                              ? const Icon(Icons.image_outlined, color: Colors.black26)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.upload_outlined, size: 16),
                          label: const Text('Odaberi sliku'),
                          onPressed: _pickImage,
                        ),
                      ],
                    ),
                    Text('JPG/PNG do 5 MB', style: Theme.of(context).textTheme.bodySmall),
                    FormErrorText(errors: _imageError == null ? null : [_imageError!]),
                    const SizedBox(height: 16),
                    Text('Datum objave *', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: Text(_publishDate != null ? formatDate(_publishDate!) : 'Datum'),
                            onPressed: () => _pickDate(isPublish: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.access_time, size: 16),
                            label: Text(_publishTime != null ? _publishTime!.format(context) : 'Vrijeme'),
                            onPressed: () => _pickTime(isPublish: true),
                          ),
                        ),
                      ],
                    ),
                    FormErrorText(errors: _publishError == null ? null : [_publishError!]),
                    const SizedBox(height: 16),
                    Text('Kraj prikaza (opcionalno)', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today_outlined, size: 16),
                            label: Text(_expiresDate != null ? formatDate(_expiresDate!) : 'Datum'),
                            onPressed: () => _pickDate(isPublish: false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.access_time, size: 16),
                            label: Text(_expiresTime != null ? _expiresTime!.format(context) : 'Vrijeme'),
                            onPressed: () => _pickTime(isPublish: false),
                          ),
                        ),
                        if (_expiresDate != null)
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() {
                              _expiresDate = null;
                              _expiresTime = null;
                            }),
                          ),
                      ],
                    ),
                    FormErrorText(errors: [?_expiresError, ...?_fieldErrors?['ExpiresAt']]),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: _sendPush,
                      title: const Text('Pošalji push notifikaciju gostima'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (value) => setState(() => _sendPush = value ?? false),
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
                    onPressed: _saving ? null : () => _submit(publish: false),
                    child: const Text('Sačuvaj nacrt'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.send_outlined, size: 16),
                    onPressed: _saving ? null : () => _submit(publish: true),
                    label: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Objavi'),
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
