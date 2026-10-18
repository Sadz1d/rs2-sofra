import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/form_error_text.dart';

/// Promjena lozinke prijavljenog korisnika; zatvara se sa true kad je lozinka promijenjena. Server opoziva
/// sve sesije, pa pozivalac (ProfileDialog) nakon toga odjavljuje korisnika.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validateNewPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Nova lozinka je obavezna.';
    if (text.length < 8) return 'Lozinka mora imati najmanje 8 znakova.';
    if (!text.contains(RegExp('[A-Z]'))) return 'Lozinka mora sadržavati najmanje jedno veliko slovo.';
    if (!text.contains(RegExp('[a-z]'))) return 'Lozinka mora sadržavati najmanje jedno malo slovo.';
    if (!text.contains(RegExp('[0-9]'))) return 'Lozinka mora sadržavati najmanje jednu cifru.';
    if (text == _currentController.text) return 'Nova lozinka mora biti različita od trenutne.';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _fieldErrors = null;
    });
    final profile = context.read<ProfileProvider>();
    try {
      await profile.changePassword(currentPassword: _currentController.text, newPassword: _newController.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors == null) showAppToast(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      scrollable: true,
      title: 'Promjena lozinke',
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nakon promjene bit ćete odjavljeni sa svih uređaja i prijavljujete se novom lozinkom.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _currentController,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Trenutna lozinka *'),
                validator: (value) => (value == null || value.isEmpty) ? 'Trenutna lozinka je obavezna.' : null,
              ),
              FormErrorText(errors: _fieldErrors?['CurrentPassword']),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nova lozinka *',
                  helperText: 'Najmanje 8 znakova, veliko i malo slovo i cifra.',
                ),
                validator: _validateNewPassword,
              ),
              FormErrorText(errors: _fieldErrors?['NewPassword']),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Ponovite novu lozinku *'),
                validator: (value) => value != _newController.text ? 'Lozinke se ne poklapaju.' : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Odustani')),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Promijeni lozinku'),
        ),
      ],
    );
  }
}
