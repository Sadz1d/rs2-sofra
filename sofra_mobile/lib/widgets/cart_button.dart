import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../theme/app_theme.dart';
import '../utils/routes.dart';

/// Ikona korpe s brojem komada u zaglavlju; dodir otvara korpu.
class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartProvider, int>((cart) => cart.itemCount);
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.cart),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Badge(
            isLabelVisible: count > 0,
            label: Text(count > 99 ? '99+' : '$count'),
            backgroundColor: AppColors.primary,
            child: Icon(
              Icons.shopping_cart_outlined,
              semanticLabel: count > 0 ? 'Korpa, $count komada' : 'Korpa, prazna',
            ),
          ),
        ),
      ),
    );
  }
}
