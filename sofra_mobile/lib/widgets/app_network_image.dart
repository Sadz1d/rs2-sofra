import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/image_url.dart';

/// Slika sa servera: relativan put se sastavlja s baznim URL-om, a CachedNetworkImage je kesira. Dok se ucitava
/// (i kad slike nema ili ne uspije) prikazuje se neutralna povrsina s ikonom, pa raspored ostaje isti.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.fallbackIcon = Icons.restaurant,
  });

  final String? url;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveImageUrl(url);
    // Dekodiranje u velicini prikaza, ne u punoj velicini slike (liste prikazuju mnogo slika).
    // Puna sirina (double.infinity) nema konacnu velicinu za dekodiranje - tada se dekodira u izvornoj velicini.
    final cacheWidth = (width == null || !width!.isFinite)
        ? null
        : (width! * MediaQuery.devicePixelRatioOf(context)).round();

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: resolved == null
            ? _Placeholder(icon: fallbackIcon)
            : CachedNetworkImage(
                imageUrl: resolved,
                fit: BoxFit.cover,
                memCacheWidth: cacheWidth,
                fadeInDuration: const Duration(milliseconds: 150),
                placeholder: (_, _) => const _Placeholder(loading: true),
                errorWidget: (_, _, _) => _Placeholder(icon: fallbackIcon),
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.icon = Icons.restaurant, this.loading = false});

  final IconData icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.primarySoft,
      child: Center(
        child: loading
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon, color: AppColors.primary.withValues(alpha: 0.6)),
      ),
    );
  }
}
