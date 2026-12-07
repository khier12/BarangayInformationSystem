import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../services/app_version.dart';
import '../services/push_notification_service.dart';
import '../services/session_storage.dart';

class AppController extends ChangeNotifier {
  AppController({
    SessionStorage? storage,
    ApiClient? apiClient,
  })  : _storage = storage ?? SessionStorage(),
        _api = apiClient ?? ApiClient(baseUrl: SessionStorage.defaultBaseUrl);

  final SessionStorage _storage;
  final ApiClient _api;

  bool _initializing = true;
  bool _loadingDashboard = false;
  bool _refreshing = false;
  bool _pendingSilentRefresh = false;
  bool _hasPromptedUpdate = false;
  bool _hasCheckedWhatsNew = false;
  String? _lastSyncFingerprint;
  String? _error;
  UserModel? _user;
  DashboardData? _dashboard;
  List<ServiceRequestModel> _requests = const [];
  List<IncidentReportModel> _incidents = const [];
  AppVersionInfo? _latestVersionInfo;

  bool get isInitializing => _initializing;
  bool get isLoadingDashboard => _loadingDashboard;
  bool get hasPromptedUpdate => _hasPromptedUpdate;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get isVerifiedResident => _user?.isVerifiedResident ?? false;
  UserModel? get user => _user;
  DashboardData? get dashboard => _dashboard;
  List<ServiceRequestModel> get requests => _requests;
  List<IncidentReportModel> get incidents => _incidents;
  AppVersionInfo? get latestVersionInfo => _latestVersionInfo;

  void markUpdatePrompted() {
    _hasPromptedUpdate = true;
  }

  Future<bool> claimWhatsNewForPatch(int patchNumber) async {
    if (_hasCheckedWhatsNew) return false;
    _hasCheckedWhatsNew = true;
    final key = '${AppVersionConfig.currentVersion}+${AppVersionConfig.currentBuild}:p$patchNumber';
    final lastSeen = await _storage.readLastSeenPatch();
    if (lastSeen == key) return false;
    await _storage.saveLastSeenPatch(key);
    return true;
  }

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();

    unawaited(
      PushNotificationService.instance.initialize(
        onTokenRefreshed: (_) => unawaited(PushNotificationService.instance.syncToken(_api)),
        onPushReceived: () => unawaited(refreshAll(silent: true)),
      ),
    );

    final savedToken = await _storage.readToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      _api.updateToken(savedToken);

      final cachedUser = await _restoreCachedUser();
      if (cachedUser != null) {
        // Restore cached resident session immediately so cold-starting backend
        // or brief weak signal never blocks startup or falsely logs out users.
        _user = cachedUser;
        _initializing = false;
        notifyListeners();
        unawaited(_verifySessionInBackground());
        unawaited(PushNotificationService.instance.syncToken(_api));
        return;
      }

      try {
        _user = await _api.fetchMe();
        await _persistUser(_user!);
        unawaited(PushNotificationService.instance.syncToken(_api));
        if (_user!.isVerifiedResident) {
          await refreshAll(silent: true);
        }
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) {
          await _clearLocalSession();
        }
      } catch (_) {
        // Transient network/timeout error without a local cache — keep token
        // intact and let the user retry or sign in once online.
      }
    }

    _initializing = false;
    notifyListeners();
  }

  Future<void> _verifySessionInBackground() async {
    try {
      final freshUser = await _api.fetchMe();
      _user = freshUser;
      await _persistUser(freshUser);
      if (!PushNotificationService.instance.hasSyncedToken) {
        unawaited(PushNotificationService.instance.syncToken(_api));
      }
      if (freshUser.isVerifiedResident) {
        await refreshAll(silent: true);
      } else {
        notifyListeners();
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _clearLocalSession();
        notifyListeners();
      }
    } catch (_) {
      // Keep cached session active while offline or while Render wakes up.
    }
  }

  Future<UserModel?> _restoreCachedUser() async {
    try {
      final raw = await _storage.readCachedUserJson();
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserModel.fromJson(decoded);
      }
    } catch (_) {
      // Ignore corrupt cache entry.
    }
    return null;
  }

  Future<void> _persistUser(UserModel user) async {
    try {
      await _storage.saveCachedUserJson(jsonEncode(user.toJson()));
    } catch (_) {
      // Non-critical cache write failure.
    }
  }

  Future<void> _clearLocalSession() async {
    await _storage.clearToken();
    _api.updateToken(null);
    _user = null;
    _dashboard = null;
    _requests = const [];
    _incidents = const [];
    _lastSyncFingerprint = null;
    _error = null;
  }

  Future<void> login({required String email, required String password}) async {
    final result = await _api.login(email: email, password: password);
    await _storage.saveToken(result.token);
    _api.updateToken(result.token);
    _user = result.user;
    await _persistUser(result.user);
    _error = null;
    _lastSyncFingerprint = null;
    notifyListeners();

    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
    unawaited(PushNotificationService.instance.syncToken(_api));
  }

  Future<void> register({
    required String registrationCode,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final result = await _api.register(
      registrationCode: registrationCode,
      email: email,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
    await _storage.saveToken(result.token);
    _api.updateToken(result.token);
    _user = result.user;
    await _persistUser(result.user);
    _error = null;
    _lastSyncFingerprint = null;
    notifyListeners();

    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
    unawaited(PushNotificationService.instance.syncToken(_api));
  }

  Future<void> verifyResident(String registrationCode) async {
    _user = await _api.verifyResident(registrationCode);
    await _persistUser(_user!);
    notifyListeners();
    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
  }

  Future<void> refreshAll({bool silent = false}) async {
    if (!isVerifiedResident) return;
    if (!PushNotificationService.instance.hasSyncedToken) {
      unawaited(PushNotificationService.instance.syncToken(_api));
    }
    if (_refreshing) {
      if (silent) {
        _pendingSilentRefresh = true;
      }
      return;
    }
    _refreshing = true;
    _pendingSilentRefresh = false;
    if (!silent) {
      _loadingDashboard = true;
      _error = null;
      notifyListeners();
    }

    var shouldNotify = !silent;
    try {
      final results = await Future.wait<dynamic>([
        _api.fetchDashboard(),
        _api.fetchRequests(),
        _api.fetchIncidents(),
      ]);

      final nextDashboard = results[0] as DashboardData;
      final nextRequests = results[1] as List<ServiceRequestModel>;
      final nextIncidents = results[2] as List<IncidentReportModel>;
      final nextFingerprint = _buildSyncFingerprint(
        nextDashboard,
        nextRequests,
        nextIncidents,
      );

      final changed = nextFingerprint != _lastSyncFingerprint || _error != null;
      _dashboard = nextDashboard;
      _user = nextDashboard.user;
      _requests = nextRequests;
      _incidents = nextIncidents;
      _lastSyncFingerprint = nextFingerprint;
      _error = null;

      if (changed) {
        shouldNotify = true;
        unawaited(_persistUser(nextDashboard.user));
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _clearLocalSession();
        shouldNotify = true;
      } else if (!silent) {
        _error = e.toString();
        shouldNotify = true;
      }
    } catch (e) {
      if (!silent) {
        _error = e.toString();
        shouldNotify = true;
      }
    } finally {
      _refreshing = false;
      _loadingDashboard = false;
      if (shouldNotify) {
        notifyListeners();
      }
      if (_pendingSilentRefresh && isVerifiedResident) {
        _pendingSilentRefresh = false;
        unawaited(refreshAll(silent: true));
      }
    }
  }

  String _buildSyncFingerprint(
    DashboardData dashboard,
    List<ServiceRequestModel> requests,
    List<IncidentReportModel> incidents,
  ) {
    final buf = StringBuffer()
      ..write(dashboard.user.id)
      ..write('|')
      ..write(dashboard.user.isVerifiedResident)
      ..write('|')
      ..write(dashboard.totalCertificates)
      ..write('|')
      ..write(dashboard.services.length)
      ..write('|')
      ..write(dashboard.mayaPaymentEnabled)
      ..write(':')
      ..write(dashboard.paypalPaymentEnabled)
      ..write('|')
      ..write(dashboard.activeRequest?.id ?? 0)
      ..write(':')
      ..write(dashboard.activeRequest?.status ?? '')
      ..write(':')
      ..write(dashboard.activeRequest?.displayStatus ?? '')
      ..write('|')
      ..write(dashboard.civicSafety?.overallLevel ?? '')
      ..write(':')
      ..write(dashboard.civicSafety?.heatIndexC?.toStringAsFixed(1) ?? '')
      ..write(':')
      ..write(dashboard.civicSafety?.usAqi ?? '')
      ..write(':')
      ..write(dashboard.civicSafety?.suspensionDetected ?? false)
      ..write('|');

    for (final adv in dashboard.advisories) {
      buf
        ..write(adv.id)
        ..write(':')
        ..write(adv.severity)
        ..write(':')
        ..write(adv.title)
        ..write(',');
    }
    buf.write('|');

    for (final r in requests) {
      buf
        ..write(r.id)
        ..write(':')
        ..write(r.status)
        ..write(':')
        ..write(r.displayStatus)
        ..write(':')
        ..write(r.responseNote ?? '')
        ..write(':')
        ..write(r.updatedAt?.millisecondsSinceEpoch ?? 0)
        ..write(':')
        ..write(r.latestPayment?.provider ?? '')
        ..write(':')
        ..write(r.latestPayment?.status ?? '')
        ..write(':')
        ..write(r.latestPayment?.receiptNumber ?? '')
        ..write(':')
        ..write(r.blotter?.status ?? '')
        ..write(':')
        ..write(r.blotter?.updates.length ?? 0)
        ..write(':')
        ..write(r.certificateReleased)
        ..write(',');
    }
    buf.write('|');
    for (final inc in incidents) {
      buf
        ..write(inc.id)
        ..write(':')
        ..write(inc.status)
        ..write(':')
        ..write(inc.updates.length)
        ..write(',');
    }
    return buf.toString();
  }

  Future<ServiceRequestModel> submitCertificateRequest({
    required String certificateType,
    required String purpose,
  }) async {
    final created = await _api.submitCertificateRequest(
      certificateType: certificateType,
      purpose: purpose,
    );
    await refreshAll(silent: true);
    return created;
  }

  Future<ServiceRequestModel> submitBlotterRequest({
    String? respondent,
    required String incident,
    String? incidentDate,
  }) async {
    final created = await _api.submitBlotterRequest(
      respondent: respondent,
      incident: incident,
      incidentDate: incidentDate,
    );
    await refreshAll(silent: true);
    return created;
  }

  Future<({ServiceRequestModel request, bool onlinePaymentAvailable})> getRequestDetail(int id) {
    return _api.fetchRequestDetail(id);
  }

  Future<({String message, ServiceRequestModel request})> selectCashPayment(int requestId) async {
    final result = await _api.selectCashPayment(requestId);
    await refreshAll(silent: true);
    return result;
  }

  Future<({String message, String? checkoutUrl, ServiceRequestModel request})> startOnlinePayment(
    int requestId, {
    String provider = 'paypal',
  }) async {
    final result = await _api.startOnlinePayment(requestId, provider: provider);
    await refreshAll(silent: true);
    return result;
  }

  Future<({String status, bool checkingAvailable, ServiceRequestModel request})> checkPaymentStatus(
    String paymentPublicId,
  ) async {
    final result = await _api.checkPaymentStatus(paymentPublicId);
    await refreshAll(silent: true);
    return result;
  }

  Future<IncidentReportModel> submitIncidentReport({
    required String category,
    required String location,
    required String description,
    required bool keepIdentityConfidential,
    XFile? evidence,
  }) async {
    final created = await _api.submitIncidentReport(
      category: category,
      location: location,
      description: description,
      keepIdentityConfidential: keepIdentityConfidential,
      evidence: evidence,
    );
    await refreshAll(silent: true);
    return created;
  }

  Future<String> updatePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) {
    return _api.updatePassword(
      currentPassword: currentPassword,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }

  Future<String> requestPasswordReset(String email) {
    return _api.requestPasswordReset(email);
  }

  Future<AppVersionInfo> checkAppUpdate() async {
    final info = await _api.fetchAppVersion();
    final changed = _latestVersionInfo?.latestVersion != info.latestVersion ||
        _latestVersionInfo?.latestBuild != info.latestBuild;
    _latestVersionInfo = info;
    if (changed) {
      notifyListeners();
    }
    return info;
  }

  Future<void> logout() async {
    await PushNotificationService.instance.unregisterToken(_api);
    await _api.logout();
    await _clearLocalSession();
    notifyListeners();
  }
}
