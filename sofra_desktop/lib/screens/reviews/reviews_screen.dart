import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/api_exception.dart';
import '../../models/lookup_option.dart';
import '../../models/review.dart';
import '../../providers/reviews_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import 'widgets/review_reply_dialog.dart';
import 'widgets/review_summary_panel.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  /// Ispod ove sirine bocni panel sa sazetkom se ne prikazuje (lista dobija cijelu sirinu).
  static const _summaryMinWidth = 1100.0;

  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReviewsProvider>().loadMenuItemOptions();
      context.read<ReviewsProvider>().loadSummary();
      context.read<ReviewsProvider>().loadList();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reviews = context.watch<ReviewsProvider>();

    final summary = reviews.summary;

    return Padding(
      padding: AppSpacing.screen,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final list = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilterBar(
                searchHint: 'Pretraga gosta ili komentara...',
                searchController: _searchController,
                onSearchChanged: (value) => reviews.setFilters(search: value),
                extraFilters: [
                  _MenuItemDropdown(value: reviews.menuItemId, options: reviews.menuItems),
                  _RatingDropdown(value: reviews.rating),
                  FilterChip(
                    label: const Text('Samo neodgovorene'),
                    selected: reviews.hasReply == false,
                    onSelected: (selected) =>
                        reviews.setFilters(hasReply: selected ? false : null, clearHasReply: !selected),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _Body(reviews: reviews)),
            ],
          );

          if (summary == null || constraints.maxWidth < _summaryMinWidth) return list;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: list),
              const SizedBox(width: 20),
              SizedBox(width: 300, child: ReviewSummaryPanel(summary: summary)),
            ],
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.reviews});

  final ReviewsProvider reviews;

  @override
  Widget build(BuildContext context) {
    if (reviews.listError != null) {
      return ErrorView(message: reviews.listError!, onRetry: () => reviews.loadList());
    }

    final page = reviews.page;
    if (page == null || (reviews.listLoading && page.items.isEmpty)) {
      return const LoadingView(message: 'Učitavanje recenzija...');
    }

    if (page.items.isEmpty) {
      return const EmptyView(message: 'Nema recenzija za odabrane filtere.', icon: Icons.reviews_outlined);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView.separated(
            itemCount: page.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, index) => _ReviewCard(review: page.items[index]),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Ukupno: ${page.totalCount}', style: Theme.of(context).textTheme.bodySmall),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: page.page > 1 ? () => reviews.setPage(page.page - 1) : null,
                  ),
                  Text('Stranica ${page.page} / ${page.totalPages == 0 ? 1 : page.totalPages}'),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: page.page < page.totalPages ? () => reviews.setPage(page.page + 1) : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x1A000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(child: Text(_initials(review.userName))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.userName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(formatDateTime(review.createdAt), style: Theme.of(context).textTheme.bodySmall),
                    if (review.menuItemName != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(review.menuItemName!, style: Theme.of(context).textTheme.bodySmall),
                      ),
                  ],
                ),
              ),
              _Stars(rating: review.rating),
            ],
          ),
          if (review.comment != null && review.comment!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(review.comment!),
          ],
          const SizedBox(height: 12),
          if (review.reply != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(8)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Odgovor menadžera${review.repliedByName != null ? ' · ${review.repliedByName}' : ''}${review.repliedAt != null ? ' · ${formatDateTime(review.repliedAt!)}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _reply(context, initialText: review.reply),
                      ),
                    ],
                  ),
                  Text(review.reply!),
                ],
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.reply, size: 16),
                label: const Text('Odgovori'),
                onPressed: () => _reply(context),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.danger),
              label: const Text('Obriši', style: TextStyle(color: AppColors.danger)),
              onPressed: () => _delete(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reply(BuildContext context, {String? initialText}) async {
    final text = await showReviewReplyDialog(context, initialText: initialText);
    if (text == null || !context.mounted) return;
    final reviewsProvider = context.read<ReviewsProvider>();
    try {
      await reviewsProvider.reply(review.id, text);
      if (context.mounted) showAppToast(context, 'Odgovor je sačuvan.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e is ApiException ? e.message : e.toString(), isError: true);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje recenzije',
      message: 'Obrisati recenziju gosta "${review.userName}"? Ova radnja se ne može poništiti.',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final reviewsProvider = context.read<ReviewsProvider>();
    try {
      await reviewsProvider.deleteReview(review.id);
      if (context.mounted) showAppToast(context, 'Recenzija je obrisana.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e is ApiException ? e.message : e.toString(), isError: true);
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= rating ? Icons.star : Icons.star_border, size: 18, color: Colors.amber.shade700),
      ],
    );
  }
}

class _MenuItemDropdown extends StatelessWidget {
  const _MenuItemDropdown({required this.value, required this.options});

  final int? value;
  final List<LookupOption> options;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: AppDropdown<int?>(
        value: value,
        dense: true,
        label: 'Jelo',
        options: [
          DropdownOption(null, 'Sva'),
          for (final option in options) DropdownOption(option.id, option.name),
        ],
        onChanged: (selected) => context.read<ReviewsProvider>().setFilters(menuItemId: selected, clearMenuItem: selected == null),
      ),
    );
  }
}

class _RatingDropdown extends StatelessWidget {
  const _RatingDropdown({required this.value});

  final int? value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: AppDropdown<int?>(
        value: value,
        dense: true,
        label: 'Ocjena',
        options: [
          DropdownOption(null, 'Sve'),
          for (var i = 5; i >= 1; i--) DropdownOption(i, '$i ★'),
        ],
        onChanged: (selected) => context.read<ReviewsProvider>().setFilters(rating: selected, clearRating: selected == null),
      ),
    );
  }
}
