import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/staff_member.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/error_view.dart';
import '../../widgets/form_error_text.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/user_avatar.dart';
import 'change_password_dialog.dart';

final _phonePattern = RegExp(r'^\+?[0-9\s\-]{6,30}$');

/// Vlastiti profil: podaci iz /api/users/me, izmjena licnih podataka i promjena slike.
/// Korisnicko ime, e-mail i uloga se ne mijenjaju ovdje.
class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key});

  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  int? _cityId;
  List<int>? _imageBytes;
  String? _imageName;
  bool _initialized = false;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final provider = context.read<ProfileProvider>();
    await provider.load();
    final profile = provider.profile;
    if (!mounted || profile == null) return;
    setState(() {
      _firstNameController.text = profile.firstName;
      _lastNameController.text = profile.lastName;
      _phoneController.text = profile.phone ?? '';
      _cityId = profile.cityId;
      _initialized = true;
    });
  }

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _imageName = file.name;
    });
  }

  Future<void> _changePassword() async {
    final auth = context.read<AuthProvider>();
    final changed = await showDialog<bool>(context: context, builder: (_) => const ChangePasswordDialog());
    if (changed != true || !mounted) return;
    Navigator.of(context).pop();
    await auth.endSessionAfterPasswordChange();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _fieldErrors = null;
    });
    final phone = _phoneController.text.trim();
    try {
      await context.read<ProfileProvider>().save(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        phone: phone.isEmpty ? null : phone,
        cityId: _cityId,
        imageBytes: _imageBytes,
        imageFileName: _imageName,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppToast(context, 'Profil je sačuvan.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors == null) {
        showAppToast(context, e.message, isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, 'Profil nije sačuvan: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final profile = provider.profile;

    return AppDialog(
      scrollable: true,
      title: 'Moj profil',
      content: SizedBox(width: 460, child: _buildBody(provider, profile)),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Odustani')),
        FilledButton(
          onPressed: (_saving || !_initialized) ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Sačuvaj'),
        ),
      ],
    );
  }

  Widget _buildBody(ProfileProvider provider, StaffMember? profile) {
    if (provider.loading && !_initialized) {
      return const SizedBox(height: 240, child: LoadingView(message: 'Učitavanje profila...'));
    }
    if (provider.error != null && !_initialized) {
      return SizedBox(
        height: 240,
        child: ErrorView(message: provider.error!, onRetry: _load),
      );
    }
    if (profile == null) {
      return const SizedBox(height: 240, child: LoadingView());
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _imageBytes != null
                  ? CircleAvatar(radius: 32, backgroundImage: MemoryImage(Uint8List.fromList(_imageBytes!)))
                  : UserAvatar(name: profile.fullName, imageUrl: profile.imageUrl, radius: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.fullName, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      [profile.roles.join(', '), if (profile.position != null) profile.position!].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_outlined, size: 16),
                label: const Text('Promijeni sliku'),
                onPressed: _pickImage,
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextFormField(
            initialValue: profile.username,
            enabled: false,
            decoration: const InputDecoration(labelText: 'Korisničko ime'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: profile.email,
            enabled: false,
            decoration: const InputDecoration(labelText: 'E-mail'),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _firstNameController,
                  decoration: const InputDecoration(labelText: 'Ime *'),
                  validator: (value) => _validateName(value, 'Ime'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _lastNameController,
                  decoration: const InputDecoration(labelText: 'Prezime *'),
                  validator: (value) => _validateName(value, 'Prezime'),
                ),
              ),
            ],
          ),
          FormErrorText(errors: _fieldErrors?['FirstName'] ?? _fieldErrors?['LastName']),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            decoration: const InputDecoration(labelText: 'Telefon', hintText: '+387 61 123 456'),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isNotEmpty && !_phonePattern.hasMatch(text)) {
                return 'Telefon mora imati 6-30 znakova: cifre, razmake i crtice, opcionalno + na početku.';
              }
              return null;
            },
          ),
          FormErrorText(errors: _fieldErrors?['Phone']),
          const SizedBox(height: 12),
          AppDropdown<int?>(
            label: 'Grad',
            value: _cityId,
            options: [
              const DropdownOption(null, 'Nije odabran'),
              for (final city in provider.cities) DropdownOption(city.id, city.name),
            ],
            onChanged: (value) => setState(() => _cityId = value),
          ),
          FormErrorText(errors: _fieldErrors?['CityId']),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.lock_outline, size: 18),
              label: const Text('Promijeni lozinku'),
              onPressed: _saving ? null : _changePassword,
            ),
          ),
        ],
      ),
    );
  }

  String? _validateName(String? value, String label) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label je obavezno.';
    if (text.length > 100) return '$label može imati najviše 100 znakova.';
    return null;
  }
}
