import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/api_client.dart';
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
  String? _error;
  UserModel? _user;
  DashboardData? _dashboard;
  List<ServiceRequestModel> _requests = const [];
  List<IncidentReportModel> _incidents = const [];
  AppVersionInfo? _latestVersionInfo;

  bool get isInitializing => _initializing;
  bool get isLoadingDashboard => _loadingDashboard;
  String? get error => _error;
  bool get isAuthenticated => _user != null;
  bool get isVerifiedResident => _user?.isVerifiedResident ?? false;
  UserModel? get user => _user;
  DashboardData? get dashboard => _dashboard;
  List<ServiceRequestModel> get requests => _requests;
  List<IncidentReportModel> get incidents => _incidents;
  AppVersionInfo? get latestVersionInfo => _latestVersionInfo;

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();

    final savedToken = await _storage.readToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      _api.updateToken(savedToken);
      try {
        _user = await _api.fetchMe();
        if (_user!.isVerifiedResident) {
          await refreshAll(silent: true);
        }
      } catch (_) {
        await _storage.clearToken();
        _api.updateToken(null);
        _user = null;
      }
    }

    _initializing = false;
    notifyListeners();
  }

  Future<void> login({required String email, required String password}) async {
    final result = await _api.login(email: email, password: password);
    await _storage.saveToken(result.token);
    _api.updateToken(result.token);
    _user = result.user;
    _error = null;
    notifyListeners();

    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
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
    _error = null;
    notifyListeners();

    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
  }

  Future<void> verifyResident(String registrationCode) async {
    _user = await _api.verifyResident(registrationCode);
    notifyListeners();
    if (_user!.isVerifiedResident) {
      await refreshAll(silent: true);
    }
  }

  Future<void> refreshAll({bool silent = false}) async {
    if (!isVerifiedResident) return;
    if (_refreshing && silent) return;
    _refreshing = true;
    if (!silent) {
      _loadingDashboard = true;
      _error = null;
      notifyListeners();
    }

    try {
      final results = await Future.wait<dynamic>([
        _api.fetchDashboard(),
        _api.fetchRequests(),
        _api.fetchIncidents(),
      ]);

      _dashboard = results[0] as DashboardData;
      _user = _dashboard!.user;
      _requests = results[1] as List<ServiceRequestModel>;
      _incidents = results[2] as List<IncidentReportModel>;
      _error = null;
    } catch (e) {
      if (!silent) {
        _error = e.toString();
      }
    } finally {
      _refreshing = false;
      _loadingDashboard = false;
      notifyListeners();
    }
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
    int requestId,
  ) async {
    final result = await _api.startOnlinePayment(requestId);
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
    _latestVersionInfo = info;
    notifyListeners();
    return info;
  }

  Future<void> logout() async {
    await _api.logout();
    await _storage.clearToken();
    _api.updateToken(null);
    _user = null;
    _dashboard = null;
    _requests = const [];
    _incidents = const [];
    _error = null;
    notifyListeners();
  }
}
