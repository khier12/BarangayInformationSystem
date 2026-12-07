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

  Future<void>? _initFuture;
  bool _firebaseReady = false;
  bool _hasSyncedToken = false;
  bool _syncingToken = false;
  String? _lastKnownToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  void Function(String token)? _onTokenRefreshCallback;
  VoidCallback? _onPushReceivedCallback;

  bool get isReady => _firebaseReady;
  bool get hasSyncedToken => _hasSyncedToken;

  bool get _isMobilePlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> initialize({
    void Function(String token)? onTokenRefreshed,
    VoidCallback? onPushReceived,
  }) async {
    _onTokenRefreshCallback = onTokenRefreshed ?? _onTokenRefreshCallback;
    _onPushReceivedCallback = onPushReceived ?? _onPushReceivedCallback;

    if (!_isMobilePlatform) {
      return;
    }

    _initFuture ??= _doInitialize();
    return _initFuture!;
  }

  Future<void> _doInitialize() async {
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
      _hasSyncedToken = false;
      _onTokenRefreshCallback?.call(newToken);
    });

    // Request notification permission asynchronously so it never blocks FCM token sync.
    unawaited(_requestNotificationPermission());

    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _onPushReceivedCallback?.call();
      }
    } catch (_) {
      // Ignore initial message read failure.
    }
  }

  Future<void> _requestNotificationPermission() async {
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
  }

  /// Registers the current device's FCM token with the authenticated resident session.
  Future<void> syncToken(ApiClient api) async {
    if (!_isMobilePlatform || api.token == null || api.token!.isEmpty || _syncingToken) {
      return;
    }

    _syncingToken = true;
    try {
      await initialize();
      if (!_firebaseReady) {
        return;
      }

      String? fcmToken;
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          // ignore: deprecated_member_use
          fcmToken = await FirebaseMessaging.instance.getToken();
          if (fcmToken != null && fcmToken.trim().isNotEmpty) {
            break;
          }
        } catch (_) {
          // Retry briefly if Google Play Services is still initializing.
        }
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }

      if (fcmToken == null || fcmToken.trim().isEmpty) {
        return;
      }
      _lastKnownToken = fcmToken.trim();
      await api.registerPushToken(
        token: _lastKnownToken!,
        platform: Platform.isIOS ? 'ios' : 'android',
        deviceName: Platform.isIOS ? 'iOS Device' : 'Android Device',
      );
      _hasSyncedToken = true;
    } catch (_) {
      // Never block sign-in or startup if push token registration fails offline.
    } finally {
      _syncingToken = false;
    }
  }

  /// Unregisters the current device token before logging out so this phone stops receiving personal pushes.
  Future<void> unregisterToken(ApiClient api) async {
    _hasSyncedToken = false;
    if (!_isMobilePlatform || api.token == null || api.token!.isEmpty) {
      return;
    }
    try {
      await initialize();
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
