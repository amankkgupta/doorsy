import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorstep/app_routes.dart';
import 'package:doorstep/app_theme.dart';
import 'package:doorstep/auth/viewmodels/auth_view_model.dart';
import 'package:doorstep/profile/views/profile_tab.dart';

import '../models/service_item.dart';
import '../viewmodels/home_view_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<HomeViewModel>(
      builder: (context, viewModel, _) {
        final pages = [
          HomeTab(services: viewModel.services),
          const InfoTab(
            title: 'Updates',
            subtitle: 'Latest service updates and announcements will appear here.',
            icon: Icons.campaign_rounded,
          ),
          const SupportTab(),
          const OrdersTab(),
          const ProfileTab(),
        ];

        return Scaffold(
          body: IndexedStack(
            index: viewModel.currentIndex,
            children: pages,
          ),
          bottomNavigationBar: NavigationBar(
            height: 76,
            selectedIndex: viewModel.currentIndex,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.campaign_outlined),
                selectedIcon: Icon(Icons.campaign_rounded),
                label: 'Updates',
              ),
              NavigationDestination(
                icon: Icon(Icons.support_agent_outlined),
                selectedIcon: Icon(Icons.support_agent_rounded),
                label: 'Support',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment_rounded),
                label: 'Orders',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
            onDestinationSelected: viewModel.updateCurrentIndex,
          ),
        );
      },
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.services});

  final List<ServiceItem> services;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                colors: [AppTheme.splashDark, Color(0xFF0E7895)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Doorstep',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Services made easy and at your doorstep.',
                  style: TextStyle(
                    color: Color(0xFFE0F7FF),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Explore Services',
            style: TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          ...services.map((service) => ServiceTile(service: service)),
        ],
      ),
    );
  }
}

class ServiceTile extends StatelessWidget {
  const ServiceTile({super.key, required this.service});

  final ServiceItem service;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          Navigator.pushNamed(
            context,
            AppRoutes.productDetails,
            arguments: service,
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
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
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: service.colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Center(
                        child: Icon(
                          service.icon,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        service.title,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        service.description,
                        style: const TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 13,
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

class InfoTab extends StatelessWidget {
  const InfoTab({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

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
                  child: Icon(icon, color: Colors.white, size: 38),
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

class _SupportTabState extends State<SupportTab> {
  List<Map<String, dynamic>> _requirements = const [];
  String? _lastUserId;
  int? _lastIndex;
  bool _hasAutoLoaded = false;
  bool _isLoading = false;
  Object? _error;

  Future<List<Map<String, dynamic>>> _fetchRequirements(String userId) async {
    final response = await Supabase.instance.client
        .from('requirements')
        .select('requirement_id, requirement_name, requirement_desc')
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

  void _scheduleLoad(String userId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _loadRequirements(userId);
    });
  }

  Future<void> _pickFile(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'jpg',
        'jpeg',
        'png',
        'webp',
        'heic',
      ],
    );

    if (result == null || result.files.isEmpty || !context.mounted) {
      return;
    }

    final fileName = result.files.single.name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Selected: $fileName'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.watch<AuthViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final userId = authViewModel.user?.id;

    if (userId == null || userId.isEmpty) {
      _requirements = const [];
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasAutoLoaded = false;
      _isLoading = false;
      _error = null;
      return const InfoTab(
        title: 'Support',
        subtitle: 'Sign in to view and upload pending requirements.',
        icon: Icons.support_agent_rounded,
      );
    }

    if (_lastUserId != userId) {
      _requirements = const [];
      _error = null;
      _hasAutoLoaded = false;
      _lastUserId = userId;
    }

    final isSupportActive =
        homeViewModel.currentIndex == HomeViewModel.chatTabIndex;
    final shouldLoad =
        isSupportActive &&
        !_hasAutoLoaded &&
        _lastIndex != HomeViewModel.chatTabIndex;

    if (shouldLoad) {
      _hasAutoLoaded = true;
      _scheduleLoad(userId);
    }
    _lastIndex = homeViewModel.currentIndex;

    if (_isLoading && _requirements.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _requirements.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load support requirements right now.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 15,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_requirements.isEmpty) {
      return const InfoTab(
        title: 'Support',
        subtitle: 'No pending requirements at the moment.',
        icon: Icons.support_agent_rounded,
      );
    }

    return SafeArea(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        itemCount: _requirements.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Support',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isLoading ? null : () => _loadRequirements(userId),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.seedColor,
                    ),
                    tooltip: 'Refresh support',
                  ),
                ],
              ),
            );
          }

          final requirement = _requirements[index - 1];
          return _RequirementTile(
            requirement: requirement,
            onUpload: () => _pickFile(context),
          );
        },
      ),
    );
  }
}

class _RequirementTile extends StatelessWidget {
  const _RequirementTile({
    required this.requirement,
    required this.onUpload,
  });

  final Map<String, dynamic> requirement;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final requirementName =
        (requirement['requirement_name'] ?? 'Requirement').toString();
    final requirementDesc =
        (requirement['requirement_desc'] ?? 'No description available.')
            .toString();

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  requirementName,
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
                  onPressed: onUpload,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.seedColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Upload',
                    style: TextStyle(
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

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  static const int _pageSize = 5;

  final List<Map<String, dynamic>> _orders = [];
  String? _lastUserId;
  int? _lastIndex;
  bool _isInitialLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;

  Future<List<Map<String, dynamic>>> _fetchOrdersPage(
    String userId, {
    required int from,
    required int to,
  }) async {
    final response = await Supabase.instance.client
        .from('orders')
        .select(
          'order_id, product_name, created_at, status, message',
        )
        .eq('user_id', userId)
        .range(from, to)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> _loadOrders(
    String userId, {
    bool reset = false,
  }) async {
    if ((_isInitialLoading || _isLoadingMore) && !reset) {
      return;
    }

    if (reset) {
      setState(() {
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
      setState(() {
        _isLoadingMore = true;
        _error = null;
      });
    }

    try {
      final from = _orders.length;
      final to = from + _pageSize - 1;
      final items = await _fetchOrdersPage(
        userId,
        from: from,
        to: to,
      );

      if (!mounted) {
        return;
      }

      setState(() {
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
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
          _isLoadingMore = false;
        });
      }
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

    if (userId == null || userId.isEmpty) {
      _orders.clear();
      _lastUserId = null;
      _lastIndex = homeViewModel.currentIndex;
      _hasMore = true;
      _isInitialLoading = false;
      _isLoadingMore = false;
      _error = null;
      return const InfoTab(
        title: 'Orders',
        subtitle: 'Sign in to view your applications and service orders.',
        icon: Icons.assignment_rounded,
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

    return SafeArea(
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
                  'Unable to load orders right now.',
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
                  'No orders yet. Your applications will appear here once created.',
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
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            itemCount: _orders.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Orders',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _isInitialLoading || _isLoadingMore
                            ? null
                            : () => _loadOrders(userId, reset: true),
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppTheme.seedColor,
                        ),
                        tooltip: 'Refresh orders',
                      ),
                    ],
                  ),
                );
              }

              if (index <= _orders.length) {
                return _OrderTile(order: _orders[index - 1]);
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
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Map<String, dynamic> order;

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF239D55);
      case 'rejected':
        return const Color(0xFFD24B4B);
      case 'refunded':
        return const Color(0xFF9C6ADE);
      case 'in progress':
        return const Color(0xFFE39A22);
      case 'applied':
      default:
        return AppTheme.seedColor;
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

  @override
  Widget build(BuildContext context) {
    final productName = (order['product_name'] ?? 'Unknown Product').toString();
    final orderId = (order['order_id'] ?? '--').toString();
    final createdAt = _formatDate(order['created_at']);
    final status = (order['status'] ?? 'Applied').toString();
    final message = (order['message'] ?? 'No message available').toString();
    final statusColor = _statusColor(status);
    final hasErrorMessage = message.contains('!');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: hasErrorMessage
            ? Border.all(
                color: const Color(0xFFD24B4B),
                width: 1.4,
              )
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
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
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
          _OrderIdRow(orderId: orderId),
          const SizedBox(height: 8),
          _OrderDetailRow(label: 'Created At', value: createdAt),
          const SizedBox(height: 8),
          _OrderDetailRow(
            label: 'Message',
            value: message,
            highlight: hasErrorMessage,
          ),
        ],
      ),
    );
  }
}

class _OrderIdRow extends StatelessWidget {
  const _OrderIdRow({required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(
          width: 104,
          child: Text(
            'Order ID',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF7FBFD),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFDCEBF1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    orderId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.primaryTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: orderId));
                    if (!context.mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Order ID copied'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: AppTheme.seedColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderDetailRow extends StatelessWidget {
  const _OrderDetailRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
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
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
