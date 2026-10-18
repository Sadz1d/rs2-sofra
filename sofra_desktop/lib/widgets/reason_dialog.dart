import 'package:flutter/material.dart';

import 'app_dialog.dart';
import '../theme/app_theme.dart';

/// Dijalog koji uz potvrdu trazi i obavezan tekstualni razlog (npr. otkazivanje narudzbe,
/// odbijanje rezervacije). Vraca uneseni razlog, ili null ako je korisnik odustao.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String message,
  String label = 'Razlog',
  String confirmLabel = 'Potvrdi',
  String cancelLabel = 'Odustani',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReasonDialog(
      title: title,
      message: message,
      label: label,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
}

/// Kontroler zivi u State-u dijaloga: dispose-ovan odmah po zatvaranju dijaloga (dok polje jos traje
/// u animaciji zatvaranja) bacio bi "TextEditingController was used after being disposed".
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.label,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String message;
  final String label;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.title,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: 16),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLines: 2,
              decoration: InputDecoration(labelText: widget.label),
              validator: (value) => (value == null || value.trim().isEmpty) ? 'Razlog je obavezan.' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(widget.cancelLabel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
