import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/validators.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/form_message.dart';
import '../../widgets/submit_button.dart';

/// Promjena lozinke prijavljenog gosta. Server opoziva sve sesije, pa nakon uspjeha korisnik zavrsava na prijavi
/// (AuthProvider.changePassword), a korijenski ekran zatvara ovaj.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> with FormSubmitMixin<ChangePasswordScreen> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validateNewPassword(String? value) {
    final policyError = Validators.newPassword(value, requiredMessage: 'Nova lozinka je obavezna.');
    if (policyError != null) return policyError;
    return value == _currentController.text ? 'Nova lozinka mora biti različita od trenutne.' : null;
  }

  Future<void> _submit() {
    final auth = context.read<AuthProvider>();
    return submitForm(
      () => auth.changePassword(currentPassword: _currentController.text, newPassword: _newController.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Promjena lozinke')),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: AppSpacing.screen,
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Nakon promjene bit ćete odjavljeni sa svih uređaja i prijavljujete se novom lozinkom.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: AppSpacing.section),
                if (formError != null) ...[FormMessage.error(formError!), const SizedBox(height: AppSpacing.section)],
                AppTextField(
                  label: 'Trenutna lozinka *',
                  controller: _currentController,
                  obscure: true,
                  validator: (value) => Validators.required(value, 'Trenutna lozinka je obavezna.'),
                  serverErrors: errorsFor('CurrentPassword'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Nova lozinka *',
                  controller: _newController,
                  obscure: true,
                  helperText: Validators.passwordHint,
                  validator: _validateNewPassword,
                  serverErrors: errorsFor('NewPassword'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Ponovite novu lozinku *',
                  controller: _confirmController,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: (value) => Validators.passwordConfirmation(value, _newController.text),
                ),
                const SizedBox(height: AppSpacing.section),
                SubmitButton(label: 'Promijeni lozinku', submitting: submitting, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
