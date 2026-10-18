import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/validators.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/form_message.dart';
import '../../widgets/submit_button.dart';
import 'auth_layout.dart';

/// Drugi korak reseta lozinke: kod iz e-maila i nova lozinka. Nevazeci ili istekao kod server vraca kao poruku
/// bez polja - ovdje se prikazuje ispod polja za kod. Po uspjehu se vraca na prijavu s porukom.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.email});

  final String email;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> with FormSubmitMixin<ResetPasswordScreen> {
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _resending = false;

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    final done = await submitForm(
      () => auth.resetPassword(
        email: widget.email,
        code: _codeController.text.trim(),
        newPassword: _passwordController.text,
      ),
      messageField: 'Code',
    );
    if (done) navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _resend() async {
    final auth = context.read<AuthProvider>();
    setState(() => _resending = true);
    try {
      await auth.forgotPassword(widget.email);
      if (mounted) showAppToast(context, 'Ako račun s ovim e-mailom postoji, novi kod je poslan.');
    } on ApiException catch (e) {
      if (mounted) showAppToast(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Nova lozinka',
      subtitle: 'Kod je poslan na ${widget.email} i vrijedi 15 minuta.',
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (formError != null) ...[FormMessage.error(formError!), const SizedBox(height: AppSpacing.section)],
              AppTextField(
                label: 'Kod iz e-maila *',
                controller: _codeController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                autofocus: true,
                validator: Validators.resetCode,
                serverErrors: errorsFor('Code'),
              ),
              const SizedBox(height: AppSpacing.gap),
              AppTextField(
                label: 'Nova lozinka *',
                controller: _passwordController,
                obscure: true,
                helperText: Validators.passwordHint,
                validator: (value) => Validators.newPassword(value, requiredMessage: 'Nova lozinka je obavezna.'),
                serverErrors: errorsFor('NewPassword'),
              ),
              const SizedBox(height: AppSpacing.gap),
              AppTextField(
                label: 'Ponovite novu lozinku *',
                controller: _confirmController,
                obscure: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: (value) => Validators.passwordConfirmation(value, _passwordController.text),
              ),
              const SizedBox(height: AppSpacing.section),
              SubmitButton(label: 'Postavi novu lozinku', submitting: submitting, onPressed: _submit),
              TextButton(
                onPressed: (submitting || _resending) ? null : _resend,
                child: const Text('Nisam dobio kod — pošalji ponovo'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
