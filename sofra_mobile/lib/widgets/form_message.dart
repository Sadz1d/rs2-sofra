import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Poruka koja pripada cijeloj formi, a ne jednom polju (pogresna lozinka pri prijavi, istekla sesija, uspjesna
/// promjena lozinke). Prikazuje se unutar forme - nikad u dijalogu.
class FormMessage extends StatelessWidget {
  const FormMessage.error(this.message, {super.key}) : isError = true;

  const FormMessage.success(this.message, {super.key}) : isError = false;

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.danger : AppColors.success;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.gap),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(isError ? Icons.error_outline : Icons.check_circle_outline, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
