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
import 'package:doorsy/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const home = '/home';
  static const productDetails = '/product-details';
  static const documents = '/documents';
  static const contactUs = '/contact-us';
  static const aboutUs = '/about-us';
  static const profile = '/profile';
  static const orderHistory = '/order-history';
  static const orderDetails = '/order-details';
  static const latestNews = '/latest-news';
  static const notifications = '/notifications';
  static const referAndEarn = '/refer-and-earn';

  static Map<String, WidgetBuilder> get routes => {
    splash: (_) => const SplashScreen(),
    signIn: (_) => const SignInScreen(),
    home: (_) => const _ProtectedRoute(child: HomeScreen()),
    productDetails: (_) => const _ProtectedRoute(child: ProductDetailsScreen()),
    documents: (_) => const _ProtectedRoute(child: DocumentsScreen()),
    contactUs: (_) => const _ProtectedRoute(child: ContactUsScreen()),
    aboutUs: (_) => const _ProtectedRoute(child: AboutUsScreen()),
    profile: (_) => const _ProtectedRoute(child: ProfileScreen()),
    orderHistory: (_) => const _ProtectedRoute(child: OrderHistoryScreen()),
    orderDetails: (_) => const _ProtectedRoute(child: OrderDetailsScreen()),
    latestNews: (_) => const _ProtectedRoute(child: LatestNewsScreen()),
    notifications: (_) => const _ProtectedRoute(child: NotificationsScreen()),
    referAndEarn: (_) => const _ProtectedRoute(child: ReferAndEarnScreen()),
  };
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
          return const SignInScreen();
        }

        return child;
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
