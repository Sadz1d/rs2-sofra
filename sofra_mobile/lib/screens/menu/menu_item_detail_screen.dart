import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/interaction_type.dart';
import '../../models/menu_item.dart';
import '../../models/review.dart';
import '../../providers/cart_provider.dart';
import '../../services/interaction_service.dart';
import '../../services/review_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/paged_list_controller.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/favorite_button.dart';
import '../../widgets/paged_list_view.dart';
import '../../widgets/quantity_stepper.dart';
import '../../widgets/rating_badge.dart';
import '../../widgets/tag_pill.dart';
import 'widgets/review_tile.dart';

/// Detalji jela: slika, cijena, ocjena, oznake i alergeni, opis i recenzije (s odgovorima menadzera) koje se
/// ucitavaju stranicu po stranicu. Jelo stize s liste, pa se prikazuje odmah; recenzije se dohvacaju zasebno.
class MenuItemDetailScreen extends StatefulWidget {
  const MenuItemDetailScreen({super.key, required this.item});

  final MenuItem item;

  @override
  State<MenuItemDetailScreen> createState() => _MenuItemDetailScreenState();
}

class _MenuItemDetailScreenState extends State<MenuItemDetailScreen> {
  late final PagedListController<Review> _reviews = PagedListController<Review>(
    fetch: (page, size) => context.read<ReviewService>().forMenuItem(widget.item.id, page, size),
    pageSize: 10,
  )..refresh();

  final _note = TextEditingController();
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    // Otvoren detalj jela je signal za preporuke; belezi se jednom po otvaranju ekrana.
    context.read<InteractionService>().record(InteractionType.view, menuItemId: widget.item.id);
  }

  @override
  void dispose() {
    _reviews.dispose();
    _note.dispose();
    super.dispose();
  }

  void _addToCart() {
    final item = widget.item;
    // Stavka je u korpi odmah, a rekapitulaciju iznosa servis trazi u pozadini - ekran ne ceka na nju.
    unawaited(context.read<CartProvider>().add(item, quantity: _quantity, note: _note.text));
    setState(() {
      _quantity = 1;
      _note.clear();
    });
    showAppToast(context, '${item.name} je dodano u korpu.');
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Scaffold(
      body: PagedListView<Review>(
        controller: _reviews,
        header: _Header(item: item, note: _note),
        itemBuilder: (context, review, _) => ReviewTile(review: review),
        emptyMessage: 'Za ovo jelo još nema recenzija.',
        emptyIcon: Icons.rate_review_outlined,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenInset),
      ),
      bottomNavigationBar: _AddToCartBar(
        available: item.isAvailable,
        quantity: _quantity,
        onDecrease: _quantity > 1 ? () => setState(() => _quantity--) : null,
        onIncrease: _quantity < CartProvider.maxQuantity ? () => setState(() => _quantity++) : null,
        onAdd: _addToCart,
      ),
    );
  }
}

/// Donja traka detalja: kolicina i "Dodaj u korpu". Za nedostupno jelo dugme je onemoguceno, a razlog pise uz njega.
class _AddToCartBar extends StatelessWidget {
  const _AddToCartBar({
    required this.available,
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
    required this.onAdd,
  });

  final bool available;
  final int quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.section),
          child: available
              ? Row(
                  children: [
                    QuantityStepper(quantity: quantity, onDecrease: onDecrease, onIncrease: onIncrease),
                    const SizedBox(width: AppSpacing.gap),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onAdd,
                        icon: const Icon(Icons.add_shopping_cart),
                        label: const Text('Dodaj u korpu'),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    const Icon(Icons.block, color: AppColors.muted),
                    const SizedBox(width: AppSpacing.gap),
                    Expanded(
                      child: Text(
                        'Ovo jelo trenutno nije dostupno za narudžbu.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.item, required this.note});

  final MenuItem item;

  /// Napomena za jelo koju gost upisuje prije dodavanja u korpu.
  final TextEditingController note;

  static const _imageHeight = 260.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = item.description;
    final reviewCount = item.reviewCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            AppNetworkImage(url: item.imageUrl, width: double.infinity, height: _imageHeight),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: AppSpacing.section,
              child: Material(
                color: AppColors.surface,
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Nazad',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              right: AppSpacing.section,
              child: FavoriteButton(item: item),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenInset, AppSpacing.section, AppSpacing.screenInset, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(item.name, style: theme.textTheme.titleLarge)),
                  const SizedBox(width: AppSpacing.gap),
                  Text(
                    formatMoney(item.price),
                    style: theme.textTheme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _RatingLine(item: item),
              const SizedBox(height: AppSpacing.gap),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TagPill(item.menuCategoryName, icon: Icons.restaurant_menu),
                  if (item.servingPeriods.isNotEmpty)
                    TagPill(item.servingPeriods.map((p) => p.label).join(' · '), icon: Icons.schedule),
                  if (!item.isAvailable) const TagPill('Trenutno nedostupno', highlighted: true),
                  for (final tag in item.dietaryTags) TagPill(tag.name, icon: Icons.eco_outlined),
                  for (final allergen in item.allergens)
                    TagPill('Sadrži: ${allergen.name}', highlighted: true, icon: Icons.warning_amber_rounded),
                ],
              ),
              if (description != null && description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.section),
                Text(description, style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.muted)),
              ],
              if (item.isAvailable) ...[
                const SizedBox(height: AppSpacing.section),
                TextField(
                  controller: note,
                  maxLength: CartProvider.maxItemNoteLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Napomena za ovo jelo (opcionalno)',
                    prefixIcon: Icon(Icons.chat_bubble_outline),
                    counterText: '',
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.section + 4),
              Text(
                reviewCount == 0 ? 'Recenzije' : 'Recenzije ($reviewCount)',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.gap),
            ],
          ),
        ),
      ],
    );
  }
}

class _RatingLine extends StatelessWidget {
  const _RatingLine({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rating = item.avgRating;
    if (rating == null) {
      return Text('Još nema recenzija', style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted));
    }

    final count = item.reviewCount;
    final countLabel = '$count ${pluralize(count, one: 'recenzija', few: 'recenzije', many: 'recenzija')}';
    return Row(
      children: [
        StarRow(rating: rating),
        const SizedBox(width: 8),
        Text(formatRating(rating), style: theme.textTheme.titleSmall),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '($countLabel)',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
