import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import '../models/models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  String get displayMessage {
    if (fieldErrors.isNotEmpty) {
      final firstErrors = fieldErrors.values.first;
      if (firstErrors.isNotEmpty) {
        return firstErrors.first;
      }
    }
    return message;
  }

  @override
  String toString() => displayMessage;
}

class ApiClient {
  ApiClient({required String baseUrl, String? token, http.Client? client})
      : _client = client ?? http.Client() {
    _baseUrl = baseUrl;
    _token = token;
  }

  late String _baseUrl;
  String? _token;
  final http.Client _client;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  void updateBaseUrl(String baseUrl) {
    _baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  }

  void updateToken(String? token) {
    _token = token;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_baseUrl/api/v1$cleanPath').replace(queryParameters: query);
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final map = <String, String>{
      'Accept': 'application/json',
      'Cache-Control': 'no-cache',
    };
    if (jsonBody) {
      map['Content-Type'] = 'application/json; charset=UTF-8';
    }
    if (_token != null && _token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_token';
    }
    return map;
  }

  Future<Map<String, dynamic>> _handleResponse(http.Response response) async {
    Map<String, dynamic> decoded = const {};
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {
        // Non-JSON error body
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final fieldErrors = <String, List<String>>{};
    if (decoded['errors'] is Map<String, dynamic>) {
      for (final entry in (decoded['errors'] as Map<String, dynamic>).entries) {
        if (entry.value is List) {
          fieldErrors[entry.key] = (entry.value as List).map((e) => e.toString()).toList();
        }
      }
    }

    final message = (decoded['message'] as String?) ??
        'Something went wrong (HTTP ${response.statusCode}). Please try again.';
    throw ApiException(message, statusCode: response.statusCode, fieldErrors: fieldErrors);
  }

  Future<Map<String, dynamic>> _wrapRequest(
    Future<http.Response> Function() fn, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final response = await fn().timeout(timeout);
      return await _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Connection timed out. Please check your internet connection and try again.',
      );
    } on SocketException {
      throw const ApiException(
        'Unable to connect right now. Please check your internet connection and try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        'A network error occurred. Please check your internet connection and try again.',
      );
    }
  }

  Future<Map<String, dynamic>> checkHealth() {
    return _wrapRequest(() => _client.get(_uri('/health'), headers: _headers(jsonBody: false)));
  }

  Future<AppVersionInfo> fetchAppVersion() async {
    final data = await _wrapRequest(
      () => _client.get(_uri('/app-version'), headers: _headers(jsonBody: false)),
      timeout: const Duration(seconds: 30),
    );
    return AppVersionInfo.fromJson(data);
  }

  Future<({String token, UserModel user})> login({
    required String email,
    required String password,
    String deviceName = 'kaconnect-flutter',
  }) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/auth/login'),
          headers: _headers(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'device_name': deviceName,
          }),
        ));

    return (
      token: data['token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<({String token, UserModel user})> register({
    required String registrationCode,
    required String email,
    required String password,
    required String passwordConfirmation,
    String deviceName = 'kaconnect-flutter',
  }) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/auth/register'),
          headers: _headers(),
          body: jsonEncode({
            'registration_code': registrationCode.trim(),
            'email': email.trim(),
            'password': password,
            'password_confirmation': passwordConfirmation,
            'device_name': deviceName,
          }),
        ));

    return (
      token: data['token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<UserModel> fetchMe() async {
    final data = await _wrapRequest(
      () => _client.get(_uri('/auth/me'), headers: _headers(jsonBody: false)),
      timeout: const Duration(seconds: 30),
    );
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<UserModel> verifyResident(String registrationCode) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/account/verify'),
          headers: _headers(),
          body: jsonEncode({'registration_code': registrationCode.trim()}),
        ));
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _wrapRequest(() => _client.post(_uri('/auth/logout'), headers: _headers()));
    } catch (_) {
      // Ignore network failure during local sign-out
    }
  }

  Future<String> updatePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    final data = await _wrapRequest(() => _client.patch(
          _uri('/profile/password'),
          headers: _headers(),
          body: jsonEncode({
            'current_password': currentPassword,
            'password': password,
            'password_confirmation': passwordConfirmation,
          }),
        ));
    return (data['message'] as String?) ?? 'Password updated successfully.';
  }

  Future<String> requestPasswordReset(String email) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/auth/forgot-password'),
          headers: _headers(),
          body: jsonEncode({'email': email.trim()}),
        ));
    return (data['message'] as String?) ??
        'A password reset link has been sent to your email address.';
  }

  Future<DashboardData> fetchDashboard() async {
    final data = await _wrapRequest(
      () => _client.get(_uri('/dashboard'), headers: _headers(jsonBody: false)),
    );
    return DashboardData.fromJson(data);
  }

  Future<List<ServiceRequestModel>> fetchRequests({String? status, String? type}) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (type != null && type.isNotEmpty) query['type'] = type;

    final data = await _wrapRequest(
      () => _client.get(
        _uri('/requests', query.isEmpty ? null : query),
        headers: _headers(jsonBody: false),
      ),
    );
    return (data['requests'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ServiceRequestModel.fromJson)
        .toList();
  }

  Future<({ServiceRequestModel request, bool onlinePaymentAvailable})> fetchRequestDetail(int id) async {
    final data = await _wrapRequest(
      () => _client.get(_uri('/requests/$id'), headers: _headers(jsonBody: false)),
    );
    return (
      request: ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>),
      onlinePaymentAvailable: (data['online_payment_available'] as bool?) ?? false,
    );
  }

  Future<ServiceRequestModel> submitCertificateRequest({
    required String certificateType,
    required String purpose,
  }) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/requests/certificate'),
          headers: _headers(),
          body: jsonEncode({
            'certificate_type': certificateType,
            'purpose': purpose.trim(),
          }),
        ));
    return ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<ServiceRequestModel> submitBlotterRequest({
    String? respondent,
    required String incident,
    String? incidentDate,
  }) async {
    final data = await _wrapRequest(() => _client.post(
          _uri('/requests/blotter'),
          headers: _headers(),
          body: jsonEncode({
            'respondent': respondent?.trim(),
            'incident': incident.trim(),
            if (incidentDate != null && incidentDate.isNotEmpty) 'incident_date': incidentDate,
          }),
        ));
    return ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<({String message, ServiceRequestModel request})> selectCashPayment(int requestId) async {
    final data = await _wrapRequest(
      () => _client.post(_uri('/requests/$requestId/cash-payment'), headers: _headers()),
    );
    return (
      message: (data['message'] as String?) ?? 'Cash payment selected.',
      request: ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>),
    );
  }

  Future<({String message, String? checkoutUrl, ServiceRequestModel request})> startOnlinePayment(
    int requestId, {
    String provider = 'paypal',
  }) async {
    final data = await _wrapRequest(
      () => _client.post(
        _uri('/requests/$requestId/online-payment'),
        headers: _headers(),
        body: jsonEncode({'provider': provider}),
      ),
    );
    return (
      message: (data['message'] as String?) ?? 'Online checkout initialized.',
      checkoutUrl: data['checkout_url'] as String?,
      request: ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>),
    );
  }

  Future<({String status, bool checkingAvailable, ServiceRequestModel request})> checkPaymentStatus(
    String paymentPublicId,
  ) async {
    final data = await _wrapRequest(
      () => _client.get(_uri('/payments/$paymentPublicId/status'), headers: _headers(jsonBody: false)),
    );
    return (
      status: (data['status'] as String?) ?? 'pending',
      checkingAvailable: (data['checking_available'] as bool?) ?? true,
      request: ServiceRequestModel.fromJson(data['request'] as Map<String, dynamic>),
    );
  }

  Future<List<IncidentReportModel>> fetchIncidents({String? status}) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty) query['status'] = status;

    final data = await _wrapRequest(
      () => _client.get(
        _uri('/incidents', query.isEmpty ? null : query),
        headers: _headers(jsonBody: false),
      ),
    );
    return (data['incidents'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(IncidentReportModel.fromJson)
        .toList();
  }

  Future<IncidentReportModel> submitIncidentReport({
    String? category,
    required String location,
    required String description,
    required bool keepIdentityConfidential,
    XFile? evidence,
  }) async {
    try {
      final request = http.MultipartRequest('POST', _uri('/incidents'))
        ..headers['Accept'] = 'application/json'
        ..fields['location'] = location.trim()
        ..fields['description'] = description.trim()
        ..fields['keep_identity_confidential'] = keepIdentityConfidential ? '1' : '0';

      if (category != null && category.trim().isNotEmpty) {
        request.fields['category'] = category.trim();
      }

      if (_token != null && _token!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $_token';
      }

      if (evidence != null) {
        final bytes = await evidence.readAsBytes();
        final mimeType = lookupMimeType(evidence.name, headerBytes: bytes) ?? 'image/jpeg';
        final parts = mimeType.split('/');
        request.files.add(
          http.MultipartFile.fromBytes(
            'evidence',
            bytes,
            filename: evidence.name,
            contentType: MediaType(parts.first, parts.length > 1 ? parts[1] : 'jpeg'),
          ),
        );
      }

      final streamed = await _client.send(request).timeout(const Duration(seconds: 25));
      final response = await http.Response.fromStream(streamed);
      final data = await _handleResponse(response);
      return IncidentReportModel.fromJson(data['incident'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Upload timed out. Please check your connection and try again.');
    } on SocketException {
      throw const ApiException('Unable to connect right now. Please check your internet connection and try again.');
    } on http.ClientException {
      throw const ApiException('A network error occurred while uploading. Please try again.');
    }
  }

  Future<void> registerPushToken({
    required String token,
    String platform = 'android',
    String? deviceName,
  }) async {
    await _wrapRequest(
      () => _client.post(
        _uri('/devices/push-token'),
        headers: _headers(),
        body: jsonEncode({
          'token': token,
          'platform': platform,
          if (deviceName != null && deviceName.isNotEmpty) 'device_name': deviceName,
        }),
      ),
      timeout: const Duration(seconds: 15),
    );
  }

  Future<void> removePushToken(String token) async {
    await _wrapRequest(
      () => _client.delete(
        _uri('/devices/push-token'),
        headers: _headers(),
        body: jsonEncode({'token': token}),
      ),
      timeout: const Duration(seconds: 10),
    );
  }
}
