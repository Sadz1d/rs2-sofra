import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../constants/roles.dart';
import '../../../models/api_exception.dart';
import '../../../models/staff_member.dart';
import '../../../providers/staff_provider.dart';
import '../../../utils/image_url.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/form_error_text.dart';

const List<String> _staffRoles = [Roles.admin, Roles.konobar, Roles.kuhar];

class StaffFormDialog extends StatefulWidget {
  const StaffFormDialog({super.key, this.existing});

  final StaffMember? existing;

  @override
  State<StaffFormDialog> createState() => _StaffFormDialogState();
}

class _StaffFormDialogState extends State<StaffFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _positionController;
  int? _cityId;
  late String _role;
  late bool _isActive;
  List<int>? _pickedImageBytes;
  String? _pickedImageName;
  bool _saving = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _usernameController = TextEditingController(text: existing?.username ?? '');
    _emailController = TextEditingController(text: existing?.email ?? '');
    _passwordController = TextEditingController();
    _firstNameController = TextEditingController(text: existing?.firstName ?? '');
    _lastNameController = TextEditingController(text: existing?.lastName ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _positionController = TextEditingController(text: existing?.position ?? '');
    _cityId = existing?.cityId;
    _role = existing?.role.isNotEmpty == true ? existing!.role : Roles.konobar;
    _isActive = existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedImageBytes = bytes;
      _pickedImageName = file.name;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _fieldErrors = null;
    });

    final staffProvider = context.read<StaffProvider>();
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final phone = _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim();
    final position = _positionController.text.trim();

    try {
      final int id;
      if (widget.existing != null) {
        id = widget.existing!.id;
        await staffProvider.updateStaff(
          id,
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          cityId: _cityId,
          role: _role,
          isActive: _isActive,
          position: position,
        );
      } else {
        id = await staffProvider.createStaff(
          username: _usernameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          cityId: _cityId,
          role: _role,
          position: position,
        );
      }

      if (_pickedImageBytes != null) {
        await staffProvider.uploadImage(id, _pickedImageBytes!, _pickedImageName!);
      }

      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, widget.existing != null ? 'Zaposlenik $firstName $lastName je sačuvan.' : 'Zaposlenik $firstName $lastName je kreiran.');
      }
    } on ApiException catch (e) {
      setState(() {
        _fieldErrors = e.fieldErrors;
        _saving = false;
      });
      if (e.fieldErrors == null && mounted) {
        showAppToast(context, e.message, isError: true);
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staffProvider = context.watch<StaffProvider>();
    final isEdit = widget.existing != null;
    final resolvedUrl = resolveImageUrl(widget.existing?.imageUrl);

    return AlertDialog(
      title: Text(isEdit ? 'Uredi zaposlenika' : 'Novi zaposlenik'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF0EBE3),
                        image: _pickedImageBytes != null
                            ? DecorationImage(image: MemoryImage(Uint8List.fromList(_pickedImageBytes!)), fit: BoxFit.cover)
                            : resolvedUrl != null
                                ? DecorationImage(image: CachedNetworkImageProvider(resolvedUrl), fit: BoxFit.cover)
                                : null,
                      ),
                      child: (_pickedImageBytes == null && resolvedUrl == null)
                          ? const Icon(Icons.person_outline, color: Colors.black26)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.upload_outlined, size: 16),
                      label: const Text('Promijeni sliku'),
                      onPressed: _pickImage,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!isEdit) ...[
                  TextFormField(
                    controller: _usernameController,
                    decoration: const InputDecoration(labelText: 'Korisničko ime *'),
                    validator: (value) => (value == null || value.trim().isEmpty) ? 'Korisničko ime je obavezno.' : null,
                  ),
                  FormErrorText(errors: _fieldErrors?['Username']),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    decoration: const InputDecoration(labelText: 'E-mail *'),
                    validator: (value) => (value == null || value.trim().isEmpty) ? 'E-mail je obavezan.' : null,
                  ),
                  FormErrorText(errors: _fieldErrors?['Email']),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    decoration: const InputDecoration(labelText: 'Lozinka *'),
                    obscureText: true,
                    validator: (value) => (value == null || value.length < 8) ? 'Lozinka mora imati najmanje 8 znakova.' : null,
                  ),
                  FormErrorText(errors: _fieldErrors?['Password']),
                  const SizedBox(height: 12),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _firstNameController,
                        decoration: const InputDecoration(labelText: 'Ime *'),
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'Ime je obavezno.' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lastNameController,
                        decoration: const InputDecoration(labelText: 'Prezime *'),
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'Prezime je obavezno.' : null,
                      ),
                    ),
                  ],
                ),
                FormErrorText(errors: _fieldErrors?['FirstName'] ?? _fieldErrors?['LastName']),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'Telefon'),
                ),
                FormErrorText(errors: _fieldErrors?['Phone']),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: _cityId,
                  decoration: const InputDecoration(labelText: 'Grad'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Nije odabran')),
                    for (final city in staffProvider.cities) DropdownMenuItem(value: city.id, child: Text(city.name)),
                  ],
                  onChanged: (value) => setState(() => _cityId = value),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _role,
                        decoration: const InputDecoration(labelText: 'Uloga *'),
                        items: [for (final role in _staffRoles) DropdownMenuItem(value: role, child: Text(role))],
                        onChanged: (value) => setState(() => _role = value!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _positionController,
                        decoration: const InputDecoration(labelText: 'Pozicija *'),
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'Pozicija je obavezna.' : null,
                      ),
                    ),
                  ],
                ),
                FormErrorText(errors: _fieldErrors?['Role'] ?? _fieldErrors?['Position']),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    value: _isActive,
                    title: const Text('Aktivan'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(isEdit ? 'Sačuvaj' : 'Kreiraj'),
        ),
      ],
    );
  }
}
