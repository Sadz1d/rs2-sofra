import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/lookups_provider.dart';
import 'providers/menu_provider.dart';
import 'providers/news_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/promotions_provider.dart';
import 'providers/reports_provider.dart';
import 'providers/reservations_provider.dart';
import 'providers/reviews_provider.dart';
import 'providers/statistics_provider.dart';
import 'providers/staff_provider.dart';
import 'providers/tables_provider.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/signalr_service.dart';
import 'services/token_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStore = TokenStore();
  final apiClient = ApiClient(tokenStore: tokenStore);
  final signalRService = SignalRService(tokenStore: tokenStore);
  final authService = AuthService(apiClient: apiClient, tokenStore: tokenStore);

  final authProvider = AuthProvider(
    authService: authService,
    tokenStore: tokenStore,
    signalRService: signalRService,
  );
  // Postavljeno nakon konstrukcije da se izbjegne kruzna zavisnost izmedju ApiClient-a i AuthProvider-a.
  apiClient.onSessionExpired = authProvider.handleSessionExpired;

  final notificationProvider = NotificationProvider(
    apiClient: apiClient,
    signalRService: signalRService,
  );
  authProvider.addListener(() {
    if (authProvider.status == AuthStatus.authenticated) {
      notificationProvider.refreshUnreadCount();
    } else if (authProvider.status == AuthStatus.unauthenticated) {
      notificationProvider.reset();
    }
  });

  final ordersProvider = OrdersProvider(apiClient: apiClient, signalRService: signalRService);
  final dashboardProvider = DashboardProvider(apiClient: apiClient);
  final tablesProvider = TablesProvider(apiClient: apiClient, signalRService: signalRService);
  final reservationsProvider = ReservationsProvider(apiClient: apiClient, signalRService: signalRService);
  final menuProvider = MenuProvider(apiClient: apiClient);
  final inventoryProvider = InventoryProvider(apiClient: apiClient);
  final staffProvider = StaffProvider(apiClient: apiClient);
  final reviewsProvider = ReviewsProvider(apiClient: apiClient);
  final promotionsProvider = PromotionsProvider(apiClient: apiClient);
  final newsProvider = NewsProvider(apiClient: apiClient);
  final reportsProvider = ReportsProvider(apiClient: apiClient);
  final statisticsProvider = StatisticsProvider(apiClient: apiClient);
  final lookupsProvider = LookupsProvider(apiClient: apiClient);
  final profileProvider = ProfileProvider(apiClient: apiClient, authProvider: authProvider);

  authProvider.bootstrap();

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        Provider<SignalRService>.value(value: signalRService),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<NotificationProvider>.value(value: notificationProvider),
        ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
        ChangeNotifierProvider<DashboardProvider>.value(value: dashboardProvider),
        ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
        ChangeNotifierProvider<ReservationsProvider>.value(value: reservationsProvider),
        ChangeNotifierProvider<MenuProvider>.value(value: menuProvider),
        ChangeNotifierProvider<InventoryProvider>.value(value: inventoryProvider),
        ChangeNotifierProvider<StaffProvider>.value(value: staffProvider),
        ChangeNotifierProvider<ReviewsProvider>.value(value: reviewsProvider),
        ChangeNotifierProvider<PromotionsProvider>.value(value: promotionsProvider),
        ChangeNotifierProvider<NewsProvider>.value(value: newsProvider),
        ChangeNotifierProvider<ReportsProvider>.value(value: reportsProvider),
        ChangeNotifierProvider<StatisticsProvider>.value(value: statisticsProvider),
        ChangeNotifierProvider<LookupsProvider>.value(value: lookupsProvider),
        ChangeNotifierProvider<ProfileProvider>.value(value: profileProvider),
      ],
      child: const SofraApp(),
    ),
  );
}
