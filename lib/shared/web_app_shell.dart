import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:doorsy/shared/app_route_tracker.dart';

class WebAppShell extends StatelessWidget {
  const WebAppShell({super.key, required this.child});

  final Widget child;

  static const double _compactWebMaxWidth = 760;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb ||
        _WebAppShellScope.maybeOf(context) != null ||
        _isCompactWeb(context)) {
      return child;
    }

    return ValueListenableBuilder<String>(
      valueListenable: AppRouteTracker.currentRoute,
      builder: (context, routeName, _) {
        final path = _routePath(context, routeName);
        if (!_shouldShowShell(path)) {
          return child;
        }

        return _WebAppShellScope(
          child: Consumer2<HomeViewModel, AuthViewModel>(
            builder: (context, homeViewModel, authViewModel, _) {
              if (authViewModel.isInitializing || !authViewModel.isLoggedIn) {
                return child;
              }

              final selectedIndex = _selectedIndex(path, homeViewModel);
              final destinations = _navigationDestinations(
                homeViewModel.chatUnreadCount,
              );

              return Scaffold(
                body: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: selectedIndex,
                      onDestinationSelected: (index) {
                        homeViewModel.updateCurrentIndex(index);
                        if (index == HomeViewModel.supportTabIndex) {
                          homeViewModel.requestSupportRefresh();
                        }

                        final navigator =
                            AppRouteTracker.navigatorKey.currentState;
                        if (navigator == null) {
                          return;
                        }

                        if (path != '/home' || navigator.canPop()) {
                          navigator.pushNamedAndRemoveUntil(
                            '/home',
                            (route) => false,
                          );
                        }
                      },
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
                    Expanded(child: child),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  static List<NavigationDestination> _navigationDestinations(
    int chatUnreadCount,
  ) {
    final shouldShowChatUnreadBadge = chatUnreadCount > 0;

    return [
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
          label: Text(chatUnreadCount.toString()),
          child: const Icon(Icons.chat_bubble_outline_rounded),
        ),
        selectedIcon: Badge(
          isLabelVisible: shouldShowChatUnreadBadge,
          label: Text(chatUnreadCount.toString()),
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
  }

  bool _shouldShowShell(String path) {
    return path != '/' && path != '/sign-in';
  }

  bool _isCompactWeb(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width <= _compactWebMaxWidth;
  }

  String _routePath(BuildContext context, String fallbackRouteName) {
    final routeName =
        ModalRoute.of(context)?.settings.name ?? fallbackRouteName;
    return Uri.tryParse(routeName)?.path ?? routeName;
  }

  int _selectedIndex(String path, HomeViewModel homeViewModel) {
    if (path == '/orders' ||
        path == '/order-history' ||
        path == '/order-details' ||
        path.startsWith('/orders/')) {
      return HomeViewModel.ordersTabIndex;
    }

    if (path == '/profile' ||
        path == '/documents' ||
        path == '/contact-us' ||
        path == '/about-us' ||
        path == '/refer-and-earn') {
      return HomeViewModel.profileTabIndex;
    }

    if (path == '/notifications' ||
        path == '/latest-news' ||
        path == '/product-details' ||
        path.startsWith('/service') ||
        path.startsWith('/services')) {
      return HomeViewModel.homeTabIndex;
    }

    return homeViewModel.currentIndex.clamp(
      HomeViewModel.homeTabIndex,
      HomeViewModel.profileTabIndex,
    );
  }
}

class _WebAppShellScope extends InheritedWidget {
  const _WebAppShellScope({required super.child});

  static _WebAppShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_WebAppShellScope>();
  }

  @override
  bool updateShouldNotify(_WebAppShellScope oldWidget) => false;
}
