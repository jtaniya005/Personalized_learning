import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const int dockerPort = 8000;
  static String _baseUrl = '';

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _baseUrl = prefs.getString('api_base_url') ?? getLocalBaseUrl();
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

  static String get baseUrl => _baseUrl.isNotEmpty ? _baseUrl : getLocalBaseUrl();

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
