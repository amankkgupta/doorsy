import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    AppLogger.log(
      'FCM background message: ${message.messageId ?? 'no-message-id'}',
    );
    AppLogger.log('FCM background title: ${message.notification?.title ?? ''}');
    AppLogger.log('FCM background body: ${message.notification?.body ?? ''}');
  } catch (_) {}
}

class NotificationService {
  NotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final SupabaseClient _supabase = Supabase.instance.client;
  static bool _isInitialized = false;
  static bool _hasConfiguredMessaging = false;
  static String? _currentUserId;
  static String? _lastActiveStateUserId;
  static bool? _lastReportedIsActive;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static StreamSubscription<RemoteMessage>? _openedAppSubscription;

  static Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      _isInitialized = true;
    } catch (error) {
      AppLogger.log('FCM initialization skipped: $error');
    }
  }

  static Future<void> requestPermissionAfterSignIn() async {
    if (!_isInitialized) {
      await initialize();
    }

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      await _messaging.setAutoInitEnabled(true);

      if (_hasConfiguredMessaging) {
        return;
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        AppLogger.log('FCM token: $token');
        await _upsertTokenIfUserAvailable(token);
      }

      _tokenSubscription = _messaging.onTokenRefresh.listen((token) async {
        AppLogger.log('FCM token refreshed: $token');
        await _upsertTokenIfUserAvailable(token);
      });

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        AppLogger.log(
          'FCM foreground message: ${message.messageId ?? 'no-message-id'}',
        );
        AppLogger.log(
          'FCM foreground title: ${message.notification?.title ?? ''}',
        );
        AppLogger.log(
          'FCM foreground body: ${message.notification?.body ?? ''}',
        );
      });

      _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
        message,
      ) {
        AppLogger.log(
          'FCM notification opened: ${message.messageId ?? 'no-message-id'}',
        );
        AppLogger.log('FCM opened title: ${message.notification?.title ?? ''}');
        AppLogger.log('FCM opened body: ${message.notification?.body ?? ''}');
      });

      _hasConfiguredMessaging = true;
    } catch (error) {
      AppLogger.log('FCM permission request skipped: $error');
    }
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
  }

  static Future<void> bindUserAndSyncToken(String userId) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      return;
    }

    _currentUserId = normalizedUserId;
    if (_lastActiveStateUserId != normalizedUserId) {
      _lastActiveStateUserId = null;
      _lastReportedIsActive = null;
    }
    final token = await _messaging.getToken();
    if (token == null || token.isEmpty) {
      AppLogger.log('FCM token unavailable for user $normalizedUserId');
      return;
    }

    await _upsertUserFcmToken(userId: normalizedUserId, fcmToken: token);
  }

  static Future<void> updateCurrentUserActiveState(bool isActive) async {
    final fallbackUserId = Supabase.instance.client.auth.currentUser?.id;
    final userId = (_currentUserId ?? fallbackUserId ?? '').trim();
    if (userId.isEmpty) {
      return;
    }

    _currentUserId = userId;
    if (_lastActiveStateUserId == userId && _lastReportedIsActive == isActive) {
      return;
    }

    _lastActiveStateUserId = userId;
    _lastReportedIsActive = isActive;

    try {
      await _supabase
          .from('fcmtokens')
          .update({'is_active': isActive})
          .eq('user_id', userId);
      AppLogger.log('FCM active state updated for user $userId: $isActive');
    } catch (error) {
      if (_lastActiveStateUserId == userId &&
          _lastReportedIsActive == isActive) {
        _lastActiveStateUserId = null;
        _lastReportedIsActive = null;
      }
      AppLogger.log(
        'Failed to update FCM active state for user $userId: $error',
      );
    }
  }

  static Future<void> markCurrentUserInactive() async {
    await updateCurrentUserActiveState(false);
  }

  static Future<void> _upsertTokenIfUserAvailable(String token) async {
    final userId = _currentUserId;
    if (userId == null || userId.isEmpty || token.isEmpty) {
      return;
    }
    await _upsertUserFcmToken(userId: userId, fcmToken: token);
  }

  static Future<void> _upsertUserFcmToken({
    required String userId,
    required String fcmToken,
  }) async {
    try {
      await _supabase.from('fcmtokens').upsert({
        'user_id': userId,
        'fcmtoken': fcmToken,
        'is_active': true,
      }, onConflict: 'user_id');
      AppLogger.log('FCM token synced for user $userId');
    } catch (error) {
      AppLogger.log('Failed to sync FCM token for user $userId: $error');
    }
  }
}
