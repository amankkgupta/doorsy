import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    debugPrint(
      'FCM background message: ${message.messageId ?? 'no-message-id'}',
    );
    debugPrint('FCM background title: ${message.notification?.title ?? ''}');
    debugPrint('FCM background body: ${message.notification?.body ?? ''}');
  } catch (_) {}
}

class NotificationService {
  NotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static bool _isInitialized = false;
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

      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        await _messaging.setAutoInitEnabled(true);
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        debugPrint('FCM token: $token');
      }

      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        debugPrint('FCM token refreshed: $token');
      });

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        debugPrint(
          'FCM foreground message: ${message.messageId ?? 'no-message-id'}',
        );
        debugPrint('FCM foreground title: ${message.notification?.title ?? ''}');
        debugPrint('FCM foreground body: ${message.notification?.body ?? ''}');
      });

      _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
        message,
      ) {
        debugPrint(
          'FCM notification opened: ${message.messageId ?? 'no-message-id'}',
        );
        debugPrint('FCM opened title: ${message.notification?.title ?? ''}');
        debugPrint('FCM opened body: ${message.notification?.body ?? ''}');
      });

      _isInitialized = true;
    } catch (error) {
      debugPrint('FCM initialization skipped: $error');
    }
  }

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
  }
}
