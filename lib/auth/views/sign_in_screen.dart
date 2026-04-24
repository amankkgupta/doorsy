import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/assets.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final TextEditingController _referCodeController;
  bool _showReferCodeField = false;

  @override
  void initState() {
    super.initState();
    _referCodeController = TextEditingController();
  }

  @override
  void dispose() {
    _referCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        if (!authViewModel.isInitializing && authViewModel.isLoggedIn) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) {
              return;
            }

            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
          });
        }

        return Scaffold(
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFE7F7FF), Color(0xFFF7FCFF), Colors.white],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x140B6E8A),
                            blurRadius: 30,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Sign in to continue',
                            style: TextStyle(
                              color: AppTheme.primaryTextColor,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Google sign-in is required before you can explore Doorsy, place requests, or track your orders.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 28),
                          SizedBox(
                            height: 56,
                            child: OutlinedButton(
                              onPressed:
                                  authViewModel.isLoading ||
                                      authViewModel.isInitializing
                                  ? null
                                  : () => authViewModel.signInWithGoogle(
                                      appliedReferCode:
                                          _referCodeController.text,
                                    ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF1F1F1F),
                                side: const BorderSide(
                                  color: Color(0xFFDADCE0),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (authViewModel.isLoading ||
                                      authViewModel.isInitializing)
                                    const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Color(0xFF5F6368),
                                            ),
                                      ),
                                    )
                                  else
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: Image.asset(
                                        AppAssets.googleLogo,
                                        width: 22,
                                        height: 22,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  const SizedBox(width: 12),
                                  Text(
                                    authViewModel.isLoading
                                        ? 'Signing in...'
                                        : 'Continue with Google',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1F1F1F),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'Have a referral? ',
                                style: TextStyle(
                                  color: AppTheme.secondaryTextColor,
                                  fontSize: 13,
                                ),
                              ),
                              InkWell(
                                onTap:
                                    authViewModel.isLoading ||
                                        authViewModel.isInitializing
                                    ? null
                                    : () {
                                        setState(() {
                                          _showReferCodeField =
                                              !_showReferCodeField;
                                        });
                                      },
                                child: Text(
                                  'Apply',
                                  style: TextStyle(
                                    color:
                                        authViewModel.isLoading ||
                                            authViewModel.isInitializing
                                        ? AppTheme.secondaryTextColor
                                        : AppTheme.seedColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_showReferCodeField) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _referCodeController,
                              enabled:
                                  !authViewModel.isLoading &&
                                  !authViewModel.isInitializing,
                              textCapitalization: TextCapitalization.none,
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                labelText: 'Referral code',
                                hintText: 'Enter code',
                                filled: true,
                                fillColor: const Color(0xFFF8FBFD),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 16,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFDCEBF1),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFDCEBF1),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  borderSide: const BorderSide(
                                    color: AppTheme.seedColor,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Center(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                const Text(
                                  'By continuing, you agree to our privacy policy and ',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),
                                InkWell(
                                  onTap: () async {
                                    await launchUrl(
                                      Uri.parse(AppConstants.termsUrl),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                  child: const Text(
                                    'terms and conditions',
                                    style: TextStyle(
                                      color: AppTheme.seedColor,
                                      fontSize: 13,
                                      height: 1.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Text(
                                  '.',
                                  style: TextStyle(
                                    color: AppTheme.secondaryTextColor,
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (authViewModel.errorMessage != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              authViewModel.errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
