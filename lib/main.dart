import 'dart:async';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/notifications/notification_service.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';
import 'package:doorsy/payments/razorpay_web_return_handler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/providers.dart';
import 'package:doorsy/shared/app_route_tracker.dart';
import 'package:doorsy/shared/web_app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await Supabase.initialize(
    url: AppConstants.supaBaseUrl,
    anonKey: AppConstants.supaBaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUri: true,
    ),
  );

  runApp(const MyApp());

  // Defer non-critical setup so native splash exits faster.
  unawaited(PaymentGatewayConfig.initialize());
  unawaited(NotificationService.initialize());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncActiveStateForLifecycle(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncActiveStateForLifecycle(state);
  }

  void _syncActiveStateForLifecycle(AppLifecycleState? state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(NotificationService.updateCurrentUserActiveState(true));
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(NotificationService.updateCurrentUserActiveState(false));
        break;
      case null:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(NotificationService.markCurrentUserInactive());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: AppProviders.providers,
      child: MaterialApp(
        title: 'Doorsy',
        theme: AppTheme.lightTheme,
        debugShowCheckedModeBanner: false,
        initialRoute: AppRoutes.splash,
        onGenerateRoute: AppRoutes.onGenerateRoute,
        onUnknownRoute: AppRoutes.unknownRoute,
        navigatorKey: AppRouteTracker.navigatorKey,
        navigatorObservers: [AppRouteTracker()],
        builder: (context, child) {
          return RazorpayWebReturnHandler(
            child: WebAppShell(child: child ?? const SizedBox.shrink()),
          );
        },
      ),
    );
  }
}
