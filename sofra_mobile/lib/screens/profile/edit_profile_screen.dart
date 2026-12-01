import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/city.dart';
import '../../models/user_profile.dart';
import '../../services/profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../utils/validators.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/form_error_text.dart';
import '../../widgets/form_message.dart';
import '../../widgets/state_views.dart';
import '../../widgets/submit_button.dart';

/// Izmjena podataka profila: ime, prezime, telefon i grad (iz sifarnika). Ne trazi lozinku. Zatvara se s azuriranim
/// [UserProfile]-om kad je sacuvano.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> with FormSubmitMixin<EditProfileScreen> {
  late final ProfileService _service = context.read<ProfileService>();
  late final _firstName = TextEditingController(text: widget.profile.firstName);
  late final _lastName = TextEditingController(text: widget.profile.lastName);
  late final _phone = TextEditingController(text: widget.profile.phone ?? '');

  late int? _cityId = widget.profile.cityId;
  List<City>? _cities;
  String? _citiesError;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    setState(() => _citiesError = null);
    try {
      final cities = await _service.cities();
      if (!mounted) return;
      setState(() {
        _cities = cities;
        // Grad koji vise nije u sifarniku se ne moze ostati odabran.
        if (cities.every((city) => city.id != _cityId)) _cityId = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _citiesError = e.message);
    }
  }

  Future<void> _save() async {
    UserProfile? saved;
    final ok = await submitForm(() async {
      saved = await _service.update(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        cityId: _cityId,
      );
    });
    if (ok && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Uredi profil')),
      body: SafeArea(
        child: Form(
          key: formKey,
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              AppTextField(
                label: 'Ime',
                controller: _firstName,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                validator: (value) => Validators.name(value, 'Ime'),
                serverErrors: errorsFor('FirstName'),
              ),
              const SizedBox(height: AppSpacing.gap),
              AppTextField(
                label: 'Prezime',
                controller: _lastName,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                validator: (value) => Validators.name(value, 'Prezime'),
                serverErrors: errorsFor('LastName'),
              ),
              const SizedBox(height: AppSpacing.gap),
              AppTextField(
                label: 'Telefon (opcionalno)',
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]'))],
                maxLength: 30,
                helperText: 'Npr. +387 61 123 456',
                validator: Validators.optionalPhone,
                serverErrors: errorsFor('Phone'),
              ),
              const SizedBox(height: AppSpacing.gap),
              _cityField(),
              if (formError != null) ...[const SizedBox(height: AppSpacing.gap), FormMessage.error(formError!)],
              const SizedBox(height: AppSpacing.section),
              SubmitButton(label: 'Sačuvaj promjene', submitting: submitting, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cityField() {
    final cities = _cities;
    if (_citiesError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FormMessage.error(_citiesError!),
          TextButton.icon(onPressed: _loadCities, icon: const Icon(Icons.refresh), label: const Text('Pokušaj ponovo')),
        ],
      );
    }
    if (cities == null) return const SizedBox(height: 56, child: LoadingView());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDropdown<int?>(
          label: 'Grad',
          value: _cityId,
          options: [
            const DropdownOption<int?>(null, 'Nije odabran'),
            for (final city in cities) DropdownOption<int?>(city.id, '${city.name} (${city.countryName})'),
          ],
          onChanged: (value) => setState(() => _cityId = value),
        ),
        FormErrorText(errors: errorsFor('CityId')),
      ],
    );
  }
}
