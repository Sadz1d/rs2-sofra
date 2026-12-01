import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/notification_provider.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/card_payment_gateway.dart';
import 'services/cart_storage.dart';
import 'services/favorite_service.dart';
import 'services/interaction_service.dart';
import 'services/menu_service.dart';
import 'services/notification_service.dart';
import 'services/news_service.dart';
import 'services/order_service.dart';
import 'services/payment_service.dart';
import 'services/photo_picker.dart';
import 'services/profile_service.dart';
import 'services/promotion_service.dart';
import 'services/recommendation_service.dart';
import 'services/reservation_service.dart';
import 'services/review_service.dart';
import 'services/signalr_service.dart';
import 'services/table_service.dart';
import 'services/token_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStore = TokenStore();
  final apiClient = ApiClient(tokenStore: tokenStore);
  final signalRService = SignalRService(accessTokenProvider: apiClient.validAccessToken);
  final authService = AuthService(apiClient: apiClient, tokenStore: tokenStore);

  final authProvider = AuthProvider(authService: authService, tokenStore: tokenStore, signalRService: signalRService);
  // Postavljeno nakon konstrukcije da se izbjegne kruzna zavisnost izmedju ApiClient-a i AuthProvider-a.
  apiClient.onSessionExpired = authProvider.handleSessionExpired;

  final notificationProvider = NotificationProvider(apiClient: apiClient, signalRService: signalRService);
  authProvider.addListener(() {
    if (authProvider.status == AuthStatus.authenticated) {
      notificationProvider.refreshUnreadCount();
    } else if (authProvider.status == AuthStatus.unauthenticated) {
      notificationProvider.reset();
    }
  });

  final favoriteService = FavoriteService(apiClient);
  final interactionService = InteractionService(apiClient);
  final favoritesProvider = FavoritesProvider(favoriteService, interactionService);
  authProvider.addListener(() {
    if (authProvider.status == AuthStatus.unauthenticated) favoritesProvider.reset();
  });

  final menuService = MenuService(apiClient);
  final orderService = OrderService(apiClient);
  final cartProvider = CartProvider(orders: orderService, menu: menuService, storage: CartStorage());
  // Korpa je lokalna i vezana za gosta: pri prijavi se ucitava njegova, pri odjavi se prazni samo memorija.
  authProvider.addListener(() {
    switch (authProvider.status) {
      case AuthStatus.authenticated:
        cartProvider.bindUser(authProvider.currentUser?.id);
      case AuthStatus.unauthenticated:
        cartProvider.bindUser(null);
      case AuthStatus.unknown:
        break;
    }
  });

  // Publishable key dolazi iz --dart-define; bez njega kartica se u aplikaciji ne nudi (gotovina radi).
  final cardGateway = StripeCardGateway();
  await cardGateway.init();

  authProvider.bootstrap();

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        Provider<SignalRService>.value(value: signalRService),
        Provider<MenuService>.value(value: menuService),
        Provider<ReviewService>.value(value: ReviewService(apiClient)),
        Provider<PromotionService>.value(value: PromotionService(apiClient)),
        Provider<NewsService>.value(value: NewsService(apiClient)),
        Provider<NotificationService>.value(value: NotificationService(apiClient)),
        Provider<OrderService>.value(value: orderService),
        Provider<ProfileService>.value(value: ProfileService(apiClient)),
        Provider<PhotoPicker>.value(value: GalleryPhotoPicker()),
        Provider<ReservationService>.value(value: ReservationService(apiClient)),
        Provider<TableService>.value(value: TableService(apiClient)),
        Provider<PaymentService>.value(value: PaymentService(apiClient)),
        Provider<CardPaymentGateway>.value(value: cardGateway),
        Provider<FavoriteService>.value(value: favoriteService),
        Provider<InteractionService>.value(value: interactionService),
        Provider<RecommendationService>.value(value: RecommendationService(apiClient)),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<NotificationProvider>.value(value: notificationProvider),
        ChangeNotifierProvider<FavoritesProvider>.value(value: favoritesProvider),
        ChangeNotifierProvider<CartProvider>.value(value: cartProvider),
      ],
      child: const SofraApp(),
    ),
  );
}
