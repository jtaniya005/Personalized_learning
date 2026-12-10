import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../config/api_config.dart';
import '../state/app_settings.dart';

class AuthService {
  static String? _cachedToken;
  static Map<String, dynamic>? _cachedUser;
  static String? _customHost;

  static String _activePort = '8000';
  static String get baseUrl {
    if (_customHost != null && _customHost!.isNotEmpty) {
      final host = _customHost!.trim().replaceAll(RegExp(r'/+$'), '');
      return host.endsWith('/api/v1') ? host : '$host/api/v1';
    }
    return ApiConfig.apiV1Url;
  }

  static void setActivePort(String port) {
    _activePort = port;
    final intPort = int.tryParse(port) ?? ApiConfig.dockerPort;
    ApiConfig.setBaseUrl(ApiConfig.getLocalBaseUrl(port: intPort));
  }

  static void setCustomHost(String host) {
    _customHost = host;
  }

  static Map<String, dynamic>? get currentUser => _cachedUser;

  static Future<String?> getAccessToken() => _getToken();

  static Future<String?> _getToken() async {
    if (_cachedToken != null) return _cachedToken;
    final prefs = await SharedPreferences.getInstance();
    _cachedToken = prefs.getString('auth_jwt_token');
    if (_cachedToken != null) return _cachedToken;

    // Fallback to Firebase token if logged in through Firebase
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        return await user.getIdToken();
      }
    } catch (_) {}
    return null;
  }

  static Future<void> _saveSession(String token, Map<String, dynamic> user) async {
    _cachedToken = token;
    _cachedUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_jwt_token', token);
    await prefs.setString('auth_user_json', jsonEncode(user));
  }

  static Future<void> logout() async {
    _cachedToken = null;
    _cachedUser = null;
    examTargetDateNotifier.value = '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_jwt_token');
    await prefs.remove('auth_user_json');
    await prefs.remove('pref_exam_target_date');
    await prefs.remove('local_recent_quiz_attempts_v1');
    try {
      await _buildGoogleSignIn().signOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }

  static GoogleSignIn _buildGoogleSignIn() {
    if (kIsWeb) {
      final webClientId = ApiConfig.googleWebClientId.trim();
      return GoogleSignIn(
        clientId: webClientId.isNotEmpty ? webClientId : null,
        scopes: const ['email', 'profile'],
      );
    }
    final clientId = ApiConfig.googleServerClientId.trim();
    return GoogleSignIn(
      serverClientId: clientId.isNotEmpty ? clientId : null,
      scopes: const ['email', 'profile'],
    );
  }

  static List<MapEntry<String?, String>> _candidateApiBases() {
    final useFixedHost = (_customHost != null && _customHost!.isNotEmpty) ||
        ApiConfig.baseUrl.startsWith('https://');
    if (useFixedHost) {
      return <MapEntry<String?, String>>[MapEntry(null, baseUrl)];
    }
    final ports = [_activePort, _activePort == '8000' ? '8001' : '8000'];
    return ports
        .map((p) => MapEntry<String?, String>(
              p,
              '${ApiConfig.getLocalBaseUrl(port: int.tryParse(p) ?? ApiConfig.dockerPort)}/api/v1',
            ))
        .toList();
  }

  static Future<Map<String, dynamic>> _postAuth({
    required String path,
    required Map<String, dynamic> body,
    int expectedStatus = 200,
    String fallbackError = 'Authentication failed',
  }) async {
    final candidates = _candidateApiBases();
    String lastError = fallbackError;

    for (final entry in candidates) {
      final candidateBase = entry.value;
      final url = Uri.parse('$candidateBase$path');
      try {
        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        ).timeout(const Duration(seconds: 8));

        if (entry.key != null && entry.key != _activePort) {
          setActivePort(entry.key!);
        }
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode == expectedStatus) {
          final token = data['access_token'] as String;
          final user = data['user'] as Map<String, dynamic>;
          await _saveSession(token, user);
          return {
            'success': true,
            'user': user,
            'is_new_user': data['is_new_user'] == true,
          };
        }
        return {
          'success': false,
          'message': (data['detail'] ?? fallbackError).toString(),
        };
      } catch (e) {
        lastError = 'Network error: $e';
      }
    }
    return {'success': false, 'message': lastError};
  }

  static Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token');
    final userJson = prefs.getString('auth_user_json');
    if (token != null && userJson != null) {
      _cachedToken = token;
      _cachedUser = jsonDecode(userJson);
      return true;
    }
    return false;
  }

  /// Send 6-digit email verification OTP via backend SMTP
  static Future<Map<String, dynamic>> sendEmailOtp({
    required String email,
    String purpose = 'register',
  }) async {
    final candidates = _candidateApiBases();
    String lastError = 'Could not send OTP right now. Please try again.';

    for (final entry in candidates) {
      final url = Uri.parse('${entry.value}/auth/send-otp');
      try {
        final response = await http
            .post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'email': email.trim().toLowerCase(),
                'purpose': purpose,
              }),
            )
            .timeout(const Duration(seconds: 22));

        if (entry.key != null && entry.key != _activePort) {
          setActivePort(entry.key!);
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return {
            'success': true,
            'message': (data['message'] ?? 'OTP sent to your email.').toString(),
            'cooldown_seconds': (data['cooldown_seconds'] as num?)?.toInt() ?? 60,
          };
        }
        return {
          'success': false,
          'message': (data['detail'] ?? 'Failed to send OTP').toString(),
        };
      } catch (e) {
        lastError = 'Network error: $e';
      }
    }
    return {'success': false, 'message': lastError};
  }

  /// Verify 6-digit email OTP and register student in backend DB
  static Future<Map<String, dynamic>> registerWithOtp({
    required String name,
    required String email,
    required String password,
    required String otp,
    required int studentClass,
    String? school,
    String? board,
    String? stream,
    List<String>? subjects,
    double? previousClassPercentage,
  }) async {
    return _postAuth(
      path: '/auth/register-with-otp',
      expectedStatus: 201,
      fallbackError: 'OTP verification failed',
      body: {
        'name': name,
        'email': email.trim().toLowerCase(),
        'password': password,
        'otp': otp.trim(),
        'student_class': studentClass,
        'school': school,
        'board': board,
        'stream': stream,
        'subjects': subjects ?? [],
        if (previousClassPercentage != null)
          'previous_class_percentage': previousClassPercentage,
      },
    );
  }

  /// Register student in backend DB with unique ID (legacy direct endpoint)
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required int studentClass,
    String? school,
    String? board,
    String? stream,
    List<String>? subjects,
    double? previousClassPercentage,
  }) async {
    return _postAuth(
      path: '/auth/register',
      expectedStatus: 201,
      fallbackError: 'Registration failed',
      body: {
        'name': name,
        'email': email.trim().toLowerCase(),
        'password': password,
        'student_class': studentClass,
        'school': school,
        'board': board,
        'stream': stream,
        'subjects': subjects ?? [],
        if (previousClassPercentage != null)
          'previous_class_percentage': previousClassPercentage,
      },
    );
  }

  /// Login student with email and password
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    return _postAuth(
      path: '/auth/login',
      expectedStatus: 200,
      fallbackError: 'Invalid credentials',
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
  }

  /// Sign in with Google OAuth 2.0 (Firebase popup on Web to avoid localhost port
  /// origin mismatches; native GoogleSignIn ID token on mobile/desktop).
  static Future<Map<String, dynamic>> signInWithGoogle({
    @visibleForTesting GoogleSignIn? googleSignInOverride,
  }) async {
    if (kIsWeb && googleSignInOverride == null) {
      try {
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile');
        final cred = await FirebaseAuth.instance.signInWithPopup(provider);
        final firebaseIdToken = await cred.user?.getIdToken();
        if (firebaseIdToken != null && firebaseIdToken.isNotEmpty) {
          final res = await _postAuth(
            path: '/auth/google',
            expectedStatus: 200,
            fallbackError: 'Google sign-in failed',
            body: {'firebase_id_token': firebaseIdToken},
          );
          if (res['success'] != true) {
            try {
              await FirebaseAuth.instance.signOut();
            } catch (_) {}
          }
          return res;
        }
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          return {
            'success': false,
            'cancelled': true,
            'message': 'Google sign-in was cancelled.',
          };
        }
        // If Firebase Google provider isn't enabled, fall back to GoogleSignIn GIS flow.
        if (e.code != 'operation-not-allowed' &&
            e.code != 'unauthorized-domain') {
          return {
            'success': false,
            'message': e.message ?? 'Google sign-in failed (${e.code}).',
          };
        }
      } catch (e) {
        final msg = e.toString().toLowerCase();
        if (msg.contains('popup-closed-by-user') ||
            msg.contains('cancelled-popup-request')) {
          return {
            'success': false,
            'cancelled': true,
            'message': 'Google sign-in was cancelled.',
          };
        }
      }
    }

    final googleSignIn = googleSignInOverride ?? _buildGoogleSignIn();
    try {
      final account = await googleSignIn.signIn();
      if (account == null) {
        return {
          'success': false,
          'cancelled': true,
          'message': 'Google sign-in was cancelled.',
        };
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;

      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        return {
          'success': false,
          'message':
              'Google Sign-In did not return an ID token. Configure GOOGLE_SERVER_CLIENT_ID.',
        };
      }

      final res = await _postAuth(
        path: '/auth/google',
        expectedStatus: 200,
        fallbackError: 'Google sign-in failed',
        body: {
          if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'access_token': accessToken,
        },
      );

      if (res['success'] != true) {
        try {
          await googleSignIn.signOut();
        } catch (_) {}
      }
      return res;
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        return {
          'success': false,
          'cancelled': true,
          'message': 'Google sign-in was cancelled.',
        };
      }
      return {
        'success': false,
        'message': e.message ?? 'Google sign-in failed (${e.code}).',
      };
    } on AssertionError catch (e) {
      return {
        'success': false,
        'message': _formatGoogleClientError(e.message?.toString() ?? e.toString()),
      };
    } catch (e) {
      return {
        'success': false,
        'message': _formatGoogleClientError(e.toString()),
      };
    }
  }

  static String _formatGoogleClientError(String raw) {
    if (raw.contains('ClientID not set') || raw.contains('appClientId')) {
      return 'Google Sign-In Client ID is not configured yet. Pass --dart-define=GOOGLE_SERVER_CLIENT_ID=<your-web-client-id> or add <meta name="google-signin-client_id" content="..."> in web/index.html.';
    }
    return 'Google sign-in failed: $raw';
  }

  /// Update student academic details
  static Future<Map<String, dynamic>> updateDetails({
    String? name,
    int? studentClass,
    String? school,
    String? board,
    String? stream,
    List<String>? subjects,
    double? previousClassPercentage,
    int? avatarIndex,
    String? profilePhoto,
    int? dailyGoalMinutes,
    String? examTargetDate,
  }) async {
    final url = Uri.parse('$baseUrl/auth/details');
    try {
      final token = await _getToken();
      final response = await http.put(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          if (name != null) 'name': name,
          if (studentClass != null) 'student_class': studentClass,
          if (school != null) 'school': school,
          if (board != null) 'board': board,
          if (stream != null) 'stream': stream,
          if (subjects != null) 'subjects': subjects,
          if (previousClassPercentage != null)
            'previous_class_percentage': previousClassPercentage,
          if (avatarIndex != null) 'avatar_index': avatarIndex,
          if (profilePhoto != null) 'profile_photo': profilePhoto,
          if (dailyGoalMinutes != null) 'daily_goal_minutes': dailyGoalMinutes,
          if (examTargetDate != null) 'exam_target_date': examTargetDate,
        }),
      ).timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        _cachedUser = data;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_user_json', jsonEncode(data));
        return {'success': true, 'user': data};
      }
      return {'success': false, 'message': data['detail'] ?? 'Update failed'};
    } catch (e) {
      // Persist locally so profile edits still apply smoothly even if offline
      final local = Map<String, dynamic>.from(_cachedUser ?? {});
      if (name != null) local['name'] = name;
      if (studentClass != null) local['student_class'] = studentClass;
      if (school != null) local['school'] = school;
      if (board != null) local['board'] = board;
      if (stream != null) local['stream'] = stream;
      if (subjects != null) local['subjects'] = subjects;
      if (previousClassPercentage != null) {
        local['previous_class_percentage'] = previousClassPercentage;
      }
      if (avatarIndex != null) local['avatar_index'] = avatarIndex;
      if (profilePhoto != null) local['profile_photo'] = profilePhoto;
      if (dailyGoalMinutes != null) local['daily_goal_minutes'] = dailyGoalMinutes;
      if (examTargetDate != null) local['exam_target_date'] = examTargetDate;
      if (local.isNotEmpty) {
        _cachedUser = local;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_user_json', jsonEncode(local));
      }
      return {'success': false, 'message': 'Saved locally (offline): $e'};
    }
  }

  /// Fetch full user profile
  static Future<Map<String, dynamic>?> getProfile() async {
    final url = Uri.parse('$baseUrl/user/profile');
    try {
      final token = await _getToken();
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final user = jsonDecode(response.body) as Map<String, dynamic>;
        _cachedUser = user;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_user_json', jsonEncode(user));
        return user;
      }
      return _cachedUser;
    } catch (e) {
      debugPrint('getProfile failed: $e');
      return _cachedUser;
    }
  }

  /// Marksheet extraction via Tesseract with validation check
  static Future<Map<String, dynamic>> extractMarksheet(Uint8List bytes, String filename) async {
    final url = Uri.parse('$baseUrl/students/me/marksheet/extract');
    try {
      var request = http.MultipartRequest('POST', url);
      final token = await _getToken();
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));

      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      final data = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {'success': true, 'data': data};
      }
      return {
        'success': false,
        'message': data['detail']?.toString() ?? 'Invalid marksheet',
        'statusCode': response.statusCode,
      };
    } catch (e) {
      return {'success': false, 'message': 'Network error: ${e.toString()}'};
    }
  }

  /// Save edited / confirmed marksheet & generate categorization + study plan
  static Future<Map<String, dynamic>> saveMarksheet(Map<String, dynamic> marksData) async {
    final url = Uri.parse('$baseUrl/students/me/marksheet/save');
    try {
      final token = await _getToken();
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(marksData),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (data['user'] != null) {
          _cachedUser = data['user'];
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_user_json', jsonEncode(data['user']));
        }
        return {'success': true, 'data': data};
      }
      return {'success': false, 'message': data['detail'] ?? 'Failed to save marks'};
    } catch (e) {
      // Persist marks locally so profile edits reflect immediately even offline
      final rawMarks = (marksData['marks'] as List?) ?? [];
      double got = 0;
      double tot = 0;
      final details = <Map<String, dynamic>>[];
      for (final m in rawMarks.whereType<Map>()) {
        final obt = (m['marks_obtained'] as num?)?.toDouble() ?? 0.0;
        final maxM = (m['total_marks'] as num?)?.toDouble() ?? 100.0;
        got += obt;
        tot += maxM;
        details.add({
          'subject': (m['subject'] ?? '').toString(),
          'marks_obtained': obt,
          'total_marks': maxM,
          'percentage': maxM > 0 ? double.parse(((obt / maxM) * 100).toStringAsFixed(1)) : 0.0,
        });
      }
      final pct = tot > 0 ? double.parse(((got / tot) * 100).toStringAsFixed(1)) : 0.0;
      final local = Map<String, dynamic>.from(_cachedUser ?? {});
      local['previous_class_percentage'] = pct;
      local['marksheet_data'] = {
        'percentage': pct,
        'marks': details,
        if (marksData['detected_class'] != null) 'detected_class': marksData['detected_class'],
        if (marksData['detected_name'] != null) 'detected_name': marksData['detected_name'],
      };
      final subNames = details
          .map((d) => d['subject'].toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (subNames.isNotEmpty) local['subjects'] = subNames;
      _cachedUser = local;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_user_json', jsonEncode(local));
      return {'success': false, 'message': 'Saved locally (offline): $e'};
    }
  }

  /// Send AI mentor chat message with category persona & ChromaDB memory
  static Future<Map<String, dynamic>> sendChatMessage(String message, {String subject = 'General'}) async {
    final url = Uri.parse('$baseUrl/chat/message');
    try {
      final token = await _getToken();
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'message': message,
          'subject': subject,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, 'data': data};
      }
      return {'success': false, 'message': data['detail'] ?? 'Chat request failed'};
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }

  /// Get past chat interactions from ChromaDB
  static Future<List<Map<String, dynamic>>> getChatHistory() async {
    final user = currentUser;
    final uid = (user?['id'] ?? user?['name'] ?? 'Student').toString();
    final candidateUrls = [
      Uri.parse('$baseUrl/chat/history?user_id=$uid'),
      Uri.parse('${baseUrl.replaceAll("/api/v1", "")}/api/chat/history?user_id=$uid'),
    ];

    for (final url in candidateUrls) {
      try {
        final token = await _getToken();
        final response = await http.get(
          url,
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ).timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final list = (data['history'] as List? ?? [])
              .map((item) => item as Map<String, dynamic>)
              .toList();
          return list;
        }
      } catch (e) {
        debugPrint('getChatHistory attempt on $url failed: $e');
      }
    }
    return [];
  }
}
