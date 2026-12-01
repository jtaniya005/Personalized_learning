import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Centralized API configuration for Learn Buddy.
/// Manages both Remote Cloud Backend and Local (Docker / Dev) environments.
class ApiConfig {
  static const String keyBaseUrl = 'app_api_base_url';
  static const String keyUseRemote = 'app_use_remote_backend';

  // Remote Production Server (https://cleariq.freekey.ai:9009/docs)
  static const String remoteBaseUrl = 'https://cleariq.freekey.ai:9009';

  // Local Default Ports
  static const int dockerPort = 2500;
  static const int devPort = 8000;

  static String? _activeBaseUrl;

  /// Returns the local address depending on platform (Web, Android emulator, iOS/Desktop)
  static String getLocalBaseUrl({int port = dockerPort}) {
    if (kIsWeb) {
      return 'http://localhost:$port';
    }
    if (!kIsWeb && Platform.isAndroid) {
      return 'http://10.0.2.2:$port';
    }
    return 'http://localhost:$port';
  }

  /// Default active URL on first app launch (defaults to Remote Backend)
  static String get defaultBaseUrl => remoteBaseUrl;

  /// The active base URL without trailing slash (e.g. 'https://cleariq.freekey.ai:9009')
  static String get baseUrl {
    return _activeBaseUrl ?? defaultBaseUrl;
  }

  /// Base URL formatted for Auth, Students, and Users API (/api/v1)
  static String get apiV1Url => '$baseUrl/api/v1';

  /// Whether current active backend is pointing to the remote server
  static bool get isRemote => baseUrl.contains('cleariq.freekey.ai');

  /// Initialize and load saved URL from SharedPreferences
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(keyBaseUrl) ?? 
                       prefs.getString('voice_chat_base_url') ?? 
                       prefs.getString('voice_assistant_base_url');

      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _activeBaseUrl = cleanUrl(savedUrl);
      } else {
        final useRemote = prefs.getBool(keyUseRemote) ?? true;
        _activeBaseUrl = useRemote ? remoteBaseUrl : getLocalBaseUrl();
      }
    } catch (_) {
      _activeBaseUrl = defaultBaseUrl;
    }
  }

  /// Update backend base URL and persist across the app
  static Future<void> setBaseUrl(String newUrl) async {
    final cleaned = cleanUrl(newUrl);
    _activeBaseUrl = cleaned;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(keyBaseUrl, cleaned);
      await prefs.setString('voice_chat_base_url', cleaned);
      await prefs.setString('voice_assistant_base_url', cleaned);
      await prefs.setBool(keyUseRemote, cleaned.contains('cleariq.freekey.ai'));
    } catch (_) {}
  }

  /// Switch between Remote and Local with a single call
  static Future<void> toggleRemote(bool useRemote) async {
    final target = useRemote ? remoteBaseUrl : getLocalBaseUrl();
    await setBaseUrl(target);
  }

  /// Cleans raw URLs (removes /docs, /api/v1, or trailing slashes if entered by user)
  static String cleanUrl(String raw) {
    var url = raw.trim();
    if (url.endsWith('/docs')) {
      url = url.substring(0, url.length - 5);
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.endsWith('/api/v1')) {
      url = url.substring(0, url.length - 7);
    }
    return url;
  }
}
