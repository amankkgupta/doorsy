import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/views/expert_category_screen.dart';
import 'package:doorsy/home/widgets/service_tile.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';
import 'package:doorsy/payments/payment_flow_coordinator.dart';
import 'package:doorsy/profile/views/profile_tab.dart';
import 'package:doorsy/product/views/payment_page.dart';
import 'package:doorsy/shared/adaptive_page_route.dart';
import 'package:doorsy/shared/platform_file_reader.dart';
import 'package:doorsy/shared/refresh_debounce_mixin.dart';
import 'package:doorsy/shared/tablet_width_page.dart';
import 'package:doorsy/shared/web_app_shell.dart';
import 'package:doorsy/update/app_update_info.dart';
import 'package:doorsy/update/app_update_service.dart';

import '../models/banner_item.dart';
import '../models/expert_category_item.dart';
import '../models/news_item.dart';
import '../models/service_item.dart';
import '../viewmodels/home_view_model.dart';

class _TabletContent extends StatelessWidget {
  const _TabletContent({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: TabletWidthPage.maxWidth),
          child: child,
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String? _lastUnreadUserId;
  String? _lastNotificationUnreadUserId;
  bool _hasCheckedForUpdate = false;
  bool _isShowingUpdateDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }

    final authViewModel = context.read<AuthViewModel>();
    final viewModel = context.read<HomeViewModel>();
    final userId = authViewModel.user?.id;
    if (userId == null || userId.isEmpty) {
      return;
    }

    unawaited(viewModel.loadChatUnreadCount(userId));
    unawaited(viewModel.loadNotificationUnreadCount(userId));
  }

  void _showPendingReferralSnackBar() {
    final authViewModel = context.read<AuthViewModel>();
    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
    final message = authViewModel.takePendingHomeSnackBarMessage();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      if (message == null || message.isEmpty || scaffoldMessenger == null) {
        return;
      }

      scaffoldMessenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    });
  }

  Future<void> _checkForUpdateOnHomeLoad() async {
    try {
      if (kIsWeb ||
          !mounted ||
          _hasCheckedForUpdate ||
          _isShowingUpdateDialog) {
        return;
      }

      _hasCheckedForUpdate = true;
      final updateInfo = await AppUpdateService.checkForUpdate();
      if (!mounted ||
          updateInfo == null ||
          !updateInfo.isUpdateAvailable ||
          _isShowingUpdateDialog) {
        return;
      }

      _isShowingUpdateDialog = true;
      await _showUpdateDialog(updateInfo);
    } catch (error) {
      AppLogger.log('Home update check failed: $error');
    } finally {
      _isShowingUpdateDialog = false;
    }
  }

  Future<void> _showUpdateDialog(AppUpdateInfo updateInfo) async {
    try {
      if (!mounted) {
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: !updateInfo.isForceUpdate,
        builder: (dialogContext) {
          return PopScope(
            canPop: !updateInfo.isForceUpdate,
            child: AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: const Text(
                'Update available',
                style: TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Text(
                'A newer version of Doorsy is available (${updateInfo.latestVersion}). Please update to continue with the best experience.',
                style: const TextStyle(
                  color: AppTheme.secondaryTextColor,
                  height: 1.5,
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              actions: [
                if (!updateInfo.isForceUpdate)
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Later'),
                  ),
                ElevatedButton(
                  onPressed: () async {
                    final uri = Uri.tryParse(updateInfo.storeUrl);
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                    if (!updateInfo.isForceUpdate && dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.seedColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Update now'),
                ),
              ],
            ),
          );
        },
      );
    } catch (error) {
      AppLogger.log('Home update dialog show failed: $error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool?> _showExitDialog() async {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: const Text(
            'Exit App',
            style: TextStyle(
              color: AppTheme.primaryTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: const Text(
            'Are you sure you want to exit the app?',
            style: TextStyle(color: AppTheme.secondaryTextColor, height: 1.5),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Exit'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.seedColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<HomeViewModel, AuthViewModel>(
      builder: (context, viewModel, authViewModel, _) {
        final userId = authViewModel.user?.id;

        _showPendingReferralSnackBar();

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }

          if (viewModel.currentIndex == HomeViewModel.homeTabIndex) {
            _checkForUpdateOnHomeLoad();
          }

          if (_lastUnreadUserId != userId) {
            _lastUnreadUserId = userId;
            viewModel.syncChatUnreadCount(userId);
          }
          if (_lastNotificationUnreadUserId != userId) {
            _lastNotificationUnreadUserId = userId;
            viewModel.syncNotificationUnreadCount(userId);
          }
        });

        final shouldShowChatUnreadBadge = viewModel.chatUnreadCount > 0;

        final pages = [
          HomeTab(viewModel: viewModel),
          const SupportTab(),
          const ChatTab(),
          const OrdersTab(),
          const ProfileTab(),
        ];
        final destinations = [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.assignment_turned_in_outlined),
            selectedIcon: Icon(Icons.assignment_turned_in_rounded),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: shouldShowChatUnreadBadge,
              label: Text(viewModel.chatUnreadCount.toString()),
              child: const Icon(Icons.chat_bubble_outline_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: shouldShowChatUnreadBadge,
              label: Text(viewModel.chatUnreadCount.toString()),
              child: const Icon(Icons.chat_bubble_rounded),
            ),
            label: 'Chats',
          ),
          const NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Bookings',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ];

        void selectDestination(int index) {
          viewModel.updateCurrentIndex(index);
          if (index == HomeViewModel.supportTabIndex) {
            viewModel.requestSupportRefresh();
          }
        }

        final tabStack = IndexedStack(
          index: viewModel.currentIndex,
          children: pages,
        );

        return PopScope(
          canPop: kIsWeb,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || kIsWeb) {
              return;
            }
            final shouldExit = await _showExitDialog();
            if (shouldExit == true) {
              SystemNavigator.pop();
            }
          },
          child:
              kIsWeb &&
                  MediaQuery.sizeOf(context).width > TabletWidthPage.maxWidth
              ? WebAppShell(
                  child: ColoredBox(
                    color: const Color(0xFFF4FAFC),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: TabletWidthPage.maxWidth,
                        ),
                        child: tabStack,
                      ),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final useRail = constraints.maxWidth >= 900;
                    if (useRail) {
                      return Scaffold(
                        body: Row(
                          children: [
                            NavigationRail(
                              selectedIndex: viewModel.currentIndex,
                              onDestinationSelected: selectDestination,
                              labelType: NavigationRailLabelType.all,
                              groupAlignment: 0,
                              minWidth: 96,
                              destinations: [
                                for (final destination in destinations)
                                  NavigationRailDestination(
                                    icon: destination.icon,
                                    selectedIcon: destination.selectedIcon,
                                    label: Text(destination.label),
                                  ),
                              ],
                            ),
                            const VerticalDivider(width: 1),
                            Expanded(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: TabletWidthPage.maxWidth,
                                  ),
                                  child: tabStack,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Scaffold(
                      body: tabStack,
                      bottomNavigationBar: SafeArea(
                        top: false,
                        child: NavigationBar(
                          height: 76,
                          selectedIndex: viewModel.currentIndex,
                          destinations: destinations,
                          onDestinationSelected: selectDestination,
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.viewModel});

  final HomeViewModel viewModel;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String? _lastSyncedUserId;
  bool _hasRequestedBanners = false;

  Future<void> _handleNotificationsTap(String? userId) async {
    final unreadCountToHighlight = widget.viewModel.notificationUnreadCount;
    if (!mounted) {
      return;
    }
    unawaited(
      Navigator.pushNamed(
        context,
        AppRoutes.notifications,
        arguments: unreadCountToHighlight,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      await widget.viewModel.resetNotificationUnreadCount(userId);
    }
  }

  Future<void> _openRequestServiceWhatsApp() async {
    final uri = Uri.tryParse(AppConstants.supportWhatsAppUrl);
    if (uri == null) {
      return;
    }

    final didLaunch = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!didLaunch && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open WhatsApp right now.')),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final authViewModel = context.watch<AuthViewModel>();
    final userId = authViewModel.user?.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      if (_lastSyncedUserId != userId) {
        _lastSyncedUserId = userId;
        widget.viewModel.syncProductsForUser(userId);
      }

      if (!_hasRequestedBanners) {
        _hasRequestedBanners = true;
        widget.viewModel.syncBanners();
      }

      widget.viewModel.syncLatestNewsPreview();
      widget.viewModel.syncExpertCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final userId = authViewModel.user?.id;
    final viewModel = widget.viewModel;
    const sectionSpacing = 10.0;
    const sectionTitleSpacing = 10.0;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Doorsy',
                  style: TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (authViewModel.isLoggedIn)
                IconButton(
                  onPressed: () => _handleNotificationsTap(userId),
                  icon: Badge(
                    isLabelVisible: viewModel.notificationUnreadCount > 0,
                    label: Text(viewModel.notificationUnreadCount.toString()),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppTheme.seedColor,
                      size: 24,
                    ),
                  ),
                  tooltip: 'Notifications',
                )
              else
                SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => context
                        .read<HomeViewModel>()
                        .updateCurrentIndex(HomeViewModel.profileTabIndex),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          if (viewModel.banners.isNotEmpty) ...[
            _HomeBannerCarousel(
              key: ValueKey(
                viewModel.banners
                    .map((item) => '${item.imageUrl}|${item.launchUrl}')
                    .join('||'),
              ),
              banners: viewModel.banners,
            ),
            const SizedBox(height: sectionSpacing),
          ],
          if (viewModel.isLoadingProducts)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (viewModel.productsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                children: [
                  Text(
                    viewModel.productsError!,
                    style: const TextStyle(
                      color: AppTheme.secondaryTextColor,
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: () => viewModel.loadProducts(userId),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else ...[
            if (viewModel.expertCategories.isNotEmpty) ...[
              const Text(
                'Book Experts',
                style: TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: sectionTitleSpacing),
              ...viewModel.expertCategories.asMap().entries.map(
                (entry) => _ExpertCategoryCard(
                  category: entry.value,
                  colorIndex: entry.key,
                ),
              ),
              const SizedBox(height: sectionSpacing),
            ],
            if (viewModel.personalizedServices.isNotEmpty) ...[
              const Text(
                'For You',
                style: TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: sectionTitleSpacing),
              ...viewModel.personalizedServices.map(
                (service) => ServiceTile(service: service),
              ),
              const SizedBox(height: sectionSpacing),
            ],
            const _HomeSectionHeader(
              title: 'Latest News',
              actionLabel: 'View all',
              routeName: AppRoutes.latestNews,
            ),
            const SizedBox(height: sectionTitleSpacing),
            if (viewModel.isLoadingNews && viewModel.latestNews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: sectionSpacing / 2),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (viewModel.newsError != null &&
                viewModel.latestNews.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: sectionSpacing),
                child: Text(
                  viewModel.newsError!,
                  style: const TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 14,
                  ),
                ),
              )
            else if (viewModel.latestNews.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: sectionSpacing),
                child: Text(
                  'No news available right now.',
                  style: TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 14,
                  ),
                ),
              )
            else ...[
              _HomeNewsTile(
                item: viewModel.latestNews.first,
                onTap: () async {
                  final item = viewModel.latestNews.first;
                  if (item.launchUrl.isEmpty) {
                    return;
                  }
                  final uri = Uri.tryParse(item.launchUrl);
                  if (uri == null) {
                    return;
                  }
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
              const SizedBox(height: sectionSpacing),
            ],
            const Text(
              'Popular services',
              style: TextStyle(
                color: AppTheme.primaryTextColor,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: sectionTitleSpacing),
            ...viewModel.services.map(
              (service) => ServiceTile(service: service),
            ),
            const SizedBox(height: sectionSpacing),
            _RequestServiceCard(onRequestService: _openRequestServiceWhatsApp),
          ],
        ],
      ),
    );
  }
}

class _HomeBannerCarousel extends StatefulWidget {
  const _HomeBannerCarousel({super.key, required this.banners});

  final List<BannerItem> banners;

  @override
  State<_HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<_HomeBannerCarousel> {
  late final PageController _pageController;
  Timer? _autoScrollTimer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 1);
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(covariant _HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length) {
      _currentIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      _startAutoScroll();
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    if (widget.banners.length <= 1) {
      return;
    }

    _autoScrollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) {
        return;
      }

      final nextIndex = (_currentIndex + 1) % widget.banners.length;
      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final bannerHeight = constraints.maxWidth * 7 / 16;
            return SizedBox(
              height: bannerHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: widget.banners.length,
                  onPageChanged: (index) {
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final banner = widget.banners[index];
                    return InkWell(
                      onTap: () async {
                        final launchUrlText = banner.launchUrl.trim();
                        if (launchUrlText.isEmpty) {
                          return;
                        }

                        final uri = Uri.tryParse(launchUrlText);
                        if (uri == null) {
                          return;
                        }

                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      child: Container(
                        color: Colors.white,
                        child: Image.network(
                          banner.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: const Color(0xFFEAF5F9),
                              alignment: Alignment.center,
                              child: const FaIcon(
                                FontAwesomeIcons.image,
                                color: AppTheme.seedColor,
                                size: 42,
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        if (widget.banners.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(widget.banners.length, (index) {
              final isActive = index == _currentIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: isActive ? 18 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppTheme.seedColor
                      : const Color(0xFFC9DDE5),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

class _ExpertCategoryCard extends StatelessWidget {
  const _ExpertCategoryCard({required this.category, required this.colorIndex});

  static const List<List<Color>> _categoryGradients = [
    [Color(0xFFB36A14), Color(0xFFF1A43C)],
    [Color(0xFF0F7A6C), Color(0xFF49B9A9)],
    [Color(0xFF175F8A), Color(0xFF5BA9D7)],
    [Color(0xFF7B3F98), Color(0xFFC27BE0)],
  ];

  final ExpertCategoryItem category;
  final int colorIndex;

  String get _description {
    if (category.description.isNotEmpty) {
      return category.description;
    }

    return 'Book trusted experts for ${category.title}.';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.of(context).push(
            adaptivePageRoute<void>(
              builder: (_) => TabletWidthPage(
                child: ExpertCategoryScreen(
                  title: category.title,
                  categoryId: category.categoryId,
                ),
              ),
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors:
                          _categoryGradients[colorIndex %
                              _categoryGradients.length],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: _ExpertCategoryIcon(iconUrl: category.iconName),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        category.title,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _description,
                        style: const TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppTheme.secondaryTextColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpertCategoryIcon extends StatelessWidget {
  const _ExpertCategoryIcon({required this.iconUrl});

  final String iconUrl;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(iconUrl);
    final hasNetworkIcon =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');

    if (!hasNetworkIcon) {
      return const FaIcon(
        FontAwesomeIcons.userTie,
        color: Colors.white,
        size: 24,
      );
    }

    return Image.network(
      iconUrl,
      width: 28,
      height: 28,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const FaIcon(
          FontAwesomeIcons.userTie,
          color: Colors.white,
          size: 24,
        );
      },
    );
  }
}

class _HomeSectionHeader extends StatelessWidget {
  const _HomeSectionHeader({
    required this.title,
    required this.actionLabel,
    required this.routeName,
  });

  final String title;
  final String actionLabel;
  final String routeName;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pushNamed(context, routeName),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.seedColor,
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 0),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            actionLabel,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _RequestServiceCard extends StatelessWidget {
  const _RequestServiceCard({required this.onRequestService});

  final VoidCallback onRequestService;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: AppTheme.cardShadowColor,
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Can't find what you need?",
            style: TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'We offer 50+ services not listed here.\nTell us your requirement and we\'ll handle it for you.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: onRequestService,
              icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 20),
              label: const Text(
                'Request Service',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.seedColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeNewsTile extends StatelessWidget {
  const _HomeNewsTile({required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  String _formatDate(String value) {
    if (value.trim().isEmpty) {
      return '';
    }

    final dateTime = DateTime.tryParse(value);
    if (dateTime == null) {
      return value;
    }

    final local = dateTime.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = _formatDate(item.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _HomeNewsImage(imageUrl: item.imageUrl),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (formattedDate.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeNewsImage extends StatelessWidget {
  const _HomeNewsImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return const SizedBox(
        width: 56,
        height: 56,
        child: Icon(
          Icons.campaign_rounded,
          color: AppTheme.seedColor,
          size: 24,
        ),
      );
    }

    return Image.network(
      imageUrl,
      width: 56,
      height: 56,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox(
          width: 56,
          height: 56,
          child: Icon(
            Icons.campaign_rounded,
            color: AppTheme.seedColor,
            size: 24,
          ),
        );
      },
    );
  }
}

class InfoTab extends StatelessWidget {
  const InfoTab({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final FaIconData icon;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x120B6E8A),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 86,
                  height: 86,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppTheme.seedColor, AppTheme.splashLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: FaIcon(icon, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.profile),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SupportTab extends StatefulWidget {
  const SupportTab({super.key});

  @override
  State<SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends State<SupportTab>
    with RefreshDebounceMixin<SupportTab> {
  static const String _documentsBucket = 'documents';
  static const Duration _tabClickRefreshDebounce = Duration(minutes: 1);
  List<Map<String, dynamic>> _requirements = const [];
  HomeViewModel? _homeViewModel;
  String? _lastUserId;
  int? _lastIndex;
  DateTime? _lastTabClickRefreshAt;
  bool _hasAutoLoaded = false;
  bool _isLoading = false;
  Object? _error;
  final ValueNotifier<bool> _requirementPaymentFlowLoading =
      ValueNotifier<bool>(false);
  _PendingRequirementPaymentPayload? _pendingRequirementPayment;
  late final PaymentFlowCoordinator<_PendingRequirementPaymentPayload>
  _paymentFlowCoordinator =
      PaymentFlowCoordinator<_PendingRequirementPaymentPayload>(
        paymentFlowLoading: _requirementPaymentFlowLoading,
        pendingGetter: () => _pendingRequirementPayment,
        pendingSetter: (pending) => _pendingRequirementPayment = pending,
        gatewayOrderIdResolver: (pending) => pending.gatewayOrderId,
        onPaymentConfirmed: (pending, transactionId) {
          return _markRequirementPaid(pending, transactionId);
        },
        showStatusDialog:
            ({required title, required message, required isSuccess}) =>
                _showRequirementPaymentStatusDialog(
                  title: title,
                  message: message,
                  isSuccess: isSuccess,
                ),
        startFailureLogLabel: 'Requirement payment start failed',
        razorpayVerificationFailureLogLabel:
            'Requirement Razorpay verification failed',
        externalWalletLogLabel: 'Requirement Razorpay external wallet selected',
        successTitle: 'Payment Successful',
        successMessage: 'Your payment has been recorded successfully.',
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _homeViewModel ??= context.read<HomeViewModel>();
  }

  Future<_RequirementPaymentContext> _fetchRequirementPaymentContext(
    String orderId,
  ) async {
    final client = Supabase.instance.client;

    final orderResponse = await client
        .from('orders')
        .select(
          'order_id, product_id, product_name, applicant_name, phone, is_others, support_phone',
        )
        .eq('order_id', orderId)
        .single();
    final order = Map<String, dynamic>.from(orderResponse);

    final productId = (order['product_id'] ?? '').toString();
    if (productId.isEmpty) {
      throw Exception('Product not found for this order.');
    }

    final productResponse = await client
        .from('products')
        .select('product_id, product_name, product_name_hindi, amount')
        .eq('product_id', productId)
        .single();
    final product = Map<String, dynamic>.from(productResponse);

    final amountValue = product['amount'];
    final amount = num.tryParse(amountValue?.toString().trim() ?? '') ?? 0;
    final title =
        (product['product_name'] ?? order['product_name'] ?? 'Service')
            .toString();
    final description = (product['product_name_hindi'] ?? '').toString().trim();

    return _RequirementPaymentContext(
      service: ServiceItem(
        productId: productId,
        title: title,
        description: description,
        icon: FontAwesomeIcons.moneyBill,
        colors: const [AppTheme.seedColor, AppTheme.splashLight],
      ),
      applicantName: (order['applicant_name'] ?? '').toString(),
      phone: (order['phone'] ?? '').toString(),
      isMine: !(order['is_others'] == true),
      supportPhone: (order['support_phone'] ?? '').toString().trim().isEmpty
          ? null
          : (order['support_phone'] ?? '').toString(),
      totalChargeValue: amount,
      totalChargeText: _formatRequirementAmount(amountValue),
    );
  }

  String _formatRequirementAmount(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) {
      return '--';
    }

    final number = num.tryParse(text);
    if (number == null) {
      return text;
    }

    if (number <= 0) {
      return 'Free';
    }

    if (number == number.roundToDouble()) {
      return '\u20b9${number.toInt()}';
    }

    return '\u20b9${number.toStringAsFixed(2)}';
  }

  Future<void> _markRequirementPaid(
    _PendingRequirementPaymentPayload pendingPayment,
    String transactionId,
  ) async {
    final client = Supabase.instance.client;

    await client
        .from('orders')
        .update({'fee': pendingPayment.fee, 'transaction_id': transactionId})
        .eq('order_id', pendingPayment.orderId);

    await client
        .from('requirements')
        .update({'is_fixed': true})
        .eq('requirement_id', pendingPayment.requirementId);
  }

  Future<void> _showRequirementPaymentStatusDialog({
    required String title,
    required String message,
    required bool isSuccess,
  }) async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !isSuccess,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isSuccess
                          ? const [Color(0xFF239D55), Color(0xFF53C87B)]
                          : const [Color(0xFFD24B4B), Color(0xFFE88888)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Icon(
                    isSuccess ? Icons.check_rounded : Icons.close_rounded,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.secondaryTextColor,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      if (isSuccess) {
                        context.read<HomeViewModel>().requestOrdersRefresh();
                        Navigator.of(context).pop(true);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      isSuccess ? 'Done' : 'Close',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startRequirementPaidCheckout({
    required String orderId,
    required String userId,
    required String applicantName,
    required String phone,
    required num payableAmount,
  }) async {
    final pendingPayment = _pendingRequirementPayment;
    if (pendingPayment == null) {
      throw Exception('Payment context is missing.');
    }

    await _paymentFlowCoordinator.startCheckout(
      userId: userId,
      applicantName: applicantName,
      phone: phone,
      payableAmount: payableAmount,
      customerEmail: Supabase.instance.client.auth.currentUser?.email,
      appOrderId: orderId,
      createPendingPayment: (gatewayOrderId) {
        return pendingPayment.copyWith(
          fee: payableAmount,
          gatewayOrderId: gatewayOrderId,
        );
      },
    );
  }

  Future<List<Map<String, dynamic>>> _fetchRequirements(String userId) async {
    final response = await Supabase.instance.client
        .from('requirements')
        .select('''
          requirement_id,
          requirement_name,
          requirement_desc,
          requirement_type,
          order_id,
          orders (
            order_id,
            applicant_name,
            product_name
          )
        ''')
        .eq('user_id', userId)
        .or('is_fixed.is.false,is_fixed.is.null')
        .order('requirement_id');

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _loadRequirements(String userId) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final items = await _fetchRequirements(userId);
      if (!mounted) {
        return;
      }

      setState(() {
        _requirements = items;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadRequirementsFromTabClick(String userId) async {
    if (_isLoading) {
      return;
    }

    final now = DateTime.now();
    final lastRefreshAt = _lastTabClickRefreshAt;
    if (lastRefreshAt != null &&
        now.difference(lastRefreshAt) < _tabClickRefreshDebounce) {
      return;
    }

    _lastTabClickRefreshAt = now;
    _hasAutoLoaded = true;
    await _loadRequirements(userId);
  }

  void _scheduleLoad(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadRequirements(userId);
    });
  }

  Future<void> _submitTextRequirement({
    required Map<String, dynamic> requirement,
    required String textValue,
  }) async {
    final client = Supabase.instance.client;
    final requirementId = requirement['requirement_id'];
    final orderId = (requirement['order_id'] ?? '').toString();
    final requirementName = (requirement['requirement_name'] ?? 'Requirement')
        .toString();
    final userId = client.auth.currentUser?.id;
    final trimmedValue = textValue.trim();

    if (trimmedValue.isEmpty || userId == null || userId.isEmpty) {
      return;
    }

    final vaultResponse = await client
        .from('vault')
        .insert({
          'user_id': userId,
          'name': requirementName,
          'value': trimmedValue,
          'type': 'text',
        })
        .select('id')
        .single();

    final vaultDocumentId = vaultResponse['id'];
    if (vaultDocumentId == null) {
      throw Exception('Unable to save text in vault.');
    }

    await client.from('documents').insert({
      'order_id': orderId,
      'vault_document_id': vaultDocumentId,
    });

    await client
        .from('requirements')
        .update({'is_fixed': true})
        .eq('requirement_id', requirementId);

    if (!mounted) {
      return;
    }

    setState(() {
      _requirements = _requirements
          .where((item) => item['requirement_id'] != requirementId)
          .toList(growable: false);
    });
  }

  Future<PlatformFile?> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        withData: true,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      if (result == null || result.files.isEmpty) {
        return null;
      }
      return result.files.single;
    } on MissingPluginException catch (error) {
      AppLogger.log('Requirement file picker missing plugin: $error');
      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );
        if (result == null || result.files.isEmpty) {
          return null;
        }
        return result.files.single;
      } on MissingPluginException catch (fallbackError) {
        AppLogger.log(
          'Requirement fallback file picker missing plugin: $fallbackError',
        );
        return null;
      }
    } catch (error) {
      AppLogger.log('Requirement file pick failed: $error');
      return null;
    }
  }

  Future<Uint8List> _readFileBytes(PlatformFile file) async {
    return readPlatformFileBytes(
      file,
      failureMessage: 'Unable to read selected file.',
    );
  }

  String _buildStoragePath(String userId, String fileName) {
    final sanitizedFileName = fileName.replaceAll(
      RegExp(r'[^A-Za-z0-9._-]'),
      '_',
    );
    return '$userId/vault/${DateTime.now().millisecondsSinceEpoch}_$sanitizedFileName';
  }

  String _contentTypeForFileName(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _submitFileRequirement({
    required Map<String, dynamic> requirement,
    required PlatformFile selectedFile,
  }) async {
    final client = Supabase.instance.client;
    final requirementId = requirement['requirement_id'];
    final orderId = (requirement['order_id'] ?? '').toString();
    final requirementName = (requirement['requirement_name'] ?? 'Requirement')
        .toString();
    final userId = client.auth.currentUser?.id;
    if (orderId.isEmpty || userId == null || userId.isEmpty) {
      throw Exception('Unable to submit file requirement.');
    }

    final fileBytes = await _readFileBytes(selectedFile);
    final storagePath = _buildStoragePath(userId, selectedFile.name);

    await client.storage
        .from(_documentsBucket)
        .uploadBinary(
          storagePath,
          fileBytes,
          fileOptions: FileOptions(
            contentType: _contentTypeForFileName(selectedFile.name),
          ),
        );

    final vaultResponse = await client
        .from('vault')
        .insert({
          'user_id': userId,
          'name': requirementName,
          'value': storagePath,
          'type': 'file',
        })
        .select('id')
        .single();

    final vaultDocumentId = vaultResponse['id'];
    if (vaultDocumentId == null) {
      throw Exception('Unable to save file in vault.');
    }

    await client.from('documents').insert({
      'order_id': orderId,
      'vault_document_id': vaultDocumentId,
    });

    await client
        .from('requirements')
        .update({'is_fixed': true})
        .eq('requirement_id', requirementId);

    if (!mounted) {
      return;
    }

    setState(() {
      _requirements = _requirements
          .where((item) => item['requirement_id'] != requirementId)
          .toList(growable: false);
    });
  }

  Future<void> _handleRequirementAction(
    BuildContext context,
    Map<String, dynamic> requirement,
  ) async {
    final requirementName = (requirement['requirement_name'] ?? 'Requirement')
        .toString();
    final requirementDescription =
        (requirement['requirement_desc'] ??
                'Provide the requested document to continue.')
            .toString();
    final requirementType = (requirement['requirement_type'] ?? 'file')
        .toString()
        .trim()
        .toLowerCase();
    final parentContext = context;

    if (requirementType == 'pay') {
      final orderId = (requirement['order_id'] ?? '').toString();
      if (orderId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to start payment for this requirement.'),
            ),
          );
        }
        return;
      }

      if (!PaymentGatewayConfig.hasLoaded) {
        await PaymentGatewayConfig.initialize();
      }

      if (!kIsWeb && !PaymentGatewayConfig.hasConfiguredGateway) {
        if (mounted && parentContext.mounted) {
          ScaffoldMessenger.of(parentContext).showSnackBar(
            const SnackBar(
              content: Text('Payment gateway is not configured right now.'),
            ),
          );
        }
        return;
      }

      try {
        final paymentContext = await _fetchRequirementPaymentContext(orderId);
        if (!mounted || !parentContext.mounted) {
          return;
        }

        _pendingRequirementPayment = _PendingRequirementPaymentPayload(
          requirementId: requirement['requirement_id'],
          orderId: orderId,
          fee: paymentContext.totalChargeValue,
        );
        _paymentFlowCoordinator.configureCallbacks();

        final didPay = await Navigator.of(parentContext).push<bool>(
          adaptivePageRoute<bool>(
            builder: (_) => TabletWidthPage(
              child: PaymentSummaryScreen(
                orderId: orderId,
                service: paymentContext.service,
                applicantName: paymentContext.applicantName,
                phone: paymentContext.phone,
                isMine: paymentContext.isMine,
                supportPhone: paymentContext.supportPhone,
                totalChargeText: paymentContext.totalChargeText,
                totalChargeValue: paymentContext.totalChargeValue,
                paymentFlowLoading: _requirementPaymentFlowLoading,
                startPaidCheckout: _startRequirementPaidCheckout,
              ),
            ),
          ),
        );

        if (!mounted || didPay != true) {
          return;
        }

        setState(() {
          _requirements = _requirements
              .where(
                (item) =>
                    item['requirement_id'] != requirement['requirement_id'],
              )
              .toList(growable: false);
        });
      } catch (error) {
        AppLogger.log('Requirement payment flow failed: $error');
        if (mounted && parentContext.mounted) {
          ScaffoldMessenger.of(parentContext).showSnackBar(
            const SnackBar(
              content: Text('Unable to load payment details right now.'),
            ),
          );
        }
      } finally {
        _pendingRequirementPayment = null;
        _requirementPaymentFlowLoading.value = false;
        _paymentFlowCoordinator.clearCallbacks();
      }
      return;
    }

    PlatformFile? selectedFile;
    final textController = TextEditingController();
    bool isSubmitting = false;
    String? errorMessage;
    bool didSubmit = false;

    await showDialog<void>(
      context: parentContext,
      barrierDismissible: !isSubmitting,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> handleSelectDocument() async {
              final file = await _pickFile();
              if (file == null) {
                return;
              }
              setDialogState(() {
                selectedFile = file;
                errorMessage = null;
              });
            }

            Future<void> handleSubmit() async {
              if (requirementType == 'text') {
                if (textController.text.trim().isEmpty) {
                  setDialogState(() {
                    errorMessage = 'Please enter the requested text.';
                  });
                  return;
                }
              } else if (selectedFile == null) {
                setDialogState(() {
                  errorMessage = 'Please upload a file for this requirement.';
                });
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                errorMessage = null;
              });

              try {
                if (requirementType == 'text') {
                  await _submitTextRequirement(
                    requirement: requirement,
                    textValue: textController.text,
                  );
                } else {
                  await _submitFileRequirement(
                    requirement: requirement,
                    selectedFile: selectedFile!,
                  );
                }

                didSubmit = true;
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              } catch (error) {
                setDialogState(() {
                  isSubmitting = false;
                  errorMessage =
                      'Unable to submit right now. Please try again.';
                });
              }
            }

            final selectedName = selectedFile?.name ?? 'Document';

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      requirementName,
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      requirementDescription,
                      style: const TextStyle(
                        color: AppTheme.secondaryTextColor,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (requirementType == 'text') ...[
                      TextField(
                        controller: textController,
                        maxLines: 5,
                        enabled: !isSubmitting,
                        decoration: InputDecoration(
                          labelText: 'Text Value',
                          alignLabelWithHint: true,
                          filled: true,
                          fillColor: const Color(0xFFF4FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ] else ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: isSubmitting ? null : handleSelectDocument,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.seedColor,
                            side: const BorderSide(color: AppTheme.seedColor),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            // selectedDocument == null
                            //     ? 'Select from Secure Vault'
                            //     : 'Change selected document',
                            selectedFile == null
                                ? 'Upload'
                                : 'Change uploaded file',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (selectedFile != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6FBFD),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFDCEBF1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Selected file',
                                style: TextStyle(
                                  color: AppTheme.secondaryTextColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                selectedName,
                                style: const TextStyle(
                                  color: AppTheme.primaryTextColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Color(0xFFB3261E),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.of(dialogContext).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.secondaryTextColor,
                              side: const BorderSide(color: Color(0xFFDCEBF1)),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isSubmitting ? null : handleSubmit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.seedColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Submit',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (didSubmit && mounted && parentContext.mounted) {
      ScaffoldMessenger.of(parentContext).showSnackBar(
        SnackBar(content: Text('$requirementName submitted successfully.')),
      );
    }

    textController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    homeViewModel.registerSupportRefreshAction(() async {
      if (!mounted) {
        return;
      }
      final currentUserId = context.read<AuthViewModel>().user?.id;
      if (currentUserId == null || currentUserId.isEmpty) {
        return;
      }
      await _loadRequirementsFromTabClick(currentUserId);
    });

    if (userId == null || userId.isEmpty) {
      _requirements = const [];
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _lastTabClickRefreshAt = null;
      _hasAutoLoaded = false;
      _isLoading = false;
      _error = null;
      homeViewModel.clearSupportRefreshAction();
      return const InfoTab(
        title: 'Requests',
        subtitle: 'Sign in to view and upload pending requirements.',
        icon: FontAwesomeIcons.borderAll,
      );
    }

    if (_lastUserId != userId) {
      _requirements = const [];
      _error = null;
      _hasAutoLoaded = false;
      _lastTabClickRefreshAt = null;
      _lastUserId = userId;
    }

    final isSupportActive =
        homeViewModel.currentIndex == HomeViewModel.supportTabIndex;
    final shouldLoad =
        isSupportActive &&
        !_hasAutoLoaded &&
        _lastIndex != HomeViewModel.supportTabIndex;

    if (shouldLoad) {
      _hasAutoLoaded = true;
      _scheduleLoad(userId);
    }
    _lastIndex = homeViewModel.currentIndex;

    return SafeArea(
      child: _TabletContent(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Requests',
                        style: TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _isLoading || isRefreshDebouncing
                          ? null
                          : () => runDebouncedRefresh(
                              () => _loadRequirements(userId),
                            ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppTheme.seedColor,
                      ),
                      tooltip: 'Refresh requests',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _requirements.isEmpty
                    ? _SupportStateView(
                        isLoading: _isLoading,
                        hasError: _error != null,
                      )
                    : ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: _requirements.length,
                        itemBuilder: (context, index) {
                          final requirement = _requirements[index];
                          return _RequirementTile(
                            requirement: requirement,
                            onAction: () =>
                                _handleRequirementAction(context, requirement),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _homeViewModel?.clearSupportRefreshAction();
    _paymentFlowCoordinator.clearCallbacks();
    _requirementPaymentFlowLoading.dispose();
    super.dispose();
  }
}

class _RequirementPaymentContext {
  const _RequirementPaymentContext({
    required this.service,
    required this.applicantName,
    required this.phone,
    required this.isMine,
    required this.supportPhone,
    required this.totalChargeText,
    required this.totalChargeValue,
  });

  final ServiceItem service;
  final String applicantName;
  final String phone;
  final bool isMine;
  final String? supportPhone;
  final String totalChargeText;
  final num totalChargeValue;
}

class _PendingRequirementPaymentPayload {
  const _PendingRequirementPaymentPayload({
    required this.requirementId,
    required this.orderId,
    required this.fee,
    this.gatewayOrderId,
  });

  final Object requirementId;
  final String orderId;
  final num fee;
  final String? gatewayOrderId;

  _PendingRequirementPaymentPayload copyWith({
    Object? requirementId,
    String? orderId,
    num? fee,
    String? gatewayOrderId,
  }) {
    return _PendingRequirementPaymentPayload(
      requirementId: requirementId ?? this.requirementId,
      orderId: orderId ?? this.orderId,
      fee: fee ?? this.fee,
      gatewayOrderId: gatewayOrderId ?? this.gatewayOrderId,
    );
  }
}

class _SupportStateView extends StatelessWidget {
  const _SupportStateView({required this.isLoading, required this.hasError});

  final bool isLoading;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (hasError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load requirements right now.',
            style: TextStyle(color: AppTheme.secondaryTextColor, fontSize: 15),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No pending requirements at the moment.',
          style: TextStyle(color: AppTheme.secondaryTextColor, fontSize: 15),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  const _RequirementTile({required this.requirement, required this.onAction});

  final Map<String, dynamic> requirement;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final order = requirement['orders'] as Map<String, dynamic>?;
    final requirementName = (requirement['requirement_name'] ?? 'Requirement')
        .toString();
    final productName = (order?['product_name'] ?? 'Unknown Product')
        .toString();
    final applicantName = (order?['applicant_name'] ?? 'Unknown Applicant')
        .toString();
    final requirementDesc =
        (requirement['requirement_desc'] ?? 'No description available.')
            .toString();
    final requirementType = (requirement['requirement_type'] ?? 'file')
        .toString()
        .trim()
        .toLowerCase();
    final actionLabel = requirementType == 'text'
        ? 'Fix'
        : requirementType == 'pay'
        ? 'Pay'
        : 'Add';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: AppTheme.cardShadowColor,
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  requirementName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.primaryTextColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: onAction,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.seedColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    minimumSize: const Size(92, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            productName,
            style: const TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            applicantName,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            requirementDesc,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  static const List<List<Color>> _chatCategoryGradients = [
    [AppTheme.seedColor, Color(0xFF63A8DA)],
    [Color(0xFF0F7A6C), Color(0xFF49B9A9)],
    [Color(0xFFB36A14), Color(0xFFF1A43C)],
    [Color(0xFF7B3F98), Color(0xFFC27BE0)],
    [Color(0xFFB83F5A), Color(0xFFF0718B)],
    [Color(0xFF52632E), Color(0xFF9BAF59)],
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final homeViewModel = context.read<HomeViewModel>();
      final userId = context.read<AuthViewModel>().user?.id;
      homeViewModel.syncExpertCategories();
      homeViewModel.syncChatPreviews(userId);
    });
  }

  String _chatCategoryLabel(String title) {
    final trimmedTitle = title
        .replaceAll(RegExp(r'\bspecialist\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (trimmedTitle.isEmpty) {
      return 'Chat';
    }

    return trimmedTitle;
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;
    final categories = homeViewModel.expertCategories
        .where((category) => category.categoryId.isNotEmpty)
        .toList(growable: false);

    if (userId == null || userId.isEmpty) {
      return const InfoTab(
        title: 'Chat',
        subtitle: 'Sign in to view and send messages.',
        icon: FontAwesomeIcons.comment,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      context.read<HomeViewModel>().syncChatPreviews(userId);
    });

    return SafeArea(
      child: _TabletContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Chats',
                style: TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _ChatListTile(
              title: 'General Query',
              preview: homeViewModel.chatPreviewForCategory(null),
              unreadCount: homeViewModel.chatUnreadCountForCategory(null),
              userId: userId,
              iconUrl: '',
              colors: _chatCategoryGradients.first,
              onTap: () async {
                await Navigator.of(context).push(
                  adaptivePageRoute<void>(
                    builder: (_) => TabletWidthPage(
                      child: ChatConversationScreen(
                        title: 'General Query',
                        userId: userId,
                        categoryId: null,
                        iconUrl: '',
                        colors: _chatCategoryGradients.first,
                      ),
                    ),
                  ),
                );
                if (!context.mounted) {
                  return;
                }
                await homeViewModel.loadChatUnreadCount(userId);
                await homeViewModel.loadChatPreviews(userId);
              },
            ),
            ...categories.asMap().entries.map((entry) {
              final category = entry.value;
              final colors =
                  _chatCategoryGradients[(entry.key + 1) %
                      _chatCategoryGradients.length];
              return _ChatListTile(
                title: _chatCategoryLabel(category.title),
                preview: homeViewModel.chatPreviewForCategory(
                  category.categoryId,
                ),
                unreadCount: homeViewModel.chatUnreadCountForCategory(
                  category.categoryId,
                ),
                userId: userId,
                iconUrl: category.iconName,
                colors: colors,
                onTap: () async {
                  await Navigator.of(context).push(
                    adaptivePageRoute<void>(
                      builder: (_) => TabletWidthPage(
                        child: ChatConversationScreen(
                          title: _chatCategoryLabel(category.title),
                          userId: userId,
                          categoryId: category.categoryId,
                          iconUrl: category.iconName,
                          colors: colors,
                        ),
                      ),
                    ),
                  );
                  if (!context.mounted) {
                    return;
                  }
                  await homeViewModel.loadChatUnreadCount(userId);
                  await homeViewModel.loadChatPreviews(userId);
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.title,
    required this.userId,
    required this.categoryId,
    required this.iconUrl,
    required this.colors,
  });

  final String title;
  final String userId;
  final String? categoryId;
  final String iconUrl;
  final List<Color> colors;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen>
    with RefreshDebounceMixin<ChatConversationScreen>, WidgetsBindingObserver {
  static const int _pageSize = 10;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, dynamic>> _messages = [];
  String? _conversationId;
  String? _subscribedConversationId;
  RealtimeChannel? _chatChannel;
  HomeViewModel? _homeViewModel;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSending = false;
  bool _hasMoreMessages = true;
  Object? _error;
  bool _hasResetUnreadForActiveSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        return;
      }
      final homeViewModel = context.read<HomeViewModel>();
      _homeViewModel = homeViewModel;
      homeViewModel.registerActiveChat(widget.userId, widget.categoryId);
      _markChatRead(homeViewModel, widget.userId);
      _loadMessages(widget.userId, categoryId: widget.categoryId, reset: true);
    });
  }

  Future<String?> _fetchConversationId(
    String userId,
    String? categoryId,
  ) async {
    try {
      var query = Supabase.instance.client
          .from('conversations')
          .select('conversation_id')
          .eq('user_id', userId);
      query = categoryId == null || categoryId.isEmpty
          ? query.filter('category_id', 'is', null)
          : query.eq('category_id', categoryId);
      final response = await query.maybeSingle();

      final conversationId = (response?['conversation_id'] ?? '')
          .toString()
          .trim();
      return conversationId.isEmpty ? null : conversationId;
    } catch (error) {
      AppLogger.log('Conversation lookup failed: $error');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchMessagesPage(
    String conversationId, {
    required int from,
    required int to,
  }) async {
    try {
      final response = await Supabase.instance.client
          .from('chats')
          .select('message_id, conversation_id, message, sender_id, created_at')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: false)
          .range(from, to);

      return List<Map<String, dynamic>>.from(response).reversed.toList();
    } catch (error) {
      AppLogger.log('Chat fetch failed: $error');
      rethrow;
    }
  }

  String _messageId(Map<String, dynamic> message) {
    return (message['message_id'] ?? '').toString();
  }

  bool _hasMessage(String messageId) {
    if (messageId.isEmpty) {
      return false;
    }

    return _messages.any((message) => _messageId(message) == messageId);
  }

  void _appendMessage(Map<String, dynamic> message) {
    final messageId = _messageId(message);
    if (_hasMessage(messageId)) {
      return;
    }

    setState(() {
      _messages.add(message);
    });
    _scrollToBottom();
  }

  Future<void> _removeChatChannel() async {
    final channel = _chatChannel;
    _chatChannel = null;
    _subscribedConversationId = null;

    if (channel == null) {
      return;
    }

    try {
      await Supabase.instance.client.removeChannel(channel);
    } catch (error) {
      AppLogger.log('Chat realtime channel remove failed: $error');
    }
  }

  void _subscribeToChat(String conversationId) {
    if (_subscribedConversationId == conversationId) {
      return;
    }

    unawaited(_removeChatChannel());
    _subscribedConversationId = conversationId;
    _chatChannel = Supabase.instance.client
        .channel('chat_$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chats',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            if (!mounted) {
              return;
            }

            final message = Map<String, dynamic>.from(payload.newRecord);
            if ((message['conversation_id'] ?? '').toString() !=
                conversationId) {
              return;
            }

            _appendMessage(message);

            final homeViewModel = context.read<HomeViewModel>();
            final senderId = (message['sender_id'] ?? '').toString().trim();
            if (senderId == widget.userId) {
              return;
            }

            unawaited(
              homeViewModel.resetChatUnreadCount(
                widget.userId,
                categoryId: widget.categoryId,
                filterByCategory: true,
              ),
            );
          },
        )
        .subscribe((status, error) {
          AppLogger.log(
            'Chat realtime $conversationId status: $status'
            '${error == null ? '' : ', error: $error'}',
          );
        });
  }

  Future<void> _loadMessages(
    String userId, {
    required String? categoryId,
    bool reset = false,
  }) async {
    if ((_isLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _error = null;
        _hasMoreMessages = true;
        _messages.clear();
      });
    } else {
      if (!_hasMoreMessages) {
        return;
      }
      setState(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    try {
      final conversationId =
          _conversationId ?? await _fetchConversationId(userId, categoryId);
      _conversationId = conversationId;
      if (conversationId == null) {
        if (reset && mounted) {
          setState(() {
            _messages.clear();
            _hasMoreMessages = false;
          });
        }
        return;
      }

      _subscribeToChat(conversationId);
      final from = _messages.length;
      final to = from + _pageSize - 1;
      final items = await _fetchMessagesPage(
        conversationId,
        from: from,
        to: to,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        if (reset) {
          _messages
            ..clear()
            ..addAll(items);
        } else {
          _messages.insertAll(0, items);
        }
        _hasMoreMessages = items.length == _pageSize;
      });

      if (reset && items.isNotEmpty) {
        _scrollToBottom();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _ensureConversation(
    String userId,
    String? categoryId,
  ) async {
    var query = Supabase.instance.client
        .from('conversations')
        .select('conversation_id, support_unread')
        .eq('user_id', userId);
    query = categoryId == null || categoryId.isEmpty
        ? query.filter('category_id', 'is', null)
        : query.eq('category_id', categoryId);
    final existingConversation = await query.maybeSingle();

    if (existingConversation != null) {
      final conversation = Map<String, dynamic>.from(existingConversation);
      final conversationId = (conversation['conversation_id'] ?? '').toString();
      if (conversationId.isNotEmpty) {
        _conversationId = conversationId;
        _subscribeToChat(conversationId);
      }
      return conversation;
    }

    final createdConversation = await Supabase.instance.client
        .from('conversations')
        .insert({
          'user_id': userId,
          'category_id': categoryId,
          'user_unread': 0,
          'support_unread': 0,
          'modified_at': DateTime.now().toIso8601String(),
        })
        .select('conversation_id, support_unread')
        .single();

    final conversation = Map<String, dynamic>.from(createdConversation);
    final conversationId = (conversation['conversation_id'] ?? '').toString();
    if (conversationId.isNotEmpty) {
      _conversationId = conversationId;
      _subscribeToChat(conversationId);
    }
    return conversation;
  }

  Future<void> _updateConversationAfterSend(
    String conversationId,
    String userId,
    String messageId,
    int currentSupportUnread,
  ) async {
    try {
      final modifiedAt = DateTime.now().toIso8601String();

      await Supabase.instance.client
          .from('conversations')
          .update({
            'message_id': messageId,
            'support_unread': currentSupportUnread + 1,
            'modified_at': modifiedAt,
          })
          .eq('conversation_id', conversationId)
          .eq('user_id', userId);
    } catch (error) {
      AppLogger.log('Conversation update failed: $error');
    }
  }

  void _markChatRead(HomeViewModel homeViewModel, String userId) {
    if (_hasResetUnreadForActiveSession) {
      return;
    }

    _hasResetUnreadForActiveSession = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      homeViewModel.resetChatUnreadCount(
        userId,
        categoryId: widget.categoryId,
        filterByCategory: true,
      );
    });
  }

  Future<void> _refreshAfterResume() async {
    if (!mounted) {
      return;
    }

    final homeViewModel = context.read<HomeViewModel>();

    await _removeChatChannel();
    if (!mounted) {
      return;
    }

    _hasResetUnreadForActiveSession = false;
    _markChatRead(homeViewModel, widget.userId);
    await _loadMessages(
      widget.userId,
      categoryId: widget.categoryId,
      reset: true,
    );
  }

  Future<List<String>> _fetchAdminIdsForCategory(String? categoryId) async {
    final normalizedCategoryId = (categoryId ?? '').trim();
    if (normalizedCategoryId.isEmpty) {
      return const [];
    }

    try {
      final response = await Supabase.instance.client
          .from('admins')
          .select('admin_id')
          .eq('category_id', normalizedCategoryId);

      final rows = List<Map<String, dynamic>>.from(response);
      final ids = rows
          .map((row) => (row['admin_id'] ?? '').toString().trim())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList(growable: false);
      return ids;
    } catch (error) {
      AppLogger.log('Admin lookup failed: $error');
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _fetchAdminFcmTokenStatuses(
    List<String> adminIds,
  ) async {
    if (adminIds.isEmpty) {
      return const [];
    }

    try {
      final response = await Supabase.instance.client
          .from('fcmtokens')
          .select('fcmtoken, is_active')
          .inFilter('user_id', adminIds);

      return List<Map<String, dynamic>>.from(response);
    } catch (error) {
      AppLogger.log('Admin FCM token fetch failed: $error');
      return const [];
    }
  }

  Future<void> _notifyAdminIfInactive(String? categoryId, String title) async {
    final adminIds = await _fetchAdminIdsForCategory(categoryId);
    if (adminIds.isEmpty) {
      return;
    }

    final tokenRows = await _fetchAdminFcmTokenStatuses(adminIds);
    final tokens = tokenRows
        .where((row) => row['is_active'] != true)
        .map((row) => (row['fcmtoken'] ?? '').toString().trim())
        .where((token) => token.isNotEmpty)
        .toSet()
        .toList(growable: false);

    if (tokens.isEmpty) {
      return;
    }

    for (final token in tokens) {
      try {
        await Supabase.instance.client.functions.invoke(
          AppConstants.sendNotification,
          body: {'token': token, 'title': title},
        );
      } catch (error) {
        AppLogger.log('Send notification failed: $error');
      }
    }
  }

  Future<void> _sendMessage() async {
    if (PaymentGatewayConfig.isChatSendingDisabled) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Feature is disabled for now. Will be activated soon.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending) {
      return;
    }

    final categoryId = widget.categoryId;

    setState(() {
      _isSending = true;
    });

    try {
      final conversation = await _ensureConversation(widget.userId, categoryId);
      final conversationId = (conversation['conversation_id'] ?? '').toString();
      final currentSupportUnread =
          int.tryParse((conversation['support_unread'] ?? 0).toString()) ?? 0;

      final insertedMessage = await Supabase.instance.client
          .from('chats')
          .insert({
            'conversation_id': conversationId,
            'sender_id': widget.userId,
            'message': message,
          })
          .select('message_id, conversation_id, message, sender_id, created_at')
          .single();

      final messageId = (insertedMessage['message_id'] ?? '').toString();
      if (messageId.isNotEmpty && conversationId.isNotEmpty) {
        await _updateConversationAfterSend(
          conversationId,
          widget.userId,
          messageId,
          currentSupportUnread,
        );
      }

      if (!mounted) {
        return;
      }

      _messageController.clear();
      _appendMessage(Map<String, dynamic>.from(insertedMessage));
      unawaited(_notifyAdminIfInactive(categoryId, message));
    } catch (error) {
      AppLogger.log('Chat send failed: $error');
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to send message'),
          duration: Duration(seconds: 1),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }

    unawaited(_refreshAfterResume());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeViewModel?.clearActiveChat(widget.userId, widget.categoryId);
    unawaited(_removeChatChannel());
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  String _chatTitle(String title) {
    final trimmedTitle = title
        .replaceAll(RegExp(r'\bspecialist\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (trimmedTitle.isEmpty) {
      return 'Chat';
    }

    return trimmedTitle;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isChatSendingDisabled = PaymentGatewayConfig.isChatSendingDisabled;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: widget.colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: _ExpertCategoryIcon(iconUrl: widget.iconUrl),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(_chatTitle(widget.title))),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _isLoading || isRefreshDebouncing
                ? null
                : () => runDebouncedRefresh(
                    () => _loadMessages(
                      widget.userId,
                      categoryId: widget.categoryId,
                      reset: true,
                    ),
                  ),
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.seedColor),
            tooltip: 'Refresh chat',
          ),
        ],
      ),
      body: SafeArea(
        child: _TabletContent(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
            child: Column(
              children: [
                Expanded(
                  child: _messages.isEmpty
                      ? _ChatStateView(
                          isLoading: _isLoading,
                          hasError: _error != null,
                          emptyMessage: 'No messages yet.',
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.only(top: 4, bottom: 12),
                          itemCount:
                              _messages.length + (_hasMoreMessages ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (_hasMoreMessages && index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Center(
                                  child: TextButton(
                                    onPressed: _isLoadingMore
                                        ? null
                                        : () {
                                            _loadMessages(
                                              widget.userId,
                                              categoryId: widget.categoryId,
                                            );
                                          },
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text(
                                            'Load more',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
                                ),
                              );
                            }

                            final messageIndex = _hasMoreMessages
                                ? index - 1
                                : index;
                            final message = _messages[messageIndex];
                            final isReceived =
                                (message['sender_id'] ?? '').toString() !=
                                widget.userId;
                            return _ChatBubble(
                              message: (message['message'] ?? '').toString(),
                              isReceived: isReceived,
                            );
                          },
                        ),
                ),
                const SizedBox(height: 12),
                if (isChatSendingDisabled)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4E5),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFFFD8A8)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: FaIcon(
                            FontAwesomeIcons.circleInfo,
                            color: Color(0xFFB56A00),
                            size: 20,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Feature is disabled for now. Will be activated soon.',
                            style: TextStyle(
                              color: Color(0xFF8A5200),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: AppTheme.cardShadowColor,
                          blurRadius: 16,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            minLines: 1,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: 'Type a message',
                              border: InputBorder.none,
                              isCollapsed: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 42,
                          child: ElevatedButton(
                            onPressed: _isSending ? null : () => _sendMessage(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.seedColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Send',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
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
    );
  }
}

class _ChatStateView extends StatelessWidget {
  const _ChatStateView({
    required this.isLoading,
    required this.hasError,
    required this.emptyMessage,
  });

  final bool isLoading;
  final bool hasError;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (hasError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load chat right now.',
            style: TextStyle(color: AppTheme.secondaryTextColor, fontSize: 15),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          emptyMessage,
          style: const TextStyle(
            color: AppTheme.secondaryTextColor,
            fontSize: 15,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ChatListTile extends StatelessWidget {
  const _ChatListTile({
    required this.title,
    required this.preview,
    required this.unreadCount,
    required this.userId,
    required this.iconUrl,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final ChatPreview? preview;
  final int unreadCount;
  final String userId;
  final String iconUrl;
  final List<Color> colors;
  final VoidCallback onTap;

  Widget _buildSubtitle() {
    const subtitleStyle = TextStyle(
      color: AppTheme.secondaryTextColor,
      fontSize: 12,
      height: 1.3,
    );
    final currentPreview = preview;
    if (currentPreview == null) {
      return const Text('Tap to open conversation', style: subtitleStyle);
    }

    if (currentPreview.senderId != userId) {
      return Text(currentPreview.message, style: subtitleStyle);
    }

    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(
            text: 'You: ',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: currentPreview.message),
        ],
      ),
      style: subtitleStyle,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(child: _ExpertCategoryIcon(iconUrl: iconUrl)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    _buildSubtitle(),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (unreadCount > 0) ...[
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: AppTheme.seedColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    unreadCount > 99 ? '99+' : unreadCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: AppTheme.secondaryTextColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, required this.isReceived});

  final String message;
  final bool isReceived;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isReceived ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: isReceived ? const Color(0xFFEAF4F8) : AppTheme.seedColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isReceived ? 4 : 18),
            bottomRight: Radius.circular(isReceived ? 18 : 4),
          ),
        ),
        child: Text(
          message,
          style: TextStyle(
            color: isReceived ? AppTheme.primaryTextColor : Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ),
    );
  }
}

class OrdersTab extends StatefulWidget {
  const OrdersTab({
    super.key,
    this.showHeader = true,
    this.wrapInSafeArea = true,
  });

  final bool showHeader;
  final bool wrapInSafeArea;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab>
    with RefreshDebounceMixin<OrdersTab> {
  static const int _pageSize = 5;

  final List<Map<String, dynamic>> _orders = [];
  HomeViewModel? _homeViewModel;
  String? _lastUserId;
  int? _lastIndex;
  bool _isInitialLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;
  bool _isDisposed = false;

  bool get _canUpdateState => mounted && !_isDisposed;

  void _setStateIfActive(VoidCallback fn) {
    if (!_canUpdateState) {
      return;
    }
    setState(fn);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _homeViewModel ??= context.read<HomeViewModel>();
  }

  Future<List<Map<String, dynamic>>> _fetchOrdersPage(
    String userId, {
    required int from,
    required int to,
  }) async {
    final response = await Supabase.instance.client
        .from('orders')
        .select(
          'order_id, product_name, applicant_name, status, created_at, time_slot, message',
        )
        .eq('user_id', userId)
        .range(from, to)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _loadOrders(String userId, {bool reset = false}) async {
    if ((_isInitialLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      _setStateIfActive(() {
        _isInitialLoading = true;
        _isLoadingMore = false;
        _error = null;
        _hasMore = true;
        _orders.clear();
      });
    } else {
      if (!_hasMore) {
        return;
      }
      _setStateIfActive(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    try {
      final from = _orders.length;
      final to = from + _pageSize - 1;
      final items = await _fetchOrdersPage(userId, from: from, to: to);

      if (!_canUpdateState) {
        return;
      }

      _setStateIfActive(() {
        if (reset) {
          _orders
            ..clear()
            ..addAll(items);
        } else {
          _orders.addAll(items);
        }
        _hasMore = items.length == _pageSize;
      });
    } catch (error) {
      if (!_canUpdateState) {
        return;
      }
      _setStateIfActive(() {
        _error = error;
      });
    } finally {
      _setStateIfActive(() {
        _isInitialLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _scheduleRefresh(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadOrders(userId, reset: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;

    homeViewModel.registerOrdersRefreshAction(() async {
      final currentUserId = authViewModel.user?.id;
      if (currentUserId == null || currentUserId.isEmpty || !mounted) {
        return;
      }
      await _loadOrders(currentUserId, reset: true);
    });

    if (userId == null || userId.isEmpty) {
      _orders.clear();
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasMore = true;
      _isInitialLoading = false;
      _isLoadingMore = false;
      _error = null;
      homeViewModel.clearOrdersRefreshAction();
      return const InfoTab(
        title: 'Bookings',
        subtitle: 'Sign in to view your bookings.',
        icon: FontAwesomeIcons.clipboardList,
      );
    }

    final isOrdersActive =
        homeViewModel.currentIndex == HomeViewModel.ordersTabIndex;
    final shouldRefresh =
        _lastUserId != userId ||
        (_orders.isEmpty &&
            isOrdersActive &&
            _lastIndex != HomeViewModel.ordersTabIndex);

    if (shouldRefresh) {
      _lastUserId = userId;
      _scheduleRefresh(userId);
    }
    _lastIndex = homeViewModel.currentIndex;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        children: [
          if (widget.showHeader)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Bookings',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isInitialLoading ||
                            _isLoadingMore ||
                            isRefreshDebouncing
                        ? null
                        : () => runDebouncedRefresh(
                            () => _loadOrders(userId, reset: true),
                          ),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh bookings',
                  ),
                ],
              ),
            ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (_isInitialLoading && _orders.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (_error != null && _orders.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Unable to load bookings right now.',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 15,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (_orders.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No bookings yet. Your bookings will appear here once created.',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 15,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: _orders.length + 1,
                  itemBuilder: (context, index) {
                    if (index < _orders.length) {
                      return _OrderTile(order: _orders[index]);
                    }

                    if (_isLoadingMore) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (_hasMore) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => _loadOrders(userId),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.seedColor,
                              side: const BorderSide(color: AppTheme.seedColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Load more',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    return const SizedBox(height: 8);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );

    if (widget.wrapInSafeArea) {
      return SafeArea(child: content);
    }

    return content;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _homeViewModel?.clearOrdersRefreshAction();
    super.dispose();
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Map<String, dynamic> order;

  Color _statusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'completed':
        return const Color(0xFF239D55);
      case 'rejected':
        return const Color(0xFFD24B4B);
      case 'refunded':
        return const Color(0xFF9C6ADE);
      case 'cancelled':
      case 'canceled':
        return const Color(0xFF697386);
      case 'cancelling':
      case 'canceling':
      case 'in progress':
      case 'in_progress':
      case 'action needed':
      case 'action_needed':
        return const Color(0xFFE39A22);
      case 'applied':
      default:
        return AppTheme.seedColor;
    }
  }

  String _formatStatus(String status) {
    switch (status.trim().toLowerCase()) {
      case 'in_progress':
      case 'in progress':
        return 'In Progress';
      case 'applied':
        return 'Applied';
      case 'completed':
        return 'Completed';
      case 'rejected':
        return 'Rejected';
      case 'refunded':
        return 'Refunded';
      case 'cancelled':
      case 'canceled':
        return 'Cancelled';
      case 'cancelling':
      case 'canceling':
        return 'Cancelling';
      case 'action_needed':
      case 'action needed':
        return 'Action Needed';
      default:
        return status;
    }
  }

  String _formatDate(dynamic value) {
    if (value is! String || value.isEmpty) {
      return '--';
    }

    final dateTime = DateTime.tryParse(value);
    if (dateTime == null) {
      return value;
    }

    final local = dateTime.toLocal();
    final month = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][local.month - 1];
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day} $month ${local.year}, $hour:$minute $period';
  }

  bool _hasTimeSlot(dynamic value) {
    return value is String && value.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final productName = (order['product_name'] ?? 'Unknown Product').toString();
    final orderId = (order['order_id'] ?? '').toString();
    final applicantName = (order['applicant_name'] ?? 'Unknown Applicant')
        .toString();
    final status = (order['status'] ?? 'Applied').toString();
    final displayStatus = _formatStatus(status);
    final createdAt = _formatDate(order['created_at']);
    final hasTimeSlot = _hasTimeSlot(order['time_slot']);
    final timeSlot = hasTimeSlot ? _formatDate(order['time_slot']) : '';
    final message = (order['message'] ?? 'No message available').toString();
    final statusColor = _statusColor(status);
    final hasErrorMessage = message.contains('!');
    final openDetails = orderId.isEmpty
        ? null
        : () => Navigator.pushNamed(
            context,
            AppRoutes.orderDetailsPath(orderId),
            arguments: orderId,
          );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: openDetails,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: hasErrorMessage
                ? Border.all(color: const Color(0xFFD24B4B), width: 1.4)
                : null,
            boxShadow: const [
              BoxShadow(
                color: AppTheme.cardShadowColor,
                blurRadius: 18,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      productName,
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      displayStatus,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _OrderDetailRow(label: 'Applicant', value: applicantName),
              const SizedBox(height: 8),
              _OrderDetailRow(label: 'Book Date', value: createdAt),
              const SizedBox(height: 8),
              _OrderDetailRow(
                label: 'Message',
                value: message,
                highlight: hasErrorMessage,
              ),
              const SizedBox(height: 8),
              if (hasTimeSlot) ...[
                _OrderDetailRow(
                  label: 'Time Slot',
                  value: timeSlot,
                  emphasized: true,
                  note:
                      'At your selected time slot, please open the chat and send "Hi" so our team can connect with you quickly.',
                ),
                const SizedBox(height: 6),
              ],
              Center(
                child: TextButton(
                  onPressed: openDetails,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.seedColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  child: const Text(
                    'View Details',
                    style: TextStyle(fontWeight: FontWeight.w700),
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

class _OrderDetailRow extends StatelessWidget {
  const _OrderDetailRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.emphasized = false,
    this.note,
  });

  final String label;
  final String value;
  final bool highlight;
  final bool emphasized;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: highlight
                  ? const Color(0xFFD24B4B)
                  : AppTheme.primaryTextColor,
              fontSize: 14,
              fontWeight: highlight || emphasized
                  ? FontWeight.w800
                  : FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );

    if (!emphasized) {
      return row;
    }

    final noteText = note;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.seedColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.seedColor.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          if (noteText != null && noteText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              noteText,
              style: const TextStyle(
                color: AppTheme.secondaryTextColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
