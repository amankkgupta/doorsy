import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/auth/views/sign_in_screen.dart';
import 'package:doorsy/home/views/home_screen.dart';
import 'package:doorsy/home/views/latest_news_screen.dart';
import 'package:doorsy/home/views/notifications_screen.dart';
import 'package:doorsy/home/views/order_details_screen.dart';
import 'package:doorsy/profile/views/about_us_screen.dart';
import 'package:doorsy/profile/views/contact_us_screen.dart';
import 'package:doorsy/profile/views/documents_screen.dart';
import 'package:doorsy/profile/views/order_history_screen.dart';
import 'package:doorsy/profile/views/profile_screen.dart';
import 'package:doorsy/profile/views/refer_and_earn_screen.dart';
import 'package:doorsy/product/views/product_detail_page.dart';
import 'package:doorsy/shared/adaptive_page_route.dart';
import 'package:doorsy/shared/tablet_width_page.dart';
import 'package:doorsy/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const home = '/home';
  static const productDetails = '/product-details';
  static const services = '/services';
  static const orders = '/orders';
  static const documents = '/documents';
  static const contactUs = '/contact-us';
  static const aboutUs = '/about-us';
  static const profile = '/profile';
  static const orderHistory = '/order-history';
  static const orderDetails = '/order-details';
  static const latestNews = '/latest-news';
  static const notifications = '/notifications';
  static const referAndEarn = '/refer-and-earn';
  static const String signInTitle = 'Doorsy: Book experts services';

  static Widget _signInScreenWithTitle() {
    return Title(
      title: signInTitle,
      color: Colors.black,
      child: const SignInScreen(),
    );
  }

  static Widget _startScreen() {
    if (kIsWeb) {
      return _PublicRoute(child: _signInScreenWithTitle());
    }

    return const _PublicRoute(
      showWhileInitializing: true,
      child: SplashScreen(),
    );
  }

  static Map<String, WidgetBuilder> get routes => {
    splash: (_) => _startScreen(),
    signIn: (_) => _PublicRoute(child: _signInScreenWithTitle()),
    home: (_) => const _ProtectedRoute(child: HomeScreen()),
    productDetails: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: ProductDetailsScreen()),
    ),
    documents: (_) =>
        const _ProtectedRoute(child: TabletWidthPage(child: DocumentsScreen())),
    contactUs: (_) =>
        const _ProtectedRoute(child: TabletWidthPage(child: ContactUsScreen())),
    aboutUs: (_) =>
        const _ProtectedRoute(child: TabletWidthPage(child: AboutUsScreen())),
    profile: (_) =>
        const _ProtectedRoute(child: TabletWidthPage(child: ProfileScreen())),
    orderHistory: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: OrderHistoryScreen()),
    ),
    orderDetails: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: OrderDetailsScreen()),
    ),
    latestNews: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: LatestNewsScreen()),
    ),
    notifications: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: NotificationsScreen()),
    ),
    referAndEarn: (_) => const _ProtectedRoute(
      child: TabletWidthPage(child: ReferAndEarnScreen()),
    ),
  };

  static String serviceDetailsPath(String productId) =>
      '$services/${Uri.encodeComponent(productId)}';

  static String orderDetailsPath(String orderId) =>
      '$orders/${Uri.encodeComponent(orderId)}';

  static List<Route<dynamic>> webInitialRoutes(String routeName) {
    final route = onGenerateRoute(RouteSettings(name: routeName));
    return [
      route ??
          _materialRoute(const RouteSettings(name: splash), _startScreen()),
    ];
  }

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? '');
    if (uri == null) {
      return null;
    }

    switch (uri.path) {
      case splash:
        return _materialRoute(settings, _startScreen());
      case signIn:
        return _materialRoute(
          settings,
          _PublicRoute(child: _signInScreenWithTitle()),
        );
      case home:
        return _materialRoute(
          settings,
          const _ProtectedRoute(child: HomeScreen()),
        );
      case productDetails:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: ProductDetailsScreen()),
          ),
        );
      case documents:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: DocumentsScreen()),
          ),
        );
      case contactUs:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: ContactUsScreen()),
          ),
        );
      case aboutUs:
        return _materialRoute(
          settings,
          const _ProtectedRoute(child: TabletWidthPage(child: AboutUsScreen())),
        );
      case profile:
        return _materialRoute(
          settings,
          const _ProtectedRoute(child: TabletWidthPage(child: ProfileScreen())),
        );
      case orderHistory:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: OrderHistoryScreen()),
          ),
        );
      case orderDetails:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: OrderDetailsScreen()),
          ),
        );
      case latestNews:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: LatestNewsScreen()),
          ),
        );
      case notifications:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: NotificationsScreen()),
          ),
        );
      case referAndEarn:
        return _materialRoute(
          settings,
          const _ProtectedRoute(
            child: TabletWidthPage(child: ReferAndEarnScreen()),
          ),
        );
    }

    if (uri.path == orders) {
      return _materialRoute(
        settings,
        const _ProtectedRoute(
          child: TabletWidthPage(child: OrderHistoryScreen()),
        ),
      );
    }

    if (uri.pathSegments.length == 2 && uri.pathSegments.first == 'orders') {
      return _materialRoute(
        settings,
        _ProtectedRoute(
          child: TabletWidthPage(
            child: OrderDetailsScreen(orderId: uri.pathSegments.last),
          ),
        ),
      );
    }

    if (uri.pathSegments.length == 2 &&
        (uri.pathSegments.first == 'services' ||
            uri.pathSegments.first == 'service')) {
      return _materialRoute(
        settings,
        _ProtectedRoute(
          child: TabletWidthPage(
            child: ProductDetailsScreen(productId: uri.pathSegments.last),
          ),
        ),
      );
    }

    return null;
  }

  static Route<dynamic> unknownRoute(RouteSettings settings) {
    return _materialRoute(settings, _startScreen());
  }

  static Route<dynamic> _materialRoute(RouteSettings settings, Widget child) {
    return adaptivePageRoute<dynamic>(
      settings: settings,
      builder: (_) => child,
    );
  }
}

class _PublicRoute extends StatefulWidget {
  const _PublicRoute({required this.child, this.showWhileInitializing = false});

  final Widget child;
  final bool showWhileInitializing;

  @override
  State<_PublicRoute> createState() => _PublicRouteState();
}

class _PublicRouteState extends State<_PublicRoute> {
  bool _didRedirect = false;

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        if (authViewModel.isInitializing) {
          return widget.showWhileInitializing
              ? widget.child
              : const _AuthLoadingScreen();
        }

        if (authViewModel.isLoggedIn) {
          if (!_didRedirect) {
            _didRedirect = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) {
                return;
              }

              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
            });
          }
          return const _AuthLoadingScreen();
        }

        return widget.child;
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _ProtectedRoute extends StatelessWidget {
  const _ProtectedRoute({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        if (authViewModel.isInitializing) {
          return const _AuthLoadingScreen();
        }

        if (!authViewModel.isLoggedIn) {
          return AppRoutes._signInScreenWithTitle();
        }

        return child;
      },
    );
  }
}
