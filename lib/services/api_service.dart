import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_interview/config/app_routes.dart';

class ApiService {
  static const String _configuredApiBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  // Android emulator reaches the host machine via 10.0.2.2.
  // For a physical device use your PC's LAN IP (e.g. http://192.168.1.10:5000);
  // for the iOS simulator use http://localhost:5000.
  static const String _deviceUrl = 'http://10.0.2.2:5000';

  static String get baseUrl {
    if (_configuredApiBase.isNotEmpty) {
      return _configuredApiBase;
    }
    if (kIsWeb) {
      // Chrome runs on the same machine as the backend.
      return 'http://localhost:5000';
    }
    return _deviceUrl;
  }

  // ── Token helpers ──────────────────────────────────────────────────
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt_token');
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt_token', token);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('user_name');
    await prefs.remove('user_id');
  }

  // ── Auth headers ───────────────────────────────────────────────────
  static Future<Map<String, String>> _headers({bool auth = false}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (auth) {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  // ── 401 handling ────────────────────────────────────────────────────
  // If a protected request comes back 401 (expired/invalid/missing token),
  // clear the stored token and send the user back to the login screen.
  // Guarded so a burst of concurrent 401s only triggers one redirect.
  static bool _redirectingToLogin = false;

  static Future<void> _handleAuthResponse(http.Response res) async {
    if (res.statusCode != 401) return;
    if (_redirectingToLogin) {
      await clearToken();
      return;
    }
    _redirectingToLogin = true;
    await clearToken();
    AppRoutes.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
    // Allow a future session to redirect again.
    Future.delayed(
      const Duration(seconds: 2),
      () => _redirectingToLogin = false,
    );
  }

  // ── GET ────────────────────────────────────────────────────────────
  static Future<http.Response> get(String path, {bool auth = true}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = await _headers(auth: auth);
    final res = await http.get(url, headers: headers);
    if (auth) await _handleAuthResponse(res);
    return res;
  }

  // ── POST ───────────────────────────────────────────────────────────
  static Future<http.Response> post(String path,
      {Map<String, dynamic>? body, bool auth = true}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = await _headers(auth: auth);
    final res = await http.post(url, headers: headers, body: jsonEncode(body));
    if (auth) await _handleAuthResponse(res);
    return res;
  }

  // ── PUT ────────────────────────────────────────────────────────────
  static Future<http.Response> put(String path,
      {Map<String, dynamic>? body, bool auth = true}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = await _headers(auth: auth);
    final res = await http.put(url, headers: headers, body: jsonEncode(body));
    if (auth) await _handleAuthResponse(res);
    return res;
  }

  // ── PATCH ───────────────────────────────────────────────────────────
  static Future<http.Response> patch(String path,
      {Map<String, dynamic>? body, bool auth = true}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = await _headers(auth: auth);
    final res = await http.patch(url, headers: headers, body: jsonEncode(body));
    if (auth) await _handleAuthResponse(res);
    return res;
  }

  // ── DELETE ──────────────────────────────────────────────────────────
  static Future<http.Response> delete(String path, {bool auth = true}) async {
    final url = Uri.parse('$baseUrl$path');
    final headers = await _headers(auth: auth);
    final res = await http.delete(url, headers: headers);
    if (auth) await _handleAuthResponse(res);
    return res;
  }
}
