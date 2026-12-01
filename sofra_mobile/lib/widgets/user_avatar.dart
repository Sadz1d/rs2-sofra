import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_network_image.dart';

/// Okrugla slika korisnika; bez slike (ili dok se ne ucita) prikazuje inicijale.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.imageUrl, required this.initials, this.size = 72});

  final String? imageUrl;
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null) return _Initials(initials: initials, size: size);
    return AppNetworkImage(
      url: imageUrl,
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size),
      fallbackIcon: Icons.person_outline,
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
      child: Text(
        initials,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.primary, fontSize: size * 0.34),
      ),
    );
  }
}
