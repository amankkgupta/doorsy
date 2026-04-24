import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/assets.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const List<String> _serviceSteps = [
    'Choose the service you want from our catalog.',
    'Share details and upload required documents.',
    'We process your request and provide guided support till completion.',
  ];

  static const List<({IconData icon, String title})>
  _supportHighlights = [
    (
      icon: Icons.support_agent_rounded,
      title: 'Expert form-filling assistance',
    ),
    (
      icon: Icons.verified_user_rounded,
      title: 'Document and detail verification support',
    ),
    (
      icon: Icons.chat_rounded,
      title: 'Help on call and chat during the process',
    ),
    (
      icon: Icons.task_alt_rounded,
      title: 'End-to-end guidance until service completion',
    ),
  ];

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

            context.read<HomeViewModel>().resetToHomeTab();

            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
          });
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF4FAFC),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: _SignInActionPanel(
                showReferCodeField: _showReferCodeField,
                referCodeController: _referCodeController,
                authViewModel: authViewModel,
                onToggleReferCode: () {
                  setState(() {
                    _showReferCodeField = !_showReferCodeField;
                  });
                },
              ),
            ),
          ),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFFDFF4FB),
                  Color(0xFFF5FBFD),
                  Color(0xFFF9FCFD),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Positioned(
                    top: -80,
                    right: -40,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [Color(0x3348B7D6), Color(0x0048B7D6)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 120,
                    left: -70,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [Color(0x180B6E8A), Color(0x000B6E8A)],
                        ),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 260),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppTheme.splashDark,
                                    AppTheme.splashMid,
                                    AppTheme.splashLight,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(32),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x1A0B6E8A),
                                    blurRadius: 28,
                                    offset: Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [

                                  const Text(
                                    'Avail Services with simple guided support in one place.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: const [
                                      _HeroBadge(label: 'Government Schemes'),
                                      _HeroBadge(label: 'Exam Forms'),
                                      _HeroBadge(label: 'CSC Services'),
                                      _HeroBadge(label: 'Many more'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Steps for availing services',
                              style: TextStyle(
                                color: AppTheme.primaryTextColor,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ..._serviceSteps.asMap().entries.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _StepPanel(
                                  stepNumber: entry.key + 1,
                                  title: entry.value,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Support we provide',
                              style: TextStyle(
                                color: AppTheme.primaryTextColor,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ..._supportHighlights.map(
                              (feature) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _FeaturePanel(
                                  icon: feature.icon,
                                  title: feature.title,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(0xFFD8EAF0),
                                ),
                              ),
                              child: const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Why sign in?',
                                    style: TextStyle(
                                      color: AppTheme.primaryTextColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Signing in lets us save your uploaded documents, sync your orders across sessions, and keep support connected to your requests.',
                                    style: TextStyle(
                                      color: AppTheme.secondaryTextColor,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SignInActionPanel extends StatelessWidget {
  const _SignInActionPanel({
    required this.showReferCodeField,
    required this.referCodeController,
    required this.authViewModel,
    required this.onToggleReferCode,
  });

  final bool showReferCodeField;
  final TextEditingController referCodeController;
  final AuthViewModel authViewModel;
  final VoidCallback onToggleReferCode;

  @override
  Widget build(BuildContext context) {
    final isDisabled = authViewModel.isLoading || authViewModel.isInitializing;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B6E8A),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 56,
            child: OutlinedButton(
              onPressed: isDisabled
                  ? null
                  : () => authViewModel.signInWithGoogle(
                      appliedReferCode: referCodeController.text,
                    ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1F1F1F),
                side: const BorderSide(color: Color(0xFFDADCE0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isDisabled)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(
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
                onTap: isDisabled ? null : onToggleReferCode,
                child: Text(
                  showReferCodeField ? 'Hide' : 'Apply',
                  style: TextStyle(
                    color: isDisabled
                        ? AppTheme.secondaryTextColor
                        : AppTheme.seedColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (showReferCodeField) ...[
            const SizedBox(height: 10),
            TextField(
              controller: referCodeController,
              enabled: !isDisabled,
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
                  borderSide: const BorderSide(color: Color(0xFFDCEBF1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFDCEBF1)),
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
          if (authViewModel.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              authViewModel.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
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
        ],
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FeaturePanel extends StatelessWidget {
  const _FeaturePanel({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B6E8A),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFE9F7FB),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: AppTheme.seedColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepPanel extends StatelessWidget {
  const _StepPanel({required this.stepNumber, required this.title});

  final int stepNumber;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B6E8A),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE9F7FB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$stepNumber',
              style: const TextStyle(
                color: AppTheme.seedColor,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

