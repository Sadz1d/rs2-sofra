import 'package:flutter/material.dart';

/// Glavno dugme forme: pri slanju je onemogucen i prikazuje indikator, da se zahtjev ne posalje dvaput.
class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.submitting, required this.onPressed});

  final String label;
  final bool submitting;
  /// Null onemogucava dugme (npr. dok forma nije potpuna).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: submitting ? null : onPressed,
      child: submitting
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label),
    );
  }
}
