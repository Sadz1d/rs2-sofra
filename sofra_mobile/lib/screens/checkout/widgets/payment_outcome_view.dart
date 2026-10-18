import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/formatting.dart';
import '../../../widgets/form_message.dart';

/// Ekrani ishoda placanja: obrada, gotovina, kartica nije prosla, potvrda kasni, otkazano. Svaki jasno kaze gostu sta
/// se desilo sa narudzbom i sta moze dalje - nikad slijepa ulica.
class PaymentOutcomeView extends StatelessWidget {
  const PaymentOutcomeView._({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.progress = false,
    this.error,
    this.actions = const [],
  });

  /// Placanje je u obradi (ceka se potvrda servera); nema dugmadi, a ekran se ne moze zatvoriti.
  const PaymentOutcomeView.processing({
    String title = 'Obrada plaćanja',
    String message = 'Čekamo potvrdu banke. Ne zatvarajte aplikaciju.',
  }) : this._(icon: Icons.hourglass_top, color: AppColors.primary, title: title, message: message, progress: true);

  factory PaymentOutcomeView.cash({
    required double total,
    required String orderNumber,
    required bool dineIn,
    required VoidCallback onTrack,
  }) {
    final where = dineIn ? 'Konobar će naplatiti za stolom.' : 'Naplata je pri preuzimanju narudžbe.';
    return PaymentOutcomeView._(
      icon: Icons.check_circle_outline,
      color: AppColors.success,
      title: 'Narudžba je poslana',
      message:
          'Narudžba $orderNumber je stigla u restoran. Iznos od ${formatMoney(total)} plaćate gotovinom osoblju. $where',
      actions: [FilledButton(onPressed: onTrack, child: const Text('Prati narudžbu'))],
    );
  }

  factory PaymentOutcomeView.cardProblem({
    required String orderNumber,
    required String problem,
    required String? error,
    required VoidCallback onRetry,
    required VoidCallback onCash,
    required VoidCallback? onCancelOrder,
    required VoidCallback onTrack,
  }) {
    return PaymentOutcomeView._(
      icon: Icons.error_outline,
      color: AppColors.danger,
      title: 'Plaćanje nije dovršeno',
      message: '$problem\nNarudžba $orderNumber je kreirana, ali još nije plaćena. Izaberite kako dalje.',
      error: error,
      actions: [
        FilledButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
        OutlinedButton(onPressed: onCash, child: const Text('Plati gotovinom')),
        if (onCancelOrder != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: onCancelOrder,
            child: const Text('Otkaži narudžbu'),
          ),
        TextButton(onPressed: onTrack, child: const Text('Prati narudžbu')),
      ],
    );
  }

  factory PaymentOutcomeView.delayed({required VoidCallback onCheckAgain, required VoidCallback onTrack}) {
    return PaymentOutcomeView._(
      icon: Icons.schedule,
      color: AppColors.primary,
      title: 'Potvrda plaćanja još nije stigla',
      message: 'Ako je iznos skinut sa kartice, potvrda će se uskoro pojaviti na ekranu praćenja narudžbe. Nemojte plaćati ponovo.',
      actions: [
        FilledButton(onPressed: onCheckAgain, child: const Text('Provjeri ponovo')),
        OutlinedButton(onPressed: onTrack, child: const Text('Prati narudžbu')),
      ],
    );
  }

  factory PaymentOutcomeView.cancelled({required String orderNumber, required VoidCallback onDone}) {
    return PaymentOutcomeView._(
      icon: Icons.cancel_outlined,
      color: AppColors.muted,
      title: 'Narudžba je otkazana',
      message: 'Narudžba $orderNumber je otkazana i neće se pripremati. Ništa vam nije naplaćeno.',
      actions: [FilledButton(onPressed: onDone, child: const Text('Nazad na početnu'))],
    );
  }

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final bool progress;
  final String? error;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.screen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(icon, size: 56, color: color),
            const SizedBox(height: AppSpacing.section),
            Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.gap),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
              textAlign: TextAlign.center,
            ),
            if (progress) ...[
              const SizedBox(height: AppSpacing.section),
              const Center(child: CircularProgressIndicator()),
            ],
            if (error != null) ...[const SizedBox(height: AppSpacing.section), FormMessage.error(error!)],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.section + 4),
              for (final action in actions) ...[action, const SizedBox(height: AppSpacing.gap)],
            ],
          ],
        ),
      ),
    );
  }
}
