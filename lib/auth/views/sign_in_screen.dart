import 'dart:async';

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
  static const List<String> _sliderImages = [
    AppAssets.signInSlide1,
    AppAssets.signInSlide2,
    AppAssets.signInSlide3,
  ];
  static const Duration _autoSlideInterval = Duration(seconds: 3);
  static const Duration _slideAnimationDuration = Duration(milliseconds: 350);

  late final TextEditingController _referCodeController;
  late final PageController _sliderController;
  Timer? _autoSlideTimer;
  bool _showReferCodeField = false;
  bool _isApplyingReferCode = false;
  String? _referCodeMessage;
  String? _appliedReferCode;
  int _currentSlide = 0;
  bool _isUserDraggingSlider = false;

  @override
  void initState() {
    super.initState();
    _referCodeController = TextEditingController();
    _sliderController = PageController();
    _startAutoSlide();
  }

  void _startAutoSlide() {
    if (_sliderImages.length <= 1) {
      return;
    }

    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(_autoSlideInterval, (_) {
      if (!mounted || !_sliderController.hasClients) {
        return;
      }

      final nextPage = (_currentSlide + 1) % _sliderImages.length;
      _sliderController.animateToPage(
        nextPage,
        duration: _slideAnimationDuration,
        curve: Curves.easeInOut,
      );
    });
  }

  void _stopAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = null;
  }

  @override
  void dispose() {
    _stopAutoSlide();
    _referCodeController.dispose();
    _sliderController.dispose();
    super.dispose();
  }

  bool get _isReferCodeApplied => _appliedReferCode != null;

  void _handleReferCodeChanged(String value) {
    if (!_isReferCodeApplied) {
      return;
    }

    final trimmedValue = value.trim().toLowerCase();
    if (_appliedReferCode != null && trimmedValue == _appliedReferCode) {
      return;
    }

    setState(() {
      _appliedReferCode = null;
      _referCodeMessage = 'Referral code changed. Apply again to continue.';
    });
  }

  Future<void> _applyReferCode(AuthViewModel authViewModel) async {
    FocusScope.of(context).unfocus();

    final referCode = _referCodeController.text.trim();
    if (referCode.isEmpty) {
      setState(() {
        _appliedReferCode = null;
        _referCodeMessage = 'Enter a referral code to continue.';
      });
      return;
    }

    setState(() {
      _isApplyingReferCode = true;
      _referCodeMessage = null;
    });

    try {
      final matchedReferCode = await authViewModel.validateReferCode(referCode);
      if (!mounted) {
        return;
      }

      if (matchedReferCode == null) {
        setState(() {
          _isApplyingReferCode = false;
          _appliedReferCode = null;
          _referCodeMessage = 'Invalid referral code.';
        });
        return;
      }

      setState(() {
        _isApplyingReferCode = false;
        _appliedReferCode = matchedReferCode.toLowerCase();
        _referCodeController.text = matchedReferCode;
        _referCodeController.selection = TextSelection.collapsed(
          offset: matchedReferCode.length,
        );
        _referCodeMessage = 'Referral code applied successfully.';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isApplyingReferCode = false;
        _appliedReferCode = null;
        _referCodeMessage = 'Unable to verify referral code right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        if (!authViewModel.isInitializing && authViewModel.isLoggedIn) {
          final homeViewModel = context.read<HomeViewModel>();
          final navigator = Navigator.of(context);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) {
              return;
            }

            homeViewModel.updateCurrentIndex(HomeViewModel.homeTabIndex);

            navigator.pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
          });
        }

        final actionPanel = _SignInActionPanel(
          showReferCodeField: _showReferCodeField,
          referCodeController: _referCodeController,
          authViewModel: authViewModel,
          isApplyingReferCode: _isApplyingReferCode,
          isReferCodeApplied: _isReferCodeApplied,
          referCodeMessage: _referCodeMessage,
          onApplyReferCode: () => _applyReferCode(authViewModel),
          onReferCodeChanged: _handleReferCodeChanged,
          onToggleReferCode: () {
            setState(() {
              _showReferCodeField = !_showReferCodeField;
            });
          },
        );

        return Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: const Color(0xFFF4FAFC),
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isSplitLayout =
                      constraints.maxWidth >= 760 &&
                      constraints.maxHeight >= 520;
                  if (isSplitLayout) {
                    return _DesktopSignInLayout(
                      carousel: _SignInImageCarousel(
                        sliderController: _sliderController,
                        sliderImages: _sliderImages,
                        currentSlide: _currentSlide,
                        isWideLayout: true,
                        onPageChanged: (index) {
                          setState(() {
                            _currentSlide = index;
                          });
                        },
                        onScrollNotification: _handleSliderScrollNotification,
                      ),
                      actionPanel: actionPanel,
                    );
                  }

                  return _MobileSignInLayout(
                    carousel: _SignInImageCarousel(
                      sliderController: _sliderController,
                      sliderImages: _sliderImages,
                      currentSlide: _currentSlide,
                      isWideLayout: false,
                      onPageChanged: (index) {
                        setState(() {
                          _currentSlide = index;
                        });
                      },
                      onScrollNotification: _handleSliderScrollNotification,
                    ),
                    actionPanel: actionPanel,
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  bool _handleSliderScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _isUserDraggingSlider = true;
      _stopAutoSlide();
    }

    if (notification is ScrollEndNotification && _isUserDraggingSlider) {
      _isUserDraggingSlider = false;
      _startAutoSlide();
    }
    return false;
  }
}

class _MobileSignInLayout extends StatelessWidget {
  const _MobileSignInLayout({
    required this.carousel,
    required this.actionPanel,
  });

  final Widget carousel;
  final Widget actionPanel;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final keyboardInset = mediaQuery.viewInsets.bottom;
    final safeBottom = mediaQuery.viewPadding.bottom;

    return Column(
      children: [
        Expanded(child: carousel),
        AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            18 + (keyboardInset > 0 ? keyboardInset : safeBottom),
          ),
          child: actionPanel,
        ),
      ],
    );
  }
}

class _DesktopSignInLayout extends StatelessWidget {
  const _DesktopSignInLayout({
    required this.carousel,
    required this.actionPanel,
  });

  final Widget carousel;
  final Widget actionPanel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: carousel,
                ),
              ),
              const SizedBox(width: 36),
              Expanded(
                flex: 4,
                child: Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: actionPanel,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignInImageCarousel extends StatelessWidget {
  const _SignInImageCarousel({
    required this.sliderController,
    required this.sliderImages,
    required this.currentSlide,
    required this.isWideLayout,
    required this.onPageChanged,
    required this.onScrollNotification,
  });

  final PageController sliderController;
  final List<String> sliderImages;
  final int currentSlide;
  final bool isWideLayout;
  final ValueChanged<int> onPageChanged;
  final bool Function(ScrollNotification notification) onScrollNotification;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: onScrollNotification,
          child: PageView.builder(
            controller: sliderController,
            itemCount: sliderImages.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  if (isWideLayout) {
                    return ColoredBox(
                      color: Colors.white.withValues(alpha: 0.38),
                      child: Center(
                        child: Image.asset(
                          sliderImages[index],
                          width: constraints.maxWidth,
                          height: constraints.maxHeight,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                        ),
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    child: Image.asset(
                      sliderImages[index],
                      width: constraints.maxWidth,
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.topCenter,
                    ),
                  );
                },
              );
            },
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: isWideLayout ? 22 : 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(sliderImages.length, (index) {
                    final isActive = currentSlide == index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: isActive ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFF1976D2)
                            : const Color(0xFF8E8E8E),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SignInActionPanel extends StatelessWidget {
  const _SignInActionPanel({
    required this.showReferCodeField,
    required this.referCodeController,
    required this.authViewModel,
    required this.isApplyingReferCode,
    required this.isReferCodeApplied,
    required this.referCodeMessage,
    required this.onApplyReferCode,
    required this.onReferCodeChanged,
    required this.onToggleReferCode,
  });

  final bool showReferCodeField;
  final TextEditingController referCodeController;
  final AuthViewModel authViewModel;
  final bool isApplyingReferCode;
  final bool isReferCodeApplied;
  final String? referCodeMessage;
  final VoidCallback onApplyReferCode;
  final ValueChanged<String> onReferCodeChanged;
  final VoidCallback onToggleReferCode;

  @override
  Widget build(BuildContext context) {
    final isSignInBusy =
        authViewModel.isSigningIn || authViewModel.isInitializing;
    final isGoogleButtonDisabled = isSignInBusy || isApplyingReferCode;
    final isReferCodeInteractionDisabled =
        authViewModel.isSigningIn ||
        authViewModel.isSigningOut ||
        authViewModel.isInitializing ||
        isApplyingReferCode;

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
              onPressed: isGoogleButtonDisabled
                  ? null
                  : () => authViewModel.signInWithGoogle(
                      appliedReferCode: isReferCodeApplied
                          ? referCodeController.text
                          : null,
                    ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.blue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (authViewModel.isSigningIn)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.asset(
                          AppAssets.googleLogo,
                          width: 24,
                          height: 24,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Text(
                    authViewModel.isSigningIn
                        ? 'Signing in...'
                        : 'Continue with Google',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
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
                onTap: isReferCodeInteractionDisabled
                    ? null
                    : onToggleReferCode,
                child: Text(
                  showReferCodeField ? 'Hide' : 'Apply',
                  style: TextStyle(
                    color: isReferCodeInteractionDisabled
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: referCodeController,
                    enabled: !isReferCodeInteractionDisabled,
                    onChanged: onReferCodeChanged,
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
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: isReferCodeInteractionDisabled
                        ? null
                        : onApplyReferCode,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      isReferCodeApplied ? 'Applied' : 'Apply',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (showReferCodeField && referCodeMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              referCodeMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isReferCodeApplied
                    ? const Color(0xFF239D55)
                    : Colors.redAccent,
                fontSize: 13,
                height: 1.4,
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
