import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:doorsy/assets.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;
  bool _canNavigate = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 2), () {
      _canNavigate = true;
      if (!mounted) {
        return;
      }

      _attemptNavigation();
    });
  }

  void _attemptNavigation() {
    if (_hasNavigated || !_canNavigate) {
      return;
    }

    final authViewModel = context.read<AuthViewModel>();
    if (authViewModel.isInitializing) {
      return;
    }

    _hasNavigated = true;
    final nextRoute = authViewModel.isLoggedIn
        ? AppRoutes.home
        : AppRoutes.signIn;

    Navigator.of(context).pushNamedAndRemoveUntil(
      nextRoute,
      (route) => false,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    if (_canNavigate && !authViewModel.isInitializing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }

        _attemptNavigation();
      });
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppTheme.splashDark,
              AppTheme.splashMid,
              AppTheme.splashLight,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 122,
                    height: 122,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset(AppAssets.logo, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Doorsy',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Book professional services online.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFE6F8FF),
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
