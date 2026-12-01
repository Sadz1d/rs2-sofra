import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/routes.dart';
import '../../utils/validators.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/form_message.dart';
import '../../widgets/submit_button.dart';
import 'auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with FormSubmitMixin<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() {
    final auth = context.read<AuthProvider>();
    return submitForm(() => auth.login(username: _usernameController.text.trim(), password: _passwordController.text));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final message = formError ?? auth.lastError;

    return AuthLayout(
      title: 'Prijava',
      subtitle: 'Prijavite se da naručujete i rezervišete stol.',
      children: [
        Form(
          key: formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (auth.lastNotice != null) ...[
                  FormMessage.success(auth.lastNotice!),
                  const SizedBox(height: AppSpacing.section),
                ],
                if (message != null) ...[FormMessage.error(message), const SizedBox(height: AppSpacing.section)],
                AppTextField(
                  label: 'Korisničko ime',
                  controller: _usernameController,
                  autofillHints: const [AutofillHints.username],
                  validator: (value) => Validators.required(value, 'Korisničko ime je obavezno.'),
                  serverErrors: errorsFor('Username'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Lozinka',
                  controller: _passwordController,
                  obscure: true,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: (value) => Validators.required(value, 'Lozinka je obavezna.'),
                  serverErrors: errorsFor('Password'),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pushNamed(AppRoutes.forgotPassword),
                    child: const Text('Zaboravljena lozinka?'),
                  ),
                ),
                const SizedBox(height: AppSpacing.gap),
                SubmitButton(label: 'Prijavi se', submitting: submitting, onPressed: _submit),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Nemate račun?'),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.register),
              child: const Text('Registrujte se'),
            ),
          ],
        ),
        Center(
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.browse),
            icon: const Icon(Icons.restaurant_menu_outlined, size: 18),
            label: const Text('Pregledaj meni bez prijave'),
          ),
        ),
      ],
    );
  }
}
