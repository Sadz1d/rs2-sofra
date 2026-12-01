import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/recommendation.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/menu_shortcut.dart';
import '../../services/interaction_service.dart';
import '../../services/menu_service.dart';
import '../../services/news_service.dart';
import '../../services/order_service.dart';
import '../../services/promotion_service.dart';
import '../../services/recommendation_service.dart';
import '../../services/signalr_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/routes.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/section_header.dart';
import '../../widgets/state_views.dart';
import '../menu/widgets/category_chips.dart';
import 'widgets/active_order_card.dart';
import '../news/news_card.dart';
import 'widgets/promotion_banner.dart';
import 'widgets/popular_tile.dart';
import 'widgets/recommended_card.dart';

/// Tab "Pocetna": narudzba u toku, promocije koje trenutno vaze, preporuceno za gosta, popularno ove sedmice i
/// obavijesti restorana. Sekcije se ucitavaju zasebno, a povlacenjem se osvjezavaju sve.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => HomeProvider(
        menu: context.read<MenuService>(),
        recommendations: context.read<RecommendationService>(),
        interactions: context.read<InteractionService>(),
        promotions: context.read<PromotionService>(),
        news: context.read<NewsService>(),
        orders: context.read<OrderService>(),
        signalR: context.read<SignalRService>(),
      )..loadAll(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  static const _horizontalListHeight = 232.0;
  static const _promotionHeight = 150.0;

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeProvider>();
    final theme = Theme.of(context);
    final name = context.select<AuthProvider, String>((a) => a.currentUser?.fullName ?? '');
    const sidePadding = EdgeInsets.symmetric(horizontal: AppSpacing.screenInset);

    return RefreshIndicator(
      onRefresh: home.loadAll,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
        children: [
          Padding(
            padding: sidePadding,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Dobro došli,', style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
                      Text(name, style: theme.textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const CartButton(),
                const SizedBox(width: 8),
                const NotificationBell(),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.section),
          Padding(
            padding: sidePadding,
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Pretraži jela', prefixIcon: Icon(Icons.search)),
              onSubmitted: (value) => context.read<MenuShortcut>().open(search: value),
            ),
          ),
          if (home.categories.items?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.gap),
            CategoryChips(
              categories: home.categories.items!,
              selectedId: null,
              showAll: false,
              onSelected: (id) => context.read<MenuShortcut>().open(categoryId: id),
            ),
          ],
          // Narudzba u toku i promocije se prikazuju samo kad ih ima - bez njih sekcija ne zauzima mjesto.
          if (home.activeOrders.items?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.section),
            for (final order in home.activeOrders.items!)
              Padding(
                padding: sidePadding.copyWith(bottom: AppSpacing.gap),
                child: ActiveOrderCard(
                  order: order,
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.orderTracking, arguments: order.id),
                ),
              ),
          ],
          if (home.promotions.items?.isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.section),
            SizedBox(
              height: _promotionHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: sidePadding,
                itemCount: home.promotions.items!.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
                itemBuilder: (context, index) => SizedBox(
                  width: MediaQuery.sizeOf(context).width * 0.8,
                  child: PromotionBanner(promotion: home.promotions.items![index]),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.section + 4),
          Padding(
            padding: sidePadding,
            child: const SectionHeader(title: 'Preporučeno za vas', icon: Icons.auto_awesome_outlined),
          ),
          const SizedBox(height: AppSpacing.gap),
          _SectionBody<Recommendation>(
            state: home.recommended,
            onRetry: home.loadRecommended,
            emptyMessage: 'Trenutno nema preporuka za vas.',
            builder: (items) => SizedBox(
              height: _horizontalListHeight,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: sidePadding,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.gap),
                itemBuilder: (context, index) {
                  final recommendation = items[index];
                  return RecommendedCard(
                    recommendation: recommendation,
                    onShown: () => home.recommendationShown(recommendation.item.id),
                    onTap: () {
                      home.recommendationClicked(recommendation.item.id);
                      Navigator.of(context).pushNamed(
                        AppRoutes.menuItem,
                        arguments: RecommendedItemArgs(item: recommendation.item, reason: recommendation.reason),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.section + 4),
          Padding(
            padding: sidePadding,
            child: const SectionHeader(title: 'Popularno ove sedmice', icon: Icons.local_fire_department_outlined),
          ),
          const SizedBox(height: AppSpacing.gap),
          _SectionBody<PopularItem>(
            state: home.popular,
            onRetry: home.loadPopular,
            emptyMessage: 'Ove sedmice još nema narudžbi.',
            builder: (items) => Padding(
              padding: sidePadding,
              child: Column(
                children: [
                  for (final popular in items)
                    PopularTile(
                      popular: popular,
                      onTap: () => Navigator.of(context).pushNamed(AppRoutes.menuItem, arguments: popular.item),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.section + 4),
          Padding(
            padding: sidePadding,
            child: SectionHeader(
              title: 'Obavijesti restorana',
              icon: Icons.campaign_outlined,
              onSeeAll: () => Navigator.of(context).pushNamed(AppRoutes.news),
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          _SectionBody(
            state: home.news,
            onRetry: home.loadNews,
            emptyMessage: 'Trenutno nema novih obavijesti.',
            builder: (items) => Padding(
              padding: sidePadding,
              child: Column(
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.gap),
                      child: NewsCard(
                        item: item,
                        onTap: () => Navigator.of(context).pushNamed(AppRoutes.newsDetail, arguments: item),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tijelo sekcije u jednom od stanja: ucitavanje, greska s ponovnim pokusajem, prazno ili podaci.
class _SectionBody<T> extends StatelessWidget {
  const _SectionBody({required this.state, required this.onRetry, required this.emptyMessage, required this.builder});

  final SectionState<T> state;
  final VoidCallback onRetry;
  final String emptyMessage;
  final Widget Function(List<T> items) builder;

  static const _stateHeight = 140.0;

  @override
  Widget build(BuildContext context) {
    final items = state.items;
    if (items == null) {
      return SizedBox(
        height: _stateHeight,
        child: state.error == null ? const LoadingView() : ErrorView(message: state.error!, onRetry: onRetry),
      );
    }
    if (items.isEmpty) {
      return SizedBox(
        height: _stateHeight,
        child: EmptyView(message: emptyMessage),
      );
    }
    return builder(items);
  }
}
