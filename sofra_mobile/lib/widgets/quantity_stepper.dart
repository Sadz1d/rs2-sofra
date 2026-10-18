import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Kolicina s dugmadima − i +. Kad je [onDecrease] null (npr. na minimumu) dugme je onemoguceno. Uz
/// [removesAtOne] "−" na kolicini 1 postaje "ukloni" (korpa), pa je jasno da to brise stavku.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
    this.removesAtOne = false,
  });

  final int quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final bool removesAtOne;

  @override
  Widget build(BuildContext context) {
    final removing = removesAtOne && quantity <= 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(removing ? Icons.delete_outline : Icons.remove),
            tooltip: removing ? 'Ukloni iz korpe' : 'Smanji količinu',
            visualDensity: VisualDensity.compact,
            onPressed: onDecrease,
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Povećaj količinu',
            visualDensity: VisualDensity.compact,
            onPressed: onIncrease,
          ),
        ],
      ),
    );
  }
}
