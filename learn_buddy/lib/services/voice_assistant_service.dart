import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'auth_service.dart';
import 'web_audio_helper.dart';
import '../config/api_config.dart';
import '../state/app_settings.dart';

class VoiceResponse {
  final String question;
  final String reply;
  final String? audioBase64;
  final String ttsProvider;
  final bool careerGrounded;

  VoiceResponse({
    required this.question,
    required this.reply,
    this.audioBase64,
    required this.ttsProvider,
    this.careerGrounded = false,
  });

  factory VoiceResponse.fromJson(Map<String, dynamic> json, {String? defaultQuestion}) {
    return VoiceResponse(
      question: json['question'] as String? ?? defaultQuestion ?? '',
      reply: json['reply'] as String? ?? '',
      audioBase64: json['audio_base64'] as String?,
      ttsProvider: json['tts_provider'] as String? ?? 'browser',
      careerGrounded: json['career_grounded'] as bool? ?? false,
    );
  }
}

class VoiceAssistantService {
  static const String _keySessionId = 'voice_chat_session_id';
  static const String _keyBaseUrl = 'voice_chat_base_url';

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();
  final http.Client _client = http.Client();

  String _baseUrl = '';
  String _sessionId = '';
  bool _isSpeaking = false;
  bool _isRecording = false;

  final StreamController<bool> _speakingStateController =
      StreamController<bool>.broadcast();
  final StreamController<double> _amplitudeController =
      StreamController<double>.broadcast();
  Timer? _amplitudeTimer;

  bool get isSpeaking => _isSpeaking;
  bool get isRecording => _isRecording;
  String get baseUrl => _baseUrl;
  String get sessionId => _sessionId;
  Stream<bool> get speakingStream => _speakingStateController.stream;
  Stream<double> get amplitudeStream => _amplitudeController.stream;

  static String getDefaultBaseUrl() {
    return ApiConfig.baseUrl;
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_keyBaseUrl)?.trim() ?? '';
    if (savedUrl.isNotEmpty &&
        savedUrl.startsWith('http') &&
        !ApiConfig.isLegacyRemoteUrl(savedUrl)) {
      _baseUrl = ApiConfig.cleanUrl(savedUrl);
    } else {
      _baseUrl = ApiConfig.baseUrl;
      await prefs.setString(_keyBaseUrl, _baseUrl);
    }
    _sessionId = prefs.getString(_keySessionId) ?? const Uuid().v4();
    await prefs.setString(_keySessionId, _sessionId);

    // Auto-detect local live port only if explicitly configured to a local host
    if (!_baseUrl.startsWith('https://')) {
      for (final port in [8000, 2500, 8001]) {
        try {
          final host = ApiConfig.getLocalBaseUrl(port: port);
          final res = await _client.get(Uri.parse('$host/api/health')).timeout(const Duration(milliseconds: 700));
          if (res.statusCode == 200) {
            _baseUrl = host;
            break;
          }
        } catch (_) {}
      }
    }

    _initAudioListeners();
  }

  void _initAudioListeners() {
    _player.onPlayerComplete.listen((_) => _finishSpeaking());
    _player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        _finishSpeaking();
      }
    });

    _tts.setStartHandler(() {
      _isSpeaking = true;
      _speakingStateController.add(true);
    });
    _tts.setCompletionHandler(() => _finishSpeaking());
    _tts.setCancelHandler(() => _finishSpeaking());
    _tts.setErrorHandler((_) => _finishSpeaking());
  }

  void _finishSpeaking() {
    _isSpeaking = false;
    _speakingStateController.add(false);
  }

  Future<void> setBaseUrl(String url) async {
    final cleaned = ApiConfig.cleanUrl(url);
    _baseUrl = cleaned;
    await ApiConfig.setBaseUrl(cleaned);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, cleaned);
  }

  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(Uri.parse('$_baseUrl/api/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Request microphone permission and start recording
  Future<bool> startRecording() async {
    if (kIsWeb) {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) return false;
    } else {
      final status = await Permission.microphone.request();
      if (!status.isGranted) return false;
    }

    if (_isSpeaking) await stopSpeaking();

    const config = RecordConfig(
      encoder: AudioEncoder.aacLc,
      sampleRate: 44100,
      bitRate: 128000,
      numChannels: 1,
      androidConfig: AndroidRecordConfig(
        audioSource: AndroidAudioSource.mic,
        speakerphone: false,
        manageBluetooth: false,
        audioManagerMode: AudioManagerMode.modeNormal,
      ),
    );

    if (kIsWeb) {
      await _recorder.start(config, path: '');
    } else {
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(config, path: filePath);
    }
    _isRecording = true;

    _amplitudeTimer?.cancel();
    _amplitudeTimer =
        Timer.periodic(const Duration(milliseconds: 100), (_) async {
      if (!_isRecording) return;
      try {
        final amp = await _recorder.getAmplitude();
        final normalized = ((amp.current + 60) / 60).clamp(0.0, 1.0);
        _amplitudeController.add(normalized);
      } catch (_) {}
    });

    return true;
  }

  /// Stops recording and sends audio to POST /api/ask
  Future<VoiceResponse?> stopRecordingAndSend() async {
    _amplitudeTimer?.cancel();
    if (!_isRecording) return null;

    final path = await _recorder.stop();
    _isRecording = false;

    if (path == null) return null;

    final uri = Uri.parse('$_baseUrl/api/ask');
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    request.headers['X-Session-ID'] = _sessionId;
    final token = await AuthService.getAccessToken();
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final user = AuthService.currentUser;
    request.fields['language'] = languageNotifier.value == 'hi' ? 'hi' : 'hinglish';
    if (user?['id'] != null) request.fields['user_id'] = user!['id'].toString();
    if (user?['name'] != null) request.fields['name'] = user!['name'].toString();
    if (user?['student_class'] != null) {
      request.fields['student_class'] = user!['student_class'].toString();
    }
    if (user?['stream'] != null) request.fields['stream'] = user!['stream'].toString();

    final isWav = path.toLowerCase().endsWith('.wav');
    final mediaType = isWav ? MediaType('audio', 'wav') : MediaType('audio', 'm4a');

    if (kIsWeb) {
      final audioBytes = await http.readBytes(Uri.parse(path));
      request.files.add(
        http.MultipartFile.fromBytes('file', audioBytes,
            filename: isWav ? 'rec.wav' : 'rec.m4a', contentType: mediaType),
      );
    } else {
      final file = File(path);
      if (!await file.exists()) return null;
      request.files.add(
        await http.MultipartFile.fromPath('file', file.path, contentType: mediaType),
      );
    }

    final streamedResponse =
        await _client.send(request).timeout(const Duration(seconds: 40));
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return VoiceResponse.fromJson(data);
    } else {
      throw Exception('Server error: ${response.statusCode}');
    }
  }

  /// Cancels active recording
  Future<void> cancelRecording() async {
    _amplitudeTimer?.cancel();
    if (!_isRecording) return;
    await _recorder.cancel();
    _isRecording = false;
  }

  /// Sends text prompt to POST /api/chat (routed through server-side LangGraph)
  Future<VoiceResponse> sendTextMessage(String message, {String channel = 'chat'}) async {
    if (_isSpeaking) await stopSpeaking();

    final user = AuthService.currentUser;
    final token = await AuthService.getAccessToken();
    final lang = languageNotifier.value == 'hi' ? 'hi' : 'hinglish';
    final payload = {
      'message': message,
      'user_id': user?['id'] ?? _sessionId,
      'name': user?['name'] ?? 'Student',
      'student_class': user?['student_class'] ?? 10,
      'board': user?['board'] ?? 'CBSE',
      'school': user?['school'],
      'stream': user?['stream'],
      'subjects': user?['subjects'] ?? [],
      'previous_class_percentage': user?['previous_class_percentage'],
      'marksheet_data': user?['marksheet_data'] ?? {},
      'performance_category': user?['performance_category'] ?? 'average',
      'weak_subjects': user?['weak_subjects'] ?? [],
      'strong_subjects': user?['strong_subjects'] ?? [],
      'buddy_tone': buddyTone.value,
      'language': lang,
      'channel': channel,
    };

    // Use active base URL (only probe alternate local ports when running locally)
    final primaryBase = _baseUrl.isNotEmpty ? _baseUrl : ApiConfig.baseUrl;
    final candidateUrls = primaryBase.startsWith('https://')
        ? [primaryBase]
        : [
            primaryBase,
            primaryBase.contains('8001')
                ? primaryBase.replaceAll('8001', '8000')
                : primaryBase.replaceAll('8000', '8001'),
          ];

    for (final base in candidateUrls) {
      try {
        final uri = Uri.parse('$base/api/chat');
        final response = await _client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'X-Session-ID': _sessionId,
                if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 40));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          _baseUrl = base;
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          return VoiceResponse.fromJson(data, defaultQuestion: message);
        }
      } catch (e) {
        debugPrint('[VoiceAssistantService] attempt on $base failed: $e');
      }
    }

    throw Exception('Failed to connect to backend at $primaryBase.');
  }

  /// Clears session history via POST /api/reset
  Future<bool> resetSession() async {
    try {
      final uri = Uri.parse('$_baseUrl/api/reset');
      final res = await _client.post(
        uri,
        headers: {
          'Accept': 'application/json',
          'X-Session-ID': _sessionId,
        },
      ).timeout(const Duration(seconds: 10));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Plays MP3 bytes reliably on Android/iOS via a temp file (avoids Android BytesSource failures).
  Future<void> _playMobileAudioBytes(Uint8List bytes) async {
    try {
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            audioMode: AndroidAudioMode.normal,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
          ),
        ),
      );
    } catch (_) {}
    final tempDir = await getTemporaryDirectory();
    final filePath =
        '${tempDir.path}/tts_${DateTime.now().millisecondsSinceEpoch}.mp3';
    await File(filePath).writeAsBytes(bytes, flush: true);
    await _player.play(DeviceFileSource(filePath));
  }

  /// Speaks text directly using Edge-TTS (/api/tts) with local Web Audio/Speech fallback
  Future<void> speakText(String text, {String language = 'hi'}) async {
    await stopSpeaking();
    _isSpeaking = true;
    _speakingStateController.add(true);

    if (kIsWeb) {
      initWebAudioContext();
    }

    final primaryBase = _baseUrl.isNotEmpty ? _baseUrl : ApiConfig.baseUrl;
    final candidateUrls = primaryBase.startsWith('https://')
        ? [primaryBase]
        : [
            primaryBase,
            'http://localhost:8000',
            'http://localhost:8001',
            if (!kIsWeb && Platform.isAndroid) 'http://10.0.2.2:8000',
          ];

    for (final base in candidateUrls) {
      try {
        final uri = Uri.parse('$base/api/tts');
        final response = await _client.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'text': text, 'language': language}),
        ).timeout(const Duration(seconds: 12));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final bytes = response.bodyBytes;
          if (bytes.isNotEmpty) {
            _baseUrl = base;
            if (kIsWeb) {
              final b64 = base64Encode(bytes);
              final played = playWebAudioBase64(b64, () {
                _finishSpeaking();
              });
              if (played) return;
            } else {
              await _playMobileAudioBytes(bytes);
              return;
            }
          }
        }
      } catch (e) {
        debugPrint('[VoiceAssistantService] /api/tts on $base failed: $e');
      }
    }

    // Web SpeechSynthesis Fallback (zero latency in Chrome)
    if (kIsWeb) {
      final played = speakWebAudioText(text, language, () {
        _finishSpeaking();
      });
      if (played) return;
    }

    // Mobile Local TTS Fallback
    try {
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(0.95);
      await _tts.setLanguage(language == 'hi' || language == 'hinglish' ? 'hi-IN' : 'en-US');
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[VoiceAssistantService] TTS speak failed: $e');
      _finishSpeaking();
    }
  }

  /// Plays audio response (base64 or TTS fallback)
  Future<void> playVoiceResponse(VoiceResponse response) async {
    await stopSpeaking();

    final hasAudio = response.audioBase64 != null &&
        response.audioBase64!.trim().isNotEmpty &&
        response.ttsProvider != 'browser';

    if (hasAudio) {
      try {
        _isSpeaking = true;
        _speakingStateController.add(true);

        var clean = response.audioBase64!.trim();
        if (clean.contains(',')) clean = clean.split(',').last;

        if (kIsWeb) {
          final played = playWebAudioBase64(clean, () {
            _finishSpeaking();
          });
          if (played) return;
        } else {
          final bytes = base64Decode(clean);
          await _playMobileAudioBytes(bytes);
          return;
        }
      } catch (e) {
        debugPrint('Server audio failed, falling back to TTS: $e');
      }
    }

    // Web SpeechSynthesis or Mobile TTS Fallback
    final replyText = response.reply.trim();
    if (replyText.isNotEmpty) {
      _isSpeaking = true;
      _speakingStateController.add(true);

      if (kIsWeb) {
        final played = speakWebAudioText(replyText, 'hi', () {
          _finishSpeaking();
        });
        if (played) return;
      }

      try {
        await _tts.setSpeechRate(0.48);
        await _tts.setPitch(1.0);
        await _tts.setLanguage('hi-IN');
        await _tts.speak(replyText);
      } catch (e) {
        debugPrint('TTS fallback failed: $e');
        _finishSpeaking();
      }
    }
  }

  /// Stops audio or speech playback
  Future<void> stopSpeaking() async {
    if (kIsWeb) {
      stopWebAudio();
    }
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
    _finishSpeaking();
  }

  void dispose() {
    _amplitudeTimer?.cancel();
    _speakingStateController.close();
    _amplitudeController.close();
    _recorder.dispose();
    _player.dispose();
    _client.close();
  }
}
