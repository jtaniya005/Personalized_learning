import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const int dockerPort = 8000;

  /// Optional override via `--dart-define=API_BASE_URL=...`; defaults to local backend on port 8000.
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String _baseUrl = '';

  /// Google OAuth 2.0 Web Client ID used as `serverClientId` on mobile
  /// so Google issues an ID token for FastAPI.
  /// Pass via `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com`.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '636718829223-uk3qjut3h15vlblimfh6tq6r5m64glqq.apps.googleusercontent.com',
  );

  /// Google OAuth 2.0 Client ID used on Flutter Web (`clientId`).
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '580620131552-f5c620d1bmu992mvsnovj135l9vdhts3.apps.googleusercontent.com',
  );

  static bool isLocalUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.startsWith('http://localhost') ||
        lower.startsWith('http://127.0.0.1') ||
        lower.startsWith('http://10.0.2.2');
  }

  static bool isLegacyRemoteUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.contains('cleariq.freekey.ai');
  }

  static String get resolvedDefaultBaseUrl =>
      defaultBaseUrl.trim().isNotEmpty
          ? cleanUrl(defaultBaseUrl)
          : getLocalBaseUrl();

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('api_base_url')?.trim() ?? '';
    if (saved.isEmpty ||
        (defaultBaseUrl.trim().isEmpty && isLegacyRemoteUrl(saved))) {
      _baseUrl = resolvedDefaultBaseUrl;
      await prefs.setString('api_base_url', _baseUrl);
    } else {
      _baseUrl = cleanUrl(saved);
    }
  }

  static String cleanUrl(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  static String getLocalBaseUrl({int port = dockerPort}) {
    if (kIsWeb) return 'http://localhost:$port';
    if (Platform.isAndroid) return 'http://10.0.2.2:$port';
    return 'http://127.0.0.1:$port';
  }

  static String get baseUrl =>
      _baseUrl.isNotEmpty ? _baseUrl : resolvedDefaultBaseUrl;

  static String get apiV1Url {
    final base = cleanUrl(baseUrl);
    return base.endsWith('/api/v1') ? base : '$base/api/v1';
  }

  static Future<void> setBaseUrl(String url) async {
    _baseUrl = cleanUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base_url', _baseUrl);
  }
}
