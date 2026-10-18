import 'package:flutter/material.dart';
import '../../../widgets/app_dialog.dart';

Future<String?> showReviewReplyDialog(BuildContext context, {String? initialText}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReviewReplyDialog(initialText: initialText),
  );
}

/// Kontroler zivi u State-u dijaloga: dispose-ovan odmah po zatvaranju dijaloga (dok polje jos traje
/// u animaciji zatvaranja) bacio bi "TextEditingController was used after being disposed".
class _ReviewReplyDialog extends StatefulWidget {
  const _ReviewReplyDialog({this.initialText});

  final String? initialText;

  @override
  State<_ReviewReplyDialog> createState() => _ReviewReplyDialogState();
}

class _ReviewReplyDialogState extends State<_ReviewReplyDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText ?? '');
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.initialText == null ? 'Odgovori gostu' : 'Izmijeni odgovor',
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Odgovor *'),
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Odgovor je obavezan.' : null,
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Odustani')),
        FilledButton(onPressed: _save, child: const Text('Sačuvaj')),
      ],
    );
  }
}
