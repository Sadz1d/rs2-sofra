import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/routes.dart';
import '../../utils/validators.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/form_message.dart';
import '../../widgets/submit_button.dart';
import 'auth_layout.dart';

/// Prvi korak reseta lozinke: unos e-maila. Server uvijek odgovara isto (ne otkriva koji su e-mailovi registrovani),
/// pa se nakon slanja uvijek prelazi na unos koda.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> with FormSubmitMixin<ForgotPasswordScreen> {
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();
    final sent = await submitForm(() => auth.forgotPassword(email));
    if (!sent || !mounted) return;
    showAppToast(context, 'Ako račun s ovim e-mailom postoji, kod je poslan.');
    await Navigator.of(context).pushNamed(AppRoutes.resetPassword, arguments: email);
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Zaboravljena lozinka',
      subtitle: 'Unesite e-mail računa. Poslat ćemo vam šestocifreni kod za novu lozinku.',
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (formError != null) ...[FormMessage.error(formError!), const SizedBox(height: AppSpacing.section)],
              AppTextField(
                label: 'E-mail',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: Validators.email,
                serverErrors: errorsFor('Email'),
              ),
              const SizedBox(height: AppSpacing.section),
              SubmitButton(label: 'Pošalji kod', submitting: submitting, onPressed: _submit),
            ],
          ),
        ),
      ],
    );
  }
}
