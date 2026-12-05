import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage {
  static const _tokenKey = 'kaconnect_api_token';
  static const _cachedUserKey = 'kaconnect_cached_user_json';
  static const _lastSeenPatchKey = 'kaconnect_last_seen_patch';

  /// Production Kay-Anlog Connect backend URL (override with `--dart-define=API_BASE_URL=...`).
  static const String productionBaseUrl = 'https://ka-connect.onrender.com';

  /// Configured at build time via `--dart-define=API_BASE_URL=https://...`.
  /// Defaults to the hosted Kay-Anlog Connect backend so mobile & web sync on any network.
  static String get defaultBaseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) {
      return _normalize(envUrl);
    }
    return productionBaseUrl;
  }

  static String _normalize(String url) {
    var value = url.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  Future<String?> readToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<String?> readCachedUserJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_cachedUserKey);
  }

  Future<void> saveCachedUserJson(String userJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedUserKey, userJson);
  }

  Future<String?> readLastSeenPatch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastSeenPatchKey);
  }

  Future<void> saveLastSeenPatch(String patchKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSeenPatchKey, patchKey);
  }

  Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_cachedUserKey);
  }
}
