import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

import '../models/banner_item.dart';
import '../models/news_item.dart';
import '../models/service_item.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel() {
    loadProducts();
  }

  static const int homeTabIndex = 0;
  static const int supportTabIndex = 1;
  static const int chatTabIndex = 2;
  static const int ordersTabIndex = 3;
  static const int profileTabIndex = 4;

  static const List<List<Color>> _serviceGradients = [
    [Color(0xFF0B6E8A), Color(0xFF35A7C8)],
    [Color(0xFF176087), Color(0xFF5CB5D8)],
    [Color(0xFF1A7F76), Color(0xFF5DC8BE)],
    [Color(0xFF1C5B8F), Color(0xFF63A8DA)],
  ];

  int _currentIndex = 0;
  bool _isLoadingProducts = false;
  bool _isLoadingNews = false;
  bool _isLoadingBanners = false;
  bool _isLoadingChatUnreadCount = false;
  bool _isLoadingNotificationUnreadCount = false;
  bool _hasLoadedBookExpertsFlag = false;
  bool _hasLoadedNewsPreview = false;
  bool _hasLoadedBanners = false;
  String? _productsError;
  String? _newsError;
  String? _bannersError;
  List<ServiceItem> _services = const [];
  List<ServiceItem> _personalizedServices = const [];
  List<NewsItem> _latestNews = const [];
  List<BannerItem> _banners = const [];
  int _chatUnreadCount = 0;
  int _notificationUnreadCount = 0;
  bool _showBookExperts = false;
  String? _loadedProductsForUserId;
  String? _pendingProductsForUserId;
  String? _loadedChatUnreadForUserId;
  String? _subscribedChatUnreadForUserId;
  String? _loadedNotificationUnreadForUserId;
  RealtimeChannel? _chatUnreadChannel;
  Future<void> Function()? _ordersRefreshAction;

  int get currentIndex => _currentIndex;
  bool get isLoadingProducts => _isLoadingProducts;
  bool get isLoadingNews => _isLoadingNews;
  bool get isLoadingBanners => _isLoadingBanners;
  bool get isLoadingChatUnreadCount => _isLoadingChatUnreadCount;
  bool get isLoadingNotificationUnreadCount =>
      _isLoadingNotificationUnreadCount;
  String? get productsError => _productsError;
  String? get newsError => _newsError;
  String? get bannersError => _bannersError;
  List<ServiceItem> get services => List.unmodifiable(_services);
  List<ServiceItem> get personalizedServices =>
      List.unmodifiable(_personalizedServices);
  List<NewsItem> get latestNews => List.unmodifiable(_latestNews);
  List<BannerItem> get banners => List.unmodifiable(_banners);
  int get chatUnreadCount => _chatUnreadCount;
  int get notificationUnreadCount => _notificationUnreadCount;
  bool get showBookExperts => _showBookExperts;

  Future<void> loadProducts([String? userId]) async {
    _isLoadingProducts = true;
    _productsError = null;
    notifyListeners();

    try {
      final publicResponse = await Supabase.instance.client
          .from('products')
          .select('product_id, product_name, product_name_hindi')
          .eq('is_available', true)
          .filter('user_id', 'is', null)
          .order('product_id');

      final personalizedResponse = userId == null || userId.isEmpty
          ? const <Map<String, dynamic>>[]
          : List<Map<String, dynamic>>.from(
              await Supabase.instance.client
                  .from('products')
                  .select('product_id, product_name, product_name_hindi')
                  .eq('is_available', true)
                  .eq('user_id', userId)
                  .order('product_id'),
            );

      final publicItems = List<Map<String, dynamic>>.from(publicResponse);

      _services = List<ServiceItem>.generate(publicItems.length, (index) {
        final item = publicItems[index];
        final colors = _serviceGradients[index % _serviceGradients.length];
        return ServiceItem(
          productId: (item['product_id'] ?? '').toString(),
          title: (item['product_name'] ?? 'Service').toString(),
          description: (item['product_name_hindi'] ?? '').toString(),
          icon: Icons.receipt_long_rounded,
          colors: colors,
        );
      }, growable: false);

      _personalizedServices = List<ServiceItem>.generate(
        personalizedResponse.length,
        (index) {
          final item = personalizedResponse[index];
          final colors =
              _serviceGradients[(publicItems.length + index) %
                  _serviceGradients.length];
          return ServiceItem(
            productId: (item['product_id'] ?? '').toString(),
            title: (item['product_name'] ?? 'Service').toString(),
            description: (item['product_name_hindi'] ?? '').toString(),
            icon: Icons.receipt_long_rounded,
            colors: colors,
          );
        },
        growable: false,
      );

      if (_services.isEmpty && _personalizedServices.isEmpty) {
        _productsError = 'No services available right now.';
      }

      _loadedProductsForUserId = userId;
    } catch (_) {
      _productsError = 'Unable to load services right now.';
    } finally {
      _isLoadingProducts = false;
      notifyListeners();

      final pendingUserId = _pendingProductsForUserId;
      if (pendingUserId != null && pendingUserId != _loadedProductsForUserId) {
        _pendingProductsForUserId = null;
        await loadProducts(pendingUserId);
      } else {
        _pendingProductsForUserId = null;
      }
    }
  }

  Future<void> syncProductsForUser(String? userId) async {
    if (_loadedProductsForUserId == userId) {
      return;
    }

    if (_isLoadingProducts) {
      _pendingProductsForUserId = userId;
      return;
    }

    await loadProducts(userId);
  }

  Future<void> loadBanners() async {
    _isLoadingBanners = true;
    _bannersError = null;
    notifyListeners();

    try {
      final response = await Supabase.instance.client
          .from('banners')
          .select('banner_url, launch_url');

      final items = List<Map<String, dynamic>>.from(response);
      _banners = items
          .map(BannerItem.fromMap)
          .where((item) => item.imageUrl.isNotEmpty)
          .toList(growable: false);
    } catch (error) {
      AppLogger.log('Banner fetch failed: $error');
      _bannersError = 'Unable to load banners right now.';
    } finally {
      _isLoadingBanners = false;
      _hasLoadedBanners = true;
      notifyListeners();
    }
  }

  Future<void> syncBanners() async {
    if (_isLoadingBanners || _hasLoadedBanners) {
      return;
    }

    await loadBanners();
  }

  Future<void> loadBookExpertsFlag() async {
    try {
      final response = await Supabase.instance.client
          .from('flags')
          .select('flag_value')
          .eq('flag', 'book_experts')
          .maybeSingle();

      final rawValue = response?['flag_value'];
      final parsedValue = rawValue is bool
          ? rawValue
          : rawValue.toString().trim().toLowerCase() == 'true';

      _showBookExperts = parsedValue;
    } catch (error) {
      AppLogger.log('Book experts flag load failed: $error');
      _showBookExperts = false;
    } finally {
      _hasLoadedBookExpertsFlag = true;
      notifyListeners();
    }
  }

  Future<void> syncBookExpertsFlag() async {
    if (_hasLoadedBookExpertsFlag) {
      return;
    }

    await loadBookExpertsFlag();
  }

  Future<void> loadLatestNewsPreview() async {
    _isLoadingNews = true;
    _newsError = null;
    notifyListeners();

    try {
      final response = await Supabase.instance.client
          .from('updates')
          .select('title, created_at, launch_url, image_url')
          .order('created_at', ascending: false)
          .range(0, 1);

      final items = List<Map<String, dynamic>>.from(response);
      final latestNews = items
          .map((item) => NewsItem.fromMap(item))
          .toList(growable: false);
      final sortedNews = List<NewsItem>.from(latestNews)
        ..sort(
          (a, b) => _parseNewsDate(
            b.createdAt,
          ).compareTo(_parseNewsDate(a.createdAt)),
        );
      _latestNews = List<NewsItem>.unmodifiable(sortedNews);
    } catch (_) {
      _newsError = 'Unable to load latest news right now.';
    } finally {
      _isLoadingNews = false;
      _hasLoadedNewsPreview = true;
      notifyListeners();
    }
  }

  Future<void> syncLatestNewsPreview() async {
    if (_isLoadingNews || _hasLoadedNewsPreview) {
      return;
    }

    await loadLatestNewsPreview();
  }

  DateTime _parseNewsDate(String value) {
    return DateTime.tryParse(value)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  Future<void> loadChatUnreadCount(String userId) async {
    if (userId.isEmpty) {
      return;
    }

    _isLoadingChatUnreadCount = true;
    notifyListeners();

    try {
      final response = await Supabase.instance.client
          .from('conversations')
          .select('user_unread')
          .eq('user_id', userId)
          .maybeSingle();

      _chatUnreadCount =
          int.tryParse((response?['user_unread'] ?? 0).toString()) ?? 0;
      _loadedChatUnreadForUserId = userId;
    } catch (_) {
      _chatUnreadCount = 0;
    } finally {
      _isLoadingChatUnreadCount = false;
      notifyListeners();
    }
  }

  void _updateChatUnreadFromRecord(Map<String, dynamic> record) {
    final unreadCount =
        int.tryParse((record['user_unread'] ?? 0).toString()) ?? 0;
    if (_chatUnreadCount == unreadCount) {
      return;
    }

    _chatUnreadCount = unreadCount;
    notifyListeners();
  }

  Future<void> _removeChatUnreadChannel() async {
    final channel = _chatUnreadChannel;
    _chatUnreadChannel = null;
    _subscribedChatUnreadForUserId = null;

    if (channel == null) {
      return;
    }

    try {
      await Supabase.instance.client.removeChannel(channel);
    } catch (error) {
      AppLogger.log('Chat unread realtime channel remove failed: $error');
    }
  }

  void _subscribeChatUnread(String userId) {
    if (userId.isEmpty || _subscribedChatUnreadForUserId == userId) {
      return;
    }

    unawaited(_removeChatUnreadChannel());
    _subscribedChatUnreadForUserId = userId;
    _chatUnreadChannel = Supabase.instance.client
        .channel('chat_unread_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'conversations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            _updateChatUnreadFromRecord(payload.newRecord);
          },
        )
        .subscribe((status, error) {
          AppLogger.log(
            'Chat unread realtime $userId status: $status'
            '${error == null ? '' : ', error: $error'}',
          );
        });
  }

  Future<void> syncChatUnreadCount(String? userId) async {
    if (userId == null || userId.isEmpty) {
      unawaited(_removeChatUnreadChannel());
      if (_chatUnreadCount != 0 || _loadedChatUnreadForUserId != null) {
        _chatUnreadCount = 0;
        _loadedChatUnreadForUserId = null;
        notifyListeners();
      }
      return;
    }

    _subscribeChatUnread(userId);

    if (_loadedChatUnreadForUserId == userId || _isLoadingChatUnreadCount) {
      return;
    }

    await loadChatUnreadCount(userId);
  }

  Future<void> resetChatUnreadCount(String userId) async {
    if (userId.isEmpty) {
      return;
    }

    if (_chatUnreadCount != 0) {
      _chatUnreadCount = 0;
      notifyListeners();
    }

    try {
      await Supabase.instance.client
          .from('conversations')
          .update({'user_unread': 0})
          .eq('user_id', userId);
      _loadedChatUnreadForUserId = userId;
    } catch (_) {}
  }

  Future<void> loadNotificationUnreadCount(String userId) async {
    if (userId.isEmpty) {
      return;
    }

    _isLoadingNotificationUnreadCount = true;
    notifyListeners();

    try {
      final response = await Supabase.instance.client
          .from('fcmtokens')
          .select('unread_count')
          .eq('user_id', userId)
          .maybeSingle();

      _notificationUnreadCount =
          int.tryParse((response?['unread_count'] ?? 0).toString()) ?? 0;
      _loadedNotificationUnreadForUserId = userId;
    } catch (_) {
      _notificationUnreadCount = 0;
    } finally {
      _isLoadingNotificationUnreadCount = false;
      notifyListeners();
    }
  }

  Future<void> syncNotificationUnreadCount(String? userId) async {
    if (userId == null || userId.isEmpty) {
      if (_notificationUnreadCount != 0 ||
          _loadedNotificationUnreadForUserId != null) {
        _notificationUnreadCount = 0;
        _loadedNotificationUnreadForUserId = null;
        notifyListeners();
      }
      return;
    }

    if (_loadedNotificationUnreadForUserId == userId ||
        _isLoadingNotificationUnreadCount) {
      return;
    }

    await loadNotificationUnreadCount(userId);
  }

  Future<void> resetNotificationUnreadCount(String userId) async {
    if (userId.isEmpty) {
      return;
    }

    if (_notificationUnreadCount != 0) {
      _notificationUnreadCount = 0;
      notifyListeners();
    }

    try {
      await Supabase.instance.client
          .from('fcmtokens')
          .update({'unread_count': 0})
          .eq('user_id', userId);
      _loadedNotificationUnreadForUserId = userId;
    } catch (_) {}
  }

  void updateCurrentIndex(int index) {
    if (_currentIndex == index) {
      return;
    }

    _currentIndex = index;
    notifyListeners();
  }

  void requestOrdersRefresh() {
    _ordersRefreshAction?.call();
  }

  void registerOrdersRefreshAction(Future<void> Function() action) {
    _ordersRefreshAction = action;
  }

  void clearOrdersRefreshAction() {
    _ordersRefreshAction = null;
  }

  @override
  void dispose() {
    unawaited(_removeChatUnreadChannel());
    super.dispose();
  }
}
