import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/table_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/form_submit_mixin.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/form_message.dart';
import '../../widgets/qr_scanner_view.dart';
import '../../widgets/submit_button.dart';

/// Odabir stola za narudzbu "za stolom": skeniranje QR koda sa stola ili rucni unos koda. Kod se uvijek provjerava
/// kod servera, a rezultat (pronadjen [DiningTable]) vraca se pozivaocu. Rucni unos je i zamjena kad kamera nije
/// dostupna (dozvola odbijena, uredjaj bez kamere).
class SelectTableScreen extends StatefulWidget {
  const SelectTableScreen({super.key, this.scannerBuilder = _defaultScanner});

  /// Pregled kamere; zamjenjiv da se ekran moze testirati bez kamere.
  final Widget Function(BuildContext context, ValueChanged<String> onCode) scannerBuilder;

  static Widget _defaultScanner(BuildContext context, ValueChanged<String> onCode) => QrScannerView(onCode: onCode);

  @override
  State<SelectTableScreen> createState() => _SelectTableScreenState();
}

class _SelectTableScreenState extends State<SelectTableScreen> with FormSubmitMixin<SelectTableScreen> {
  static const _codeField = 'code';

  final _code = TextEditingController();

  /// Kod koji je server vec odbio: kamera ga nastavlja "vidjeti", ali ga ne treba iznova slati dok gost ne
  /// pokaze drugi.
  String? _rejectedScan;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _lookUp() async {
    final code = _code.text.trim();
    final found = await submitForm(() async {
      final table = await context.read<TableService>().byCode(code);
      if (mounted) Navigator.of(context).pop(table);
    }, messageField: _codeField);
    if (!found) _rejectedScan = code;
  }

  void _onScanned(String code) {
    if (submitting || code == _rejectedScan) return;
    _code.text = code;
    _lookUp();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Odaberite sto')),
      body: ListView(
        padding: AppSpacing.screen,
        children: [
          Text(
            'Skenirajte QR kod na stolu ili unesite kod koji piše uz njega.',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.section),
          widget.scannerBuilder(context, _onScanned),
          const SizedBox(height: AppSpacing.section),
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'Kod stola',
                  controller: _code,
                  helperText: 'Npr. QR-TERASA-10',
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  maxLength: 50,
                  enabled: !submitting,
                  serverErrors: errorsFor(_codeField),
                  validator: (value) => (value == null || value.trim().isEmpty) ? 'Unesite kod stola.' : null,
                  onSubmitted: (_) => _lookUp(),
                ),
                if (formError != null) FormMessage.error(formError!),
                const SizedBox(height: AppSpacing.gap),
                SubmitButton(label: 'Potvrdi sto', submitting: submitting, onPressed: _lookUp),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
