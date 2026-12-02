import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/order_detail.dart';
import '../../models/review.dart';
import '../../providers/order_detail_provider.dart';
import '../../services/order_service.dart';
import '../../services/review_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/form_error_text.dart';
import '../../widgets/state_views.dart';
import '../../widgets/star_rating_input.dart';
import '../../widgets/submit_button.dart';

/// Ocjenjivanje jela iz zavrsene narudzbe (m11): zvjezdice 1-5 po jelu uz opcioni komentar. Svako jelo iz narudzbe
/// moze se ocijeniti jednom - vec ocijenjena jela se prikazuju zakljucana. Zatvara se s `true` kad je nesto sacuvano.
class OrderReviewScreen extends StatelessWidget {
  const OrderReviewScreen({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => OrderDetailProvider(
        orderId: orderId,
        orders: context.read<OrderService>(),
        reviews: context.read<ReviewService>(),
      )..load(),
      child: const _ReviewView(),
    );
  }
}

class _ReviewView extends StatefulWidget {
  const _ReviewView();

  @override
  State<_ReviewView> createState() => _ReviewViewState();
}

class _ReviewViewState extends State<_ReviewView> {
  static const _maxCommentLength = 1000;

  final Map<int, int> _ratings = {};
  final Map<int, TextEditingController> _comments = {};
  final Map<int, String> _errors = {};
  bool _submitting = false;

  TextEditingController _commentFor(int menuItemId) => _comments.putIfAbsent(menuItemId, TextEditingController.new);

  @override
  void dispose() {
    for (final controller in _comments.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(OrderDetailProvider detail) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Poslati ocjene?',
      message: 'Poslane ocjene se kasnije ne mogu mijenjati u aplikaciji.',
      confirmLabel: 'Pošalji ocjene',
    );
    if (!confirmed || !mounted) return;

    final reviews = context.read<ReviewService>();
    setState(() {
      _submitting = true;
      _errors.clear();
    });

    var saved = 0;
    for (final entry in _ratings.entries.where((e) => e.value > 0).toList()) {
      final menuItemId = entry.key;
      try {
        await reviews.create(
          orderId: detail.orderId,
          menuItemId: menuItemId,
          rating: entry.value,
          comment: _commentFor(menuItemId).text.trim(),
        );
        saved++;
        _ratings.remove(menuItemId);
      } on ApiException catch (e) {
        final fieldMessages = [...?e.errorsFor('Comment'), ...?e.errorsFor('Rating')];
        _errors[menuItemId] = fieldMessages.isEmpty ? e.message : fieldMessages.join(' ');
      }
    }

    await detail.load(silent: true);
    if (!mounted) return;
    setState(() => _submitting = false);

    if (_errors.isEmpty) {
      showAppToast(context, saved == 1 ? 'Ocjena je sačuvana. Hvala!' : 'Ocjene su sačuvane. Hvala!');
      Navigator.of(context).pop(true);
    } else if (saved > 0) {
      showAppToast(context, 'Dio ocjena je sačuvan. Provjerite jela označena greškom.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<OrderDetailProvider>();
    final order = detail.order;

    return Scaffold(
      appBar: AppBar(title: const Text('Ocijenite narudžbu')),
      body: SafeArea(
        child: switch ((order, detail.loading, detail.error)) {
          (null, true, _) => const LoadingView(),
          (null, _, final error?) => ErrorView(message: error, onRetry: detail.load),
          (null, _, _) => const LoadingView(),
          (final order?, _, _) => _body(context, detail, order),
        },
      ),
    );
  }

  Widget _body(BuildContext context, OrderDetailProvider detail, OrderDetail order) {
    final theme = Theme.of(context);
    final blocker = detail.reviewBlocker;
    final pending = _ratings.values.where((rating) => rating > 0).length;

    // Jedno jelo se ocjenjuje jednom po narudzbi, bez obzira na kolicinu - prikazuje se jednom.
    final dishes = <int, String>{for (final line in order.items) line.menuItemId: line.name};

    final submitBlocker = blocker ?? (pending == 0 ? 'Odaberite ocjenu za bar jedno jelo.' : null);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline, color: AppColors.success),
                  title: Text('${order.number} · ${order.status.label}'),
                  subtitle: Text('${formatDateTime(order.createdAt)} · ${order.type.label}'),
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              Text('Kako su vam se svidjela jela?', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.gap),
              for (final entry in dishes.entries) ...[
                _DishCard(
                  name: entry.value,
                  existing: detail.reviewFor(entry.key),
                  rating: _ratings[entry.key] ?? 0,
                  commentController: _commentFor(entry.key),
                  maxCommentLength: _maxCommentLength,
                  enabled: blocker == null && !_submitting,
                  error: _errors[entry.key],
                  onRating: (value) => setState(() {
                    _ratings[entry.key] = value;
                    _errors.remove(entry.key);
                  }),
                ),
                const SizedBox(height: AppSpacing.gap),
              ],
              if (blocker != null)
                Text(blocker, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted))
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Ocjene možete ostaviti samo za završene narudžbe, jednom po jelu. '
                        'Ocjene ulaze u prosjek jela i u sistem preporuka.',
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.gap, AppSpacing.screenInset, AppSpacing.gap),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (submitBlocker != null) ...[
                Text(submitBlocker, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 6),
              ],
              SubmitButton(
                label: 'Pošalji ocjene',
                submitting: _submitting,
                onPressed: submitBlocker == null ? () => _submit(detail) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({
    required this.name,
    required this.existing,
    required this.rating,
    required this.commentController,
    required this.maxCommentLength,
    required this.enabled,
    required this.error,
    required this.onRating,
  });

  final String name;
  final Review? existing;
  final int rating;
  final TextEditingController commentController;
  final int maxCommentLength;
  final bool enabled;
  final String? error;
  final ValueChanged<int> onRating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final review = existing;
    final locked = review != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
                StarRatingInput(value: review?.rating ?? rating, onChanged: enabled && !locked ? onRating : null),
              ],
            ),
            if (locked) ...[
              const SizedBox(height: 4),
              Text('Već ocijenjeno', style: theme.textTheme.bodySmall?.copyWith(color: AppColors.success)),
              if (review.comment != null) Text(review.comment!),
            ] else if (rating > 0) ...[
              const SizedBox(height: AppSpacing.gap),
              TextField(
                controller: commentController,
                enabled: enabled,
                maxLength: maxCommentLength,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Komentar (opcionalno)'),
              ),
            ],
            FormErrorText(errors: error == null ? null : [error!]),
          ],
        ),
      ),
    );
  }
}
