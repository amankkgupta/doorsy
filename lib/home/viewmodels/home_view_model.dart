import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

import '../models/banner_item.dart';
import '../models/expert_category_item.dart';
import '../models/news_item.dart';
import '../models/service_item.dart';

class ChatPreview {
  const ChatPreview({required this.message, required this.senderId});

  final String message;
  final String senderId;
}

class HomeViewModel extends ChangeNotifier {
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
  bool _isLoadingChatPreviews = false;
  bool _isLoadingNotificationUnreadCount = false;
  bool _hasLoadedExpertCategories = false;
  bool _hasLoadedNewsPreview = false;
  bool _hasLoadedBanners = false;
  String? _productsError;
  String? _newsError;
  String? _bannersError;
  List<ServiceItem> _services = const [];
  List<ServiceItem> _personalizedServices = const [];
  List<ExpertCategoryItem> _expertCategories = const [];
  List<NewsItem> _latestNews = const [];
  List<BannerItem> _banners = const [];
  Map<String, ChatPreview> _chatPreviews = const {};
  Map<String, int> _chatUnreadCountsByCategory = const {};
  int _chatUnreadCount = 0;
  int _notificationUnreadCount = 0;
  String? _loadedProductsForUserId;
  String? _pendingProductsForUserId;
  String? _loadedChatUnreadForUserId;
  String? _loadedChatPreviewsForUserId;
  String? _subscribedChatUnreadForUserId;
  String? _loadedNotificationUnreadForUserId;
  String? _activeChatUserId;
  String? _activeChatCategoryKey;
  String? _pendingActiveChatUnreadResetUserId;
  String? _pendingActiveChatUnreadResetCategoryId;
  Timer? _activeChatUnreadResetTimer;
  RealtimeChannel? _chatUnreadChannel;
  Future<void> Function()? _supportRefreshAction;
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
  List<ExpertCategoryItem> get expertCategories =>
      List.unmodifiable(_expertCategories);
  List<NewsItem> get latestNews => List.unmodifiable(_latestNews);
  List<BannerItem> get banners => List.unmodifiable(_banners);
  int get chatUnreadCount => _chatUnreadCount;
  int get notificationUnreadCount => _notificationUnreadCount;

  static String _chatPreviewKey(String? categoryId) {
    final normalizedCategoryId = categoryId?.trim() ?? '';
    return normalizedCategoryId.isEmpty ? '__general__' : normalizedCategoryId;
  }

  ChatPreview? chatPreviewForCategory(String? categoryId) {
    return _chatPreviews[_chatPreviewKey(categoryId)];
  }

  int chatUnreadCountForCategory(String? categoryId) {
    return _chatUnreadCountsByCategory[_chatPreviewKey(categoryId)] ?? 0;
  }

  bool _isActiveChat(String userId, String? categoryId) {
    return _activeChatUserId == userId &&
        _activeChatCategoryKey == _chatPreviewKey(categoryId);
  }

  void _setChatUnreadCounts(Map<String, int> countsByCategory) {
    _chatUnreadCountsByCategory = Map<String, int>.unmodifiable(
      countsByCategory,
    );
    _chatUnreadCount = countsByCategory.values.fold<int>(
      0,
      (total, count) => total + count,
    );
  }

  void _clearChatUnreadCategory(String? categoryId) {
    final categoryKey = _chatPreviewKey(categoryId);
    if ((_chatUnreadCountsByCategory[categoryKey] ?? 0) == 0) {
      return;
    }

    final nextCounts = Map<String, int>.from(_chatUnreadCountsByCategory)
      ..[categoryKey] = 0;
    _setChatUnreadCounts(nextCounts);
    notifyListeners();
  }

  void _scheduleActiveChatUnreadReset(String userId, String? categoryId) {
    _pendingActiveChatUnreadResetUserId = userId;
    _pendingActiveChatUnreadResetCategoryId = categoryId;
    _activeChatUnreadResetTimer?.cancel();
    _activeChatUnreadResetTimer = Timer(const Duration(milliseconds: 500), () {
      final pendingUserId = _pendingActiveChatUnreadResetUserId;
      final pendingCategoryId = _pendingActiveChatUnreadResetCategoryId;
      _pendingActiveChatUnreadResetUserId = null;
      _pendingActiveChatUnreadResetCategoryId = null;
      _activeChatUnreadResetTimer = null;

      if (pendingUserId == null ||
          !_isActiveChat(pendingUserId, pendingCategoryId)) {
        return;
      }

      unawaited(
        resetChatUnreadCount(
          pendingUserId,
          categoryId: pendingCategoryId,
          filterByCategory: true,
        ),
      );
    });
  }

  void _flushActiveChatUnreadReset() {
    final pendingUserId = _pendingActiveChatUnreadResetUserId;
    final pendingCategoryId = _pendingActiveChatUnreadResetCategoryId;
    _activeChatUnreadResetTimer?.cancel();
    _activeChatUnreadResetTimer = null;
    _pendingActiveChatUnreadResetUserId = null;
    _pendingActiveChatUnreadResetCategoryId = null;

    if (pendingUserId == null) {
      return;
    }

    unawaited(
      resetChatUnreadCount(
        pendingUserId,
        categoryId: pendingCategoryId,
        filterByCategory: true,
      ),
    );
  }

  Future<void> loadProducts([String? userId]) async {
    _isLoadingProducts = true;
    _productsError = null;
    notifyListeners();

    try {
      final publicResponse = await Supabase.instance.client
          .from('products')
          .select('product_id, product_name, product_name_hindi')
          .eq('is_available', true)
          .eq('is_popular', true)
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
          icon: FontAwesomeIcons.receipt,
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
            icon: FontAwesomeIcons.receipt,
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

  Future<void> loadExpertCategories() async {
    try {
      final response = await Supabase.instance.client
          .from('categories')
          .select(
            'category_id, category_name, category_description, category_icon',
          )
          .order('category_name');

      final seenCategories = <String>{};
      _expertCategories = List<Map<String, dynamic>>.from(response)
          .map(ExpertCategoryItem.fromMap)
          .where((item) {
            final normalizedCategory = item.categoryId.isNotEmpty
                ? item.categoryId.toLowerCase()
                : item.title.toLowerCase();
            if (item.title.isEmpty ||
                normalizedCategory.isEmpty ||
                seenCategories.contains(normalizedCategory)) {
              return false;
            }
            seenCategories.add(normalizedCategory);
            return true;
          })
          .toList(growable: false);
    } catch (error) {
      AppLogger.log('Expert categories load failed: $error');
      _expertCategories = const [];
    } finally {
      _hasLoadedExpertCategories = true;
      notifyListeners();
    }
  }

  Future<void> syncExpertCategories() async {
    if (_hasLoadedExpertCategories) {
      return;
    }

    await loadExpertCategories();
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
          .select('category_id, user_unread')
          .eq('user_id', userId);

      final countsByCategory = <String, int>{};
      for (final item in List<Map<String, dynamic>>.from(response)) {
        final categoryId = (item['category_id'] ?? '').toString();
        final categoryKey = _chatPreviewKey(categoryId);
        final unreadCount =
            int.tryParse((item['user_unread'] ?? 0).toString()) ?? 0;
        countsByCategory[categoryKey] =
            (countsByCategory[categoryKey] ?? 0) +
            (_isActiveChat(userId, categoryId) ? 0 : unreadCount);
      }
      _setChatUnreadCounts(countsByCategory);
      _loadedChatUnreadForUserId = userId;
    } catch (_) {
      _setChatUnreadCounts(const {});
    } finally {
      _isLoadingChatUnreadCount = false;
      notifyListeners();
    }
  }

  Future<void> loadChatPreviews(String userId) async {
    if (userId.isEmpty || _isLoadingChatPreviews) {
      return;
    }

    _isLoadingChatPreviews = true;

    try {
      final conversationResponse = await Supabase.instance.client
          .from('conversations')
          .select(
            'category_id, last_message:chats!conversations_message_id_fkey(message, sender_id)',
          )
          .eq('user_id', userId);

      final conversations = List<Map<String, dynamic>>.from(
        conversationResponse,
      );
      final previews = <String, ChatPreview>{};
      for (final conversation in conversations) {
        final lastMessage = conversation['last_message'];
        if (lastMessage is! Map<String, dynamic>) {
          continue;
        }

        final text = (lastMessage['message'] ?? '').toString().trim();
        if (text.isEmpty) {
          continue;
        }

        previews[_chatPreviewKey(
          (conversation['category_id'] ?? '').toString(),
        )] = ChatPreview(
          message: text,
          senderId: (lastMessage['sender_id'] ?? '').toString().trim(),
        );
      }

      _chatPreviews = Map<String, ChatPreview>.unmodifiable(previews);
      _loadedChatPreviewsForUserId = userId;
      notifyListeners();
    } catch (error) {
      AppLogger.log('Chat previews load failed: $error');
    } finally {
      _isLoadingChatPreviews = false;
    }
  }

  Future<void> syncChatPreviews(String? userId) async {
    if (userId == null || userId.isEmpty) {
      if (_chatPreviews.isNotEmpty || _loadedChatPreviewsForUserId != null) {
        _chatPreviews = const {};
        _loadedChatPreviewsForUserId = null;
        notifyListeners();
      }
      return;
    }

    if (_loadedChatPreviewsForUserId == userId || _isLoadingChatPreviews) {
      return;
    }

    await loadChatPreviews(userId);
  }

  void _updateChatUnreadFromRecord(Map<String, dynamic> record) {
    final userId = (record['user_id'] ?? '').toString().trim();
    if (userId.isEmpty) {
      return;
    }

    final categoryId = (record['category_id'] ?? '').toString();
    final userUnread =
        int.tryParse((record['user_unread'] ?? 0).toString()) ?? 0;
    if (_isActiveChat(userId, categoryId) && userUnread > 0) {
      _clearChatUnreadCategory(categoryId);
      _scheduleActiveChatUnreadReset(userId, categoryId);
      unawaited(loadChatPreviews(userId));
      return;
    }

    unawaited(loadChatUnreadCount(userId));
    unawaited(loadChatPreviews(userId));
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
        _setChatUnreadCounts(const {});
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

  Future<void> resetChatUnreadCount(
    String userId, {
    String? categoryId,
    bool filterByCategory = false,
  }) async {
    if (userId.isEmpty) {
      return;
    }

    if (filterByCategory) {
      _clearChatUnreadCategory(categoryId);
    } else if (_chatUnreadCount != 0) {
      _setChatUnreadCounts(const {});
      notifyListeners();
    }

    try {
      var query = Supabase.instance.client
          .from('conversations')
          .update({'user_unread': 0})
          .eq('user_id', userId);
      if (filterByCategory) {
        query = categoryId == null || categoryId.isEmpty
            ? query.filter('category_id', 'is', null)
            : query.eq('category_id', categoryId);
      }
      await query;
      _loadedChatUnreadForUserId = userId;
      await loadChatUnreadCount(userId);
    } catch (_) {}
  }

  void registerActiveChat(String userId, String? categoryId) {
    if (userId.isEmpty) {
      return;
    }

    _activeChatUserId = userId;
    _activeChatCategoryKey = _chatPreviewKey(categoryId);
    _clearChatUnreadCategory(categoryId);
    unawaited(
      resetChatUnreadCount(
        userId,
        categoryId: categoryId,
        filterByCategory: true,
      ),
    );
  }

  void clearActiveChat(String userId, String? categoryId) {
    if (!_isActiveChat(userId, categoryId)) {
      return;
    }

    _flushActiveChatUnreadReset();
    _activeChatUserId = null;
    _activeChatCategoryKey = null;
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

  void requestSupportRefresh() {
    _supportRefreshAction?.call();
  }

  void registerSupportRefreshAction(Future<void> Function() action) {
    _supportRefreshAction = action;
  }

  void clearSupportRefreshAction() {
    _supportRefreshAction = null;
  }

  void registerOrdersRefreshAction(Future<void> Function() action) {
    _ordersRefreshAction = action;
  }

  void clearOrdersRefreshAction() {
    _ordersRefreshAction = null;
  }

  @override
  void dispose() {
    _activeChatUnreadResetTimer?.cancel();
    unawaited(_removeChatUnreadChannel());
    super.dispose();
  }
}
