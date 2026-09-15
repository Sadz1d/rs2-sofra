import 'package:flutter/material.dart';

Future<String?> showReviewReplyDialog(BuildContext context, {String? initialText}) async {
  final controller = TextEditingController(text: initialText ?? '');
  final formKey = GlobalKey<FormState>();

  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(initialText == null ? 'Odgovori gostu' : 'Izmijeni odgovor'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Odgovor *'),
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Odgovor je obavezan.' : null,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(dialogContext).pop(controller.text.trim());
            }
          },
          child: const Text('Sačuvaj'),
        ),
      ],
    ),
  );

  controller.dispose();
  return result;
}
