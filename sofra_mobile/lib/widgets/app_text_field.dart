import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'form_error_text.dart';

/// Tekstualno polje forme: klijentska validacija ide kroz [validator], a greske sa servera ([serverErrors],
/// npr. `ApiException.errorsFor('Email')`) prikazuju se ispod polja. [obscure] daje polje lozinke s prikazom/skrivanjem.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.serverErrors,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.autofillHints,
    this.helperText,
    this.inputFormatters,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final List<String>? serverErrors;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final String? helperText;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final bool enabled;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  /// Tekst u polju u trenutku kad je server vratio gresku: cim se tekst promijeni, greska vise ne vazi i nestaje.
  late String? _errorForText = widget.serverErrors == null ? null : widget.controller.text;

  @override
  void didUpdateWidget(covariant AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.serverErrors, widget.serverErrors)) {
      _errorForText = widget.serverErrors == null ? null : widget.controller.text;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: _hidden,
          autofocus: widget.autofocus,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onSubmitted,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          maxLength: widget.maxLength,
          textCapitalization: widget.textCapitalization,
          validator: widget.validator,
          decoration: InputDecoration(
            labelText: widget.label,
            helperText: widget.helperText,
            counterText: '',
            suffixIcon: widget.obscure
                // Izvan fokus-traversala: tipka "Dalje" sa polja lozinke ide na sljedece polje, ne na ikonu oka.
                ? ExcludeFocus(
                    child: IconButton(
                      icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      tooltip: _hidden ? 'Prikaži lozinku' : 'Sakrij lozinku',
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  )
                : null,
          ),
        ),
        ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) =>
              FormErrorText(errors: widget.controller.text == _errorForText ? widget.serverErrors : null),
        ),
      ],
    );
  }
}
