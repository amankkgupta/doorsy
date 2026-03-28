import 'package:flutter/material.dart';

import 'package:doorstep/home/views/home_screen.dart';
import 'package:doorstep/splash_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const home = '/home';

  static Map<String, WidgetBuilder> get routes => {
        splash: (_) => const SplashScreen(),
        home: (_) => const HomeScreen(),
      };
}
