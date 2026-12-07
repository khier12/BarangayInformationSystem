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

/// Parsed payload for a tapped or received FCM notification used to route the user
/// to the relevant tab and detail modal.
class PushTapEvent {
  const PushTapEvent({
    required this.type,
    required this.title,
    required this.body,
    required this.urgent,
    this.advisoryId,
    this.requestId,
    this.incidentId,
    this.category,
    this.severity,
  });

  factory PushTapEvent.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    int? parseInt(dynamic raw) {
      if (raw == null) return null;
      if (raw is int) return raw;
      return int.tryParse(raw.toString().trim());
    }

    final rawType = (data['type']?.toString().trim().toLowerCase() ?? '');
    final channelId = data['channel_id']?.toString().trim() ?? '';
    final severity = data['severity']?.toString().trim().toLowerCase();
    final category = data['category']?.toString().trim().toLowerCase();
    final urgent = data['urgent']?.toString() == '1' ||
        channelId == 'kaconnect_urgent_alerts' ||
        severity == 'danger' ||
        category == 'class_suspension';

    return PushTapEvent(
      type: rawType.isNotEmpty ? rawType : (urgent ? 'civic_advisory' : 'general'),
      title: (message.notification?.title ?? data['title']?.toString() ?? 'Kay-Anlog Connect').trim(),
      body: (message.notification?.body ?? data['body']?.toString() ?? '').trim(),
      urgent: urgent,
      advisoryId: parseInt(data['advisory_id']),
      requestId: parseInt(data['request_id']),
      incidentId: parseInt(data['incident_id']),
      category: category?.isNotEmpty == true ? category : null,
      severity: severity?.isNotEmpty == true ? severity : null,
    );
  }

  final String type;
  final String title;
  final String body;
  final bool urgent;
  final int? advisoryId;
  final int? requestId;
  final int? incidentId;
  final String? category;
  final String? severity;

  bool get isServiceRequest => type == 'service_request' || type == 'certificate_issued';
  bool get isIncidentReport => type == 'incident_report';
  bool get isCivicAdvisory => type == 'civic_advisory' || (!isServiceRequest && !isIncidentReport);
}

/// Manages Firebase Cloud Messaging (FCM) initialization, permission requests,
/// foreground heads-up notifications, notification tap routing, and device token sync with Laravel.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const _nativeChannel = MethodChannel('com.example.kaconnect/notifications');

  Future<void>? _initFuture;
  bool _firebaseReady = false;
  bool _hasSyncedToken = false;
  bool _syncingToken = false;
  String? _lastKnownToken;
  PushTapEvent? _pendingTapEvent;
  final StreamController<PushTapEvent> _tapController = StreamController<PushTapEvent>.broadcast();
  final StreamController<PushTapEvent> _foregroundController = StreamController<PushTapEvent>.broadcast();
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  void Function(String token)? _onTokenRefreshCallback;
  VoidCallback? _onPushReceivedCallback;

  bool get isReady => _firebaseReady;
  bool get hasSyncedToken => _hasSyncedToken;
  Stream<PushTapEvent> get onNotificationTapped => _tapController.stream;
  Stream<PushTapEvent> get onForegroundNotification => _foregroundController.stream;

  /// Consumes any cold-start notification tap captured before the main shell mounted.
  PushTapEvent? consumePendingTapEvent() {
    final event = _pendingTapEvent;
    _pendingTapEvent = null;
    return event;
  }

  void _dispatchTapEvent(PushTapEvent event) {
    if (_tapController.hasListener) {
      _pendingTapEvent = null;
      _tapController.add(event);
    } else {
      _pendingTapEvent = event;
    }
  }

  @visibleForTesting
  void emitTapEventForTest(PushTapEvent event) {
    _dispatchTapEvent(event);
  }

  @visibleForTesting
  void clearPendingTapForTest() {
    _pendingTapEvent = null;
  }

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
      final event = PushTapEvent.fromRemoteMessage(message);
      final channelId = (message.data['channel_id'] as String?) ??
          (event.urgent ? 'kaconnect_urgent_alerts' : 'kaconnect_updates');

      if (Platform.isAndroid && event.body.isNotEmpty) {
        unawaited(
          _nativeChannel.invokeMethod<bool>('showLocalNotification', {
            'title': event.title,
            'body': event.body,
            'channelId': channelId,
            'urgent': event.urgent,
          }).catchError((_) => false),
        );
      }

      if (_foregroundController.hasListener) {
        _foregroundController.add(event);
      }
      _onPushReceivedCallback?.call();
    });

    _openedAppSub ??= FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final event = PushTapEvent.fromRemoteMessage(message);
      _dispatchTapEvent(event);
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
        _dispatchTapEvent(PushTapEvent.fromRemoteMessage(initial));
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
