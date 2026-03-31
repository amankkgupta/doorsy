import 'package:flutter/material.dart';

import 'package:doorstep/home/views/home_screen.dart';
import 'package:doorstep/home/views/latest_news_screen.dart';
import 'package:doorstep/home/views/order_details_screen.dart';
import 'package:doorstep/profile/views/documents_screen.dart';
import 'package:doorstep/product_details/views/product_details.dart';
import 'package:doorstep/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const productDetails = '/product-details';
  static const documents = '/documents';
  static const orderDetails = '/order-details';
  static const latestNews = '/latest-news';

  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashScreen(),
        home: (_) => const HomeScreen(),
        productDetails: (_) => const ProductDetailsScreen(),
        documents: (_) => const DocumentsScreen(),
        orderDetails: (_) => const OrderDetailsScreen(),
        latestNews: (_) => const LatestNewsScreen(),
      };
}
