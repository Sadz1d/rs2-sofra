import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'models/browse_item_args.dart';
import 'models/menu_item.dart';
import 'models/news_item.dart';
import 'models/recommendation.dart';
import 'models/user_profile.dart';
import 'models/order_detail.dart';
import 'providers/auth_provider.dart';
import 'screens/auth/change_password_screen.dart';
import 'screens/browse/browse_shell.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/cart/cart_screen.dart';
import 'screens/cart/select_table_screen.dart';
import 'screens/checkout/payment_screen.dart';
import 'screens/favorites/favorites_screen.dart';
import 'screens/menu/menu_item_detail_screen.dart';
import 'screens/news/news_detail_screen.dart';
import 'screens/news/news_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/orders/order_detail_screen.dart';
import 'screens/orders/order_review_screen.dart';
import 'screens/orders/order_tracking_screen.dart';
import 'screens/orders/receipt_screen.dart';
import 'screens/reservations/reservation_detail_screen.dart';
import 'screens/reservations/reservation_screen.dart';
import 'screens/profile/edit_profile_screen.dart';
import 'screens/shell/auth_gate.dart';
import 'theme/app_theme.dart';
import 'utils/routes.dart';

class SofraApp extends StatefulWidget {
  const SofraApp({super.key});

  @override
  State<SofraApp> createState() => _SofraAppState();
}

class _SofraAppState extends State<SofraApp> {
  static const _locale = Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn');

  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AuthProvider _auth = context.read<AuthProvider>();
  late AuthStatus _lastStatus = _auth.status;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  /// Prijava/odjava/istekla sesija mijenjaju korijenski ekran (AuthGate), ali ekrani gurnuti preko njega
  /// (registracija, promjena lozinke...) bi ostali - zato se stek vraca na korijen cim se status prijave promijeni.
  void _onAuthChanged() {
    if (_auth.status == _lastStatus) return;
    _lastStatus = _auth.status;
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sofra',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Material ne podrzava bosanski; srpska latinica je najbliza (nazivi mjeseci i dana, tekst dugmadi u birac datuma).
      locale: _locale,
      supportedLocales: const [_locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorKey: _navigatorKey,
      initialRoute: AppRoutes.root,
      onGenerateRoute: _onGenerateRoute,
    );
  }

  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final arguments = settings.arguments;
    final Widget screen = switch (settings.name) {
      AppRoutes.register => const RegisterScreen(),
      AppRoutes.browse => const BrowseShell(),
      AppRoutes.forgotPassword => const ForgotPasswordScreen(),
      AppRoutes.resetPassword => ResetPasswordScreen(email: arguments as String),
      AppRoutes.changePassword => const ChangePasswordScreen(),
      AppRoutes.editProfile => EditProfileScreen(profile: arguments as UserProfile),
      AppRoutes.notifications => const NotificationsScreen(),
      AppRoutes.menuItem => switch (arguments) {
        RecommendedItemArgs(:final item, :final reason) => MenuItemDetailScreen(
          item: item,
          recommendationReason: reason,
        ),
        BrowseItemArgs(:final item) => MenuItemDetailScreen(item: item, browseOnly: true),
        _ => MenuItemDetailScreen(item: arguments as MenuItem),
      },
      AppRoutes.favorites => const FavoritesScreen(),
      AppRoutes.news => const NewsScreen(),
      AppRoutes.newsDetail => NewsDetailScreen(item: arguments as NewsItem),
      AppRoutes.cart => const CartScreen(),
      AppRoutes.selectTable => const SelectTableScreen(),
      AppRoutes.checkout => PaymentScreen(orderId: arguments as int?),
      AppRoutes.orderTracking => OrderTrackingScreen(orderId: arguments as int),
      AppRoutes.orderDetail => OrderDetailScreen(orderId: arguments as int),
      AppRoutes.orderReview => OrderReviewScreen(orderId: arguments as int),
      AppRoutes.orderReceipt => ReceiptScreen(order: arguments as OrderDetail),
      AppRoutes.reservationNew => const ReservationScreen(),
      AppRoutes.reservationDetail => ReservationDetailScreen(reservationId: arguments as int),
      _ => AuthGate(initialTab: arguments is MainTab ? arguments : MainTab.home),
    };
    return MaterialPageRoute(builder: (_) => screen, settings: settings);
  }
}
