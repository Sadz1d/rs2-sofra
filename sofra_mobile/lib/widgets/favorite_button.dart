import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/menu_item.dart';
import '../providers/favorites_provider.dart';
import '../theme/app_theme.dart';
import 'app_toast.dart';

/// Srce za omiljena jela u bijelom krugu, za postavljanje preko slike jela. Odziv je trenutan (stanje vodi
/// [FavoritesProvider]); ako server odbije promjenu, srce se vraca i gost dobije poruku.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.item, this.size = 48});

  final MenuItem item;
  final double size;

  Future<void> _toggle(BuildContext context) async {
    final error = await context.read<FavoritesProvider>().toggle(item);
    if (error != null && context.mounted) showAppToast(context, error, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    final isFavorite = context.select<FavoritesProvider, bool>((favorites) => favorites.isFavorite(item));

    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: isFavorite ? 'Ukloni iz omiljenih' : 'Dodaj u omiljena',
        iconSize: size * 0.5,
        // shrinkWrap: bez njega IconButton sam prosiri povrsinu na 48 dp, pa bi i mali krug na kartici bio velik.
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          fixedSize: Size.square(size),
          minimumSize: Size.square(size),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border, color: AppColors.primary),
        onPressed: () => _toggle(context),
      ),
    );
  }
}
