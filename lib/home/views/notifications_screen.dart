import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/models/notification_item.dart';
import 'package:doorsy/shared/refresh_debounce_mixin.dart';
import 'package:provider/provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with RefreshDebounceMixin<NotificationsScreen> {
  static const int _pageSize = 12;

  final List<NotificationItem> _items = [];
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;
  int _unreadCount = 0;
  bool _hasResolvedUnreadArgument = false;

  String? _userId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasResolvedUnreadArgument) {
      _hasResolvedUnreadArgument = true;
      final routeArgs = ModalRoute.of(context)?.settings.arguments;
      if (routeArgs is int && routeArgs > 0) {
        _unreadCount = routeArgs;
      }
    }
    final userId = context.read<AuthViewModel>().user?.id;
    if (_userId == userId) {
      return;
    }
    _userId = userId;
    _loadNotifications(reset: true);
  }

  Future<List<NotificationItem>> _fetchPage({
    required String userId,
    required int from,
    required int to,
  }) async {
    final response = await Supabase.instance.client
        .from('notifications')
        .select('content, launch_url, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .range(from, to);

    return List<Map<String, dynamic>>.from(
      response,
    ).map((item) => NotificationItem.fromMap(item)).toList(growable: false);
  }

  Future<void> _loadNotifications({bool reset = false}) async {
    if ((_isInitialLoading || _isLoadingMore) && !reset) {
      return;
    }

    final userId = _userId;
    if (userId == null || userId.isEmpty) {
      setState(() {
        _items.clear();
        _isInitialLoading = false;
        _isLoadingMore = false;
        _hasMore = false;
      });
      return;
    }

    if (reset) {
      setState(() {
        _isInitialLoading = true;
        _isLoadingMore = false;
        _hasMore = true;
        _error = null;
        _items.clear();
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
      final from = _items.length;
      final to = from + _pageSize - 1;
      final items = await _fetchPage(userId: userId, from: from, to: to);

      if (!mounted) {
        return;
      }

      setState(() {
        _items.addAll(items);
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

  Future<void> _openNotification(NotificationItem item) async {
    if (item.launchUrl.isEmpty) {
      return;
    }

    final uri = Uri.tryParse(item.launchUrl);
    if (uri == null) {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3FAFD),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.primaryTextColor,
                      ),
                      tooltip: 'Back',
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Notifications',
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
                              () => _loadNotifications(reset: true),
                            ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppTheme.seedColor,
                      ),
                      tooltip: 'Refresh notifications',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    if (_isInitialLoading && _items.isEmpty) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (_error != null && _items.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Unable to load notifications right now.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }

                    if (_items.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No notifications yet.',
                            style: TextStyle(
                              color: AppTheme.secondaryTextColor,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: _items.length + 1,
                      itemBuilder: (context, index) {
                        if (index == _items.length) {
                          if (_isLoadingMore) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }

                          if (_hasMore) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: OutlinedButton(
                                  onPressed: _loadNotifications,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.seedColor,
                                    side: const BorderSide(
                                      color: AppTheme.seedColor,
                                    ),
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
                        }

                        return _NotificationTile(
                          item: _items[index],
                          isUnread: index < _unreadCount,
                          onTap: () => _openNotification(_items[index]),
                        );
                      },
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
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.isUnread,
    required this.onTap,
  });

  final NotificationItem item;
  final bool isUnread;
  final VoidCallback onTap;

  String _formatDateTime(String value) {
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
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final amPm = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.day} ${months[local.month - 1]} ${local.year}, $hour12:$minute $amPm';
  }

  @override
  Widget build(BuildContext context) {
    final formattedDateTime = _formatDateTime(item.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isUnread ? const Color(0xFFEAF7FF) : const Color(0xFFF1F3F5),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 2),
                  child: Icon(
                    Icons.notifications_rounded,
                    color: AppTheme.seedColor,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.primaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (formattedDateTime.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          formattedDateTime,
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
