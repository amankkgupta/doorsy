import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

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
  static bool _isInitialized = false;
  static bool _hasConfiguredMessaging = false;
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
      }

      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        AppLogger.log('FCM token refreshed: $token');
      });

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        AppLogger.log(
          'FCM foreground message: ${message.messageId ?? 'no-message-id'}',
        );
        AppLogger.log('FCM foreground title: ${message.notification?.title ?? ''}');
        AppLogger.log('FCM foreground body: ${message.notification?.body ?? ''}');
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
}
