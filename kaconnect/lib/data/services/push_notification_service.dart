import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';

/// Top-level background handler required by Firebase Messaging when the app is terminated/backgrounded.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Ignore when Firebase config is not bundled in local dev/test builds.
  }
}

/// Manages Firebase Cloud Messaging (FCM) initialization, permission requests,
/// foreground heads-up notifications, and device token sync with Laravel.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const _nativeChannel = MethodChannel('com.example.kaconnect/notifications');

  bool _initialized = false;
  bool _firebaseReady = false;
  String? _lastKnownToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  void Function(String token)? _onTokenRefreshCallback;
  VoidCallback? _onPushReceivedCallback;

  bool get isReady => _firebaseReady;

  bool get _isMobilePlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> initialize({
    void Function(String token)? onTokenRefreshed,
    VoidCallback? onPushReceived,
  }) async {
    _onTokenRefreshCallback = onTokenRefreshed ?? _onTokenRefreshCallback;
    _onPushReceivedCallback = onPushReceived ?? _onPushReceivedCallback;

    if (_initialized || !_isMobilePlatform) {
      return;
    }
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = true;
    } catch (_) {
      // Safe no-op when google-services.json is not present (e.g. widget tests or unsigned local builds).
      _firebaseReady = false;
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    try {
      if (Platform.isAndroid) {
        await _nativeChannel.invokeMethod<bool>('ensureChannels');
      }
    } catch (_) {
      // Non-fatal on emulators/test environments without MethodChannel.
    }

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {
      // Ignore permission prompt errors on unsupported platforms.
    }

    _foregroundMessageSub ??= FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? (message.data['title'] as String?) ?? 'Kay-Anlog Connect';
      final body = message.notification?.body ?? (message.data['body'] as String?) ?? '';
      final channelId = (message.data['channel_id'] as String?) ?? 'kaconnect_updates';
      final urgent = (message.data['urgent'] as String?) == '1' || channelId == 'kaconnect_urgent_alerts';

      if (Platform.isAndroid && body.isNotEmpty) {
        unawaited(
          _nativeChannel.invokeMethod<bool>('showLocalNotification', {
            'title': title,
            'body': body,
            'channelId': channelId,
            'urgent': urgent,
          }).catchError((_) => false),
        );
      }

      _onPushReceivedCallback?.call();
    });

    _openedAppSub ??= FirebaseMessaging.onMessageOpenedApp.listen((_) {
      _onPushReceivedCallback?.call();
    });

    // Classic FCM registration token stream pairs directly with FCM HTTP v1 `message.token`.
    // ignore: deprecated_member_use
    _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      _lastKnownToken = newToken;
      _onTokenRefreshCallback?.call(newToken);
    });

    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _onPushReceivedCallback?.call();
      }
    } catch (_) {
      // Ignore initial message read failure.
    }
  }

  /// Registers the current device's FCM token with the authenticated resident session.
  Future<void> syncToken(ApiClient api) async {
    if (!_isMobilePlatform || api.token == null || api.token!.isEmpty) {
      return;
    }

    if (!_initialized) {
      await initialize();
    }
    if (!_firebaseReady) {
      return;
    }

    try {
      // ignore: deprecated_member_use
      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken == null || fcmToken.trim().isEmpty) {
        return;
      }
      _lastKnownToken = fcmToken.trim();
      await api.registerPushToken(
        token: _lastKnownToken!,
        platform: Platform.isIOS ? 'ios' : 'android',
        deviceName: Platform.isIOS ? 'iOS Device' : 'Android Device',
      );
    } catch (_) {
      // Never block sign-in or startup if push token registration fails offline.
    }
  }

  /// Unregisters the current device token before logging out so this phone stops receiving personal pushes.
  Future<void> unregisterToken(ApiClient api) async {
    if (!_isMobilePlatform || api.token == null || api.token!.isEmpty) {
      return;
    }
    try {
      final tokenToRemove = _lastKnownToken ??
          // ignore: deprecated_member_use
          (_firebaseReady ? await FirebaseMessaging.instance.getToken() : null);
      if (tokenToRemove == null || tokenToRemove.trim().isEmpty) {
        return;
      }
      await api.removePushToken(tokenToRemove.trim());
    } catch (_) {
      // Best-effort cleanup on logout.
    }
  }
}
