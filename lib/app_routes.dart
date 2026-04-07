import 'package:flutter/material.dart';

import 'package:doorsy/home/views/home_screen.dart';
import 'package:doorsy/home/views/latest_news_screen.dart';
import 'package:doorsy/home/views/order_details_screen.dart';
import 'package:doorsy/profile/views/about_us_screen.dart';
import 'package:doorsy/profile/views/contact_us_screen.dart';
import 'package:doorsy/profile/views/documents_screen.dart';
import 'package:doorsy/profile/views/order_history_screen.dart';
import 'package:doorsy/profile/views/profile_screen.dart';
import 'package:doorsy/product_details/views/product_details.dart';
import 'package:doorsy/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const productDetails = '/product-details';
  static const documents = '/documents';
  static const contactUs = '/contact-us';
  static const aboutUs = '/about-us';
  static const profile = '/profile';
  static const orderHistory = '/order-history';
  static const orderDetails = '/order-details';
  static const latestNews = '/latest-news';

  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashScreen(),
        home: (_) => const HomeScreen(),
        productDetails: (_) => const ProductDetailsScreen(),
        documents: (_) => const DocumentsScreen(),
        contactUs: (_) => const ContactUsScreen(),
        aboutUs: (_) => const AboutUsScreen(),
        profile: (_) => const ProfileScreen(),
        orderHistory: (_) => const OrderHistoryScreen(),
        orderDetails: (_) => const OrderDetailsScreen(),
        latestNews: (_) => const LatestNewsScreen(),
      };
}
