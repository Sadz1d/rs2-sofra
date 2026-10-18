import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/validators.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/form_message.dart';
import '../../widgets/submit_button.dart';
import 'auth_layout.dart';

/// Registracija gosta. Uloga se ne salje - server svakog novog korisnika upisuje kao Gost. Po uspjehu je korisnik
/// odmah prijavljen i korijenski ekran prelazi na glavnu navigaciju.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with FormSubmitMixin<RegisterScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() {
    final auth = context.read<AuthProvider>();
    return submitForm(
      () => auth.register(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        phone: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: 'Registracija',
      subtitle: 'Napravite račun gosta. Polja označena zvjezdicom su obavezna.',
      children: [
        Form(
          key: formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (formError != null) ...[FormMessage.error(formError!), const SizedBox(height: AppSpacing.section)],
                AppTextField(
                  label: 'Ime *',
                  controller: _firstNameController,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.givenName],
                  validator: (value) => Validators.name(value, 'Ime'),
                  serverErrors: errorsFor('FirstName'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Prezime *',
                  controller: _lastNameController,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.familyName],
                  validator: (value) => Validators.name(value, 'Prezime'),
                  serverErrors: errorsFor('LastName'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Korisničko ime *',
                  controller: _usernameController,
                  autofillHints: const [AutofillHints.newUsername],
                  validator: Validators.username,
                  serverErrors: errorsFor('Username'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'E-mail *',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: Validators.email,
                  serverErrors: errorsFor('Email'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Telefon',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: Validators.optionalPhone,
                  serverErrors: errorsFor('Phone'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Lozinka *',
                  controller: _passwordController,
                  obscure: true,
                  helperText: Validators.passwordHint,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: Validators.newPassword,
                  serverErrors: errorsFor('Password'),
                ),
                const SizedBox(height: AppSpacing.gap),
                AppTextField(
                  label: 'Ponovite lozinku *',
                  controller: _confirmController,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: (value) => Validators.passwordConfirmation(value, _passwordController.text),
                ),
                const SizedBox(height: AppSpacing.section),
                SubmitButton(label: 'Registruj se', submitting: submitting, onPressed: _submit),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
