import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../config/api_config.dart';

void initWebAudioContext() {}
void stopWebAudio() {}
bool playWebAudioBase64(String base64Data, void Function() onEnded) => false;
bool speakWebAudioText(String text, String lang, void Function() onEnded) => false;

/// Native Android / iOS / Desktop Gemini Live WebSocket Voice-to-Voice Manager.
/// Connects directly to the exact same `/ws/live` Gemini Live Native Audio (`Puck`)
/// backend used on Chrome Web so voice quality, latency, and persona match 100%.
class _NativeLiveVoiceSession {
  static final _NativeLiveVoiceSession instance = _NativeLiveVoiceSession._();
  _NativeLiveVoiceSession._();

  WebSocket? _ws;
  StreamSubscription? _wsSub;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _micSub;
  AudioPlayer? _player;
  StreamSubscription<void>? _playerCompleteSub;

  Timer? _pingTimer;
  Timer? _watchdogTimer;
  Timer? _turnFinishTimer;
  Timer? _reconnectTimer;

  bool _userStopped = true;
  bool _isAiSpeaking = false;
  bool _turnCompleteReceived = false;
  bool _isPlayingWav = false;
  bool _hasFlushedCurrentTurn = false;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 2;

  DateTime _wsConnectedAt = DateTime.now();
  DateTime _aiSpeakingStartedAt = DateTime.now();
  DateTime _lastAudioReceivedAt = DateTime.now();
  DateTime _lastLevelEmitAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSpeechDetectedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hasCompletedInitialGreeting = false;

  final BytesBuilder _pcmOutBuffer = BytesBuilder(copy: false);
  final BytesBuilder _micAccum = BytesBuilder(copy: false);
  final List<String> _wavQueue = <String>[];
  String? _currentPlayingPath;
  int _wavSeq = 0;
  int _bargeInFrames = 0;
  final List<Uint8List> _bargeInPreRoll = <Uint8List>[];

  // Saved params for reconnect
  Map<String, dynamic>? _lastParams;
  void Function(String state) _onStateChange = (_) {};
  void Function(String text) _onTranscript = (_) {};
  void Function(String text)? _onUserTranscript;
  void Function()? _onTurnComplete;
  void Function(String text)? _onStatusHint;
  void Function(double level) _onAudioLevel = (_) {};
  void Function(String error) _onError = (_) {};
  void Function(String detailsJson) _onDetailsUpdated = (_) {};

  static const int _outSampleRate = 24000;
  // First segment flushes fast (~0.75s = 36,000 bytes @ 24kHz mono 16-bit) for snappy start;
  // subsequent segments flush at ~2.2s (105,600 bytes) for smooth continuous speech.
  static const int _firstFlushBytes = 36000;
  static const int _nextFlushBytes = 105600;
  static const int _micChunkBytes = 4096; // 2048 samples @ 16kHz = 128ms
  static final String _silentChunkB64 = base64Encode(Uint8List(_micChunkBytes));

  Future<void> start({
    required String language,
    required String voice,
    required String name,
    String? userId,
    String? token,
    int? studentClass,
    String? board,
    String? school,
    String? stream,
    String? subjects,
    double? previousClassPercentage,
    String? weakSubjects,
    String? strongSubjects,
    String mode = 'mentor',
    String? subject,
    String? topic,
    String? baseUrl,
    required void Function(String state) onStateChange,
    required void Function(String text) onTranscript,
    void Function(String text)? onUserTranscript,
    void Function()? onTurnComplete,
    void Function(String text)? onStatusHint,
    required void Function(double level) onAudioLevel,
    required void Function(String error) onError,
    required void Function(String detailsJson) onDetailsUpdated,
  }) async {
    await stop();

    _userStopped = false;
    _reconnectAttempts = 0;
    _hasCompletedInitialGreeting = false;
    _onStateChange = onStateChange;
    _onTranscript = onTranscript;
    _onUserTranscript = onUserTranscript;
    _onTurnComplete = onTurnComplete;
    _onStatusHint = onStatusHint;
    _onAudioLevel = onAudioLevel;
    _onError = onError;
    _onDetailsUpdated = onDetailsUpdated;

    _lastParams = {
      'language': language,
      'voice': voice,
      'name': name,
      'userId': userId,
      'token': token,
      'studentClass': studentClass,
      'board': board,
      'school': school,
      'stream': stream,
      'subjects': subjects,
      'previousClassPercentage': previousClassPercentage,
      'weakSubjects': weakSubjects,
      'strongSubjects': strongSubjects,
      'mode': mode,
      'subject': subject,
      'topic': topic,
      'baseUrl': baseUrl,
    };

    _safeState('connecting');

    try {
      // Request microphone permission cleanly on Android/iOS
      if (Platform.isAndroid || Platform.isIOS) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) {
          _onError('Microphone permission is required for Live Voice.');
          _safeState('idle');
          return;
        }
      }

      // Initialize dedicated Media Speaker AudioPlayer (normal STREAM_MUSIC loudspeaker —
      // NEVER Android call/earpiece mode, and never steals AudioFocus from mic).
      // Set global audio context BEFORE creating _player so global init never disposes _player.
      final mediaAudioContext = AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          audioMode: AndroidAudioMode.normal,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playAndRecord,
          options: const {
            AVAudioSessionOptions.defaultToSpeaker,
            AVAudioSessionOptions.allowBluetooth,
          },
        ),
      );
      try {
        await AudioPlayer.global.setAudioContext(mediaAudioContext);
      } catch (e) {
        debugPrint('[NativeLiveVoice] Global AudioContext note: $e');
      }

      _player = AudioPlayer();
      try {
        await _player!.setAudioContext(mediaAudioContext);
      } catch (e) {
        debugPrint('[NativeLiveVoice] Player AudioContext note: $e');
      }
      await _player!.setReleaseMode(ReleaseMode.stop);
      await _player!.setVolume(1.0);
      _playerCompleteSub = _player!.onPlayerComplete.listen((_) {
        _onCurrentWavFinished();
      });

      await _openWebSocketAndMic();
    } catch (e) {
      debugPrint('[NativeLiveVoice] start error: $e');
      if (!_userStopped) {
        _onError('Could not start Live Voice: $e');
        _safeState('idle');
      }
    }
  }

  String _buildWsUrl(Map<String, dynamic> p, {bool skipGreeting = false}) {
    final query = <String, String>{
      'language': (p['language'] ?? 'hinglish').toString(),
      'voice': (p['voice'] ?? 'Puck').toString(),
      'name': (p['name'] ?? 'Student').toString(),
      'mode': (p['mode'] ?? 'mentor').toString(),
      if (skipGreeting) 'skip_greeting': '1',
    };
    void putIfPresent(String k, dynamic v) {
      if (v != null && v.toString().trim().isNotEmpty) {
        query[k] = v.toString().trim();
      }
    }

    putIfPresent('user_id', p['userId']);
    putIfPresent('token', p['token']);
    putIfPresent('student_class', p['studentClass']);
    putIfPresent('board', p['board']);
    putIfPresent('school', p['school']);
    putIfPresent('stream', p['stream']);
    putIfPresent('subjects', p['subjects']);
    putIfPresent('previous_class_percentage', p['previousClassPercentage']);
    putIfPresent('weak_subjects', p['weakSubjects']);
    putIfPresent('strong_subjects', p['strongSubjects']);
    putIfPresent('subject', p['subject']);
    putIfPresent('topic', p['topic']);

    var base = (p['baseUrl'] ?? ApiConfig.baseUrl).toString().trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.startsWith('https://')) {
      base = 'wss://${base.substring(8)}';
    } else if (base.startsWith('http://')) {
      base = 'ws://${base.substring(7)}';
    } else if (!base.startsWith('ws://') && !base.startsWith('wss://')) {
      base = 'wss://$base';
    }

    final uri = Uri.parse('$base/ws/live').replace(queryParameters: query);
    return uri.toString();
  }

  Future<void> _openWebSocketAndMic({bool skipGreeting = false}) async {
    if (_userStopped || _lastParams == null) return;
    _clearTimers();
    await _closeSocketOnly();

    final wsUrl = _buildWsUrl(_lastParams!, skipGreeting: skipGreeting);
    debugPrint('[NativeLiveVoice] Connecting to: $wsUrl');

    final ws = await WebSocket.connect(wsUrl).timeout(const Duration(seconds: 15));
    if (_userStopped) {
      try {
        await ws.close();
      } catch (_) {}
      return;
    }

    _ws = ws;
    _reconnectAttempts = 0;
    _isAiSpeaking = !skipGreeting;
    _turnCompleteReceived = skipGreeting;
    _hasFlushedCurrentTurn = false;
    _wsConnectedAt = DateTime.now();
    _aiSpeakingStartedAt = DateTime.now();
    _lastAudioReceivedAt = DateTime.now();
    _safeState(skipGreeting ? 'listening' : 'connecting');

    _wsSub = ws.listen(
      _handleServerMessage,
      onError: (err) {
        debugPrint('[NativeLiveVoice] WS error: $err');
      },
      onDone: () {
        if (_ws != ws) return;
        _handleSocketClosed();
      },
      cancelOnError: false,
    );

    // 15s keepalive ping prevents mobile network / reverse-proxy idle drops
    _pingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _sendJson({'type': 'ping'});
    });

    // 9s watchdog releases mic if AI speaking ever stalls with empty playback queue
    _watchdogTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_userStopped || _ws != ws) return;
      final idleMs = DateTime.now().difference(_lastAudioReceivedAt).inMilliseconds;
      if (_isAiSpeaking &&
          !_isPlayingWav &&
          _wavQueue.isEmpty &&
          _pcmOutBuffer.isEmpty &&
          idleMs > 9000) {
        debugPrint('[NativeLiveVoice] Watchdog releasing mic after ${idleMs}ms idle');
        _isAiSpeaking = false;
        _turnCompleteReceived = true;
        _safeState('listening');
      }
    });

    await _startMicStream();
  }

  Future<void> _startMicStream() async {
    if (_userStopped) return;
    await _stopMicOnly();

    final rec = AudioRecorder();
    _recorder = rec;

    Stream<Uint8List>? stream;
    try {
      // IMPORTANT: Keep Android in AudioManagerMode.modeNormal + voiceRecognition
      // (NEVER modeInCommunication / voiceCommunication, which routes audio to the
      // phone call earpiece speaker on Android 12+ instead of the main media speaker!).
      stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
          audioInterruption: AudioInterruptionMode.none,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition,
            speakerphone: false,
            manageBluetooth: false,
            audioManagerMode: AudioManagerMode.modeNormal,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[NativeLiveVoice] voiceRecognition fallback to mic: $e');
      stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
          audioInterruption: AudioInterruptionMode.none,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.mic,
            speakerphone: false,
            manageBluetooth: false,
            audioManagerMode: AudioManagerMode.modeNormal,
          ),
        ),
      );
    }

    _micAccum.clear();
    _bargeInFrames = 0;
    _bargeInPreRoll.clear();

    _micSub = stream.listen(
      (Uint8List data) {
        if (_userStopped || _ws == null || _ws!.readyState != WebSocket.open) return;
        _micAccum.add(data);

        while (_micAccum.length >= _micChunkBytes) {
          final all = _micAccum.takeBytes();
          final chunk = Uint8List.sublistView(all, 0, _micChunkBytes);
          if (all.length > _micChunkBytes) {
            _micAccum.add(Uint8List.sublistView(all, _micChunkBytes));
          }
          _processMicChunk(chunk);
        }
      },
      onError: (err) {
        debugPrint('[NativeLiveVoice] Mic stream error: $err');
      },
    );
  }

  double _computePcm16Rms(Uint8List pcmBytes) {
    final len = pcmBytes.length - (pcmBytes.length % 2);
    if (len <= 0) return 0.0;
    final bd = ByteData.sublistView(pcmBytes, 0, len);
    final samples = len ~/ 2;
    double sumSq = 0.0;
    for (int i = 0; i < samples; i++) {
      final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += s * s;
    }
    return sqrt(sumSq / samples);
  }

  void _processMicChunk(Uint8List pcmChunk) {
    final rms = _computePcm16Rms(pcmChunk);

    // Emit audio level at ~12fps for smooth VoiceOrb animation without UI jank
    final now = DateTime.now();
    if (now.difference(_lastLevelEmitAt).inMilliseconds >= 80) {
      _lastLevelEmitAt = now;
      try {
        _onAudioLevel((rms * 4.5).clamp(0.0, 1.0));
      } catch (_) {}
    }

    if (_isAiSpeaking) {
      // Echo-safe barge-in tuned for main Media Loudspeaker (higher threshold so
      // loudspeaker output never self-triggers interruption; user can also tap avatar).
      final pastGrace = now.difference(_wsConnectedAt).inMilliseconds > 2000 &&
          now.difference(_aiSpeakingStartedAt).inMilliseconds > 1200;
      if (pastGrace && rms >= 0.36) {
        _bargeInFrames += 1;
        _bargeInPreRoll.add(Uint8List.fromList(pcmChunk));
        if (_bargeInPreRoll.length > 5) _bargeInPreRoll.removeAt(0);
        if (_bargeInFrames >= 5) {
          _bargeInFrames = 0;
          final preRoll = List<Uint8List>.from(_bargeInPreRoll);
          _bargeInPreRoll.clear();
          debugPrint('[NativeLiveVoice] Verified voice barge-in (rms=${rms.toStringAsFixed(3)})');
          interrupt(notifyServer: true);
          _safeState('listening');
          for (final frame in preRoll) {
            _sendJson({'type': 'audio_chunk', 'data': base64Encode(frame)});
          }
          return;
        }
      } else {
        _bargeInFrames = 0;
        _bargeInPreRoll.clear();
      }
      return; // Keep speaker echo strictly out while AI speaks
    }

    _bargeInFrames = 0;
    _bargeInPreRoll.clear();

    // Gentle noise-floor gate: keeps real speech flowing (with 450ms hang-time between words)
    // and replaces quiet room/fan hum with clean digital silence so ambient noise never tricks
    // Gemini Live into hallucinating phantom turns or repeating "Namaste".
    if (rms >= 0.011) {
      _lastSpeechDetectedAt = now;
      _sendJson({'type': 'audio_chunk', 'data': base64Encode(pcmChunk)});
    } else if (now.difference(_lastSpeechDetectedAt).inMilliseconds <= 450) {
      _sendJson({'type': 'audio_chunk', 'data': base64Encode(pcmChunk)});
    } else {
      _sendJson({'type': 'audio_chunk', 'data': _silentChunkB64});
    }
  }

  void _handleServerMessage(dynamic raw) {
    if (_userStopped) return;
    try {
      final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
      final type = (msg['type'] ?? '').toString();

      if (type == 'pong' || type == 'session_connected') return;

      if (type == 'audio_out') {
        final b64 = (msg['data'] ?? '').toString();
        if (b64.isEmpty) return;
        _turnFinishTimer?.cancel();
        _turnFinishTimer = null;
        try {
          _onStatusHint?.call('');
        } catch (_) {}

        if (!_isAiSpeaking || _turnCompleteReceived) {
          _aiSpeakingStartedAt = DateTime.now();
          _hasFlushedCurrentTurn = false;
        }
        _isAiSpeaking = true;
        _turnCompleteReceived = false;
        _lastAudioReceivedAt = DateTime.now();
        _safeState('speaking');

        final pcmBytes = base64Decode(b64);
        if (pcmBytes.isNotEmpty) {
          _pcmOutBuffer.add(pcmBytes);
          final threshold = _hasFlushedCurrentTurn ? _nextFlushBytes : _firstFlushBytes;
          if (_pcmOutBuffer.length >= threshold) {
            _hasFlushedCurrentTurn = true;
            _flushPcmBufferToWavQueue();
          }
        }
      } else if (type == 'fetching_info') {
        try {
          _onStatusHint?.call('');
        } catch (_) {}
        _isAiSpeaking = true;
        _lastAudioReceivedAt = DateTime.now();
      } else if (type == 'user_transcript') {
        final text = (msg['text'] ?? '').toString();
        if (text.isNotEmpty) {
          try {
            _onUserTranscript?.call(text);
          } catch (_) {}
        }
      } else if (type == 'transcript') {
        final text = (msg['text'] ?? '').toString();
        if (text.isNotEmpty) {
          try {
            _onTranscript(text);
          } catch (_) {}
        }
      } else if (type == 'turn_complete') {
        _hasCompletedInitialGreeting = true;
        _turnCompleteReceived = true;
        _hasFlushedCurrentTurn = false;
        try {
          _onTurnComplete?.call();
        } catch (_) {}
        if (_pcmOutBuffer.isNotEmpty) {
          _flushPcmBufferToWavQueue();
        } else {
          _checkTurnFinished();
        }
      } else if (type == 'interrupted') {
        interrupt(notifyServer: false);
        _safeState('listening');
      } else if (type == 'details_updated' && msg['details'] != null) {
        try {
          _onDetailsUpdated(jsonEncode(msg['details']));
        } catch (_) {}
      } else if (type == 'error') {
        debugPrint('[NativeLiveVoice] Server error frame: ${msg['message']}');
      }
    } catch (e) {
      debugPrint('[NativeLiveVoice] Message parse error: $e');
    }
  }

  /// Applies a clean ~2.15x (+6.6 dB) loudness boost with a C1-smooth soft-limiter
  /// so Gemini Live's 24kHz PCM16 voice plays loud & punchy on mobile phone speakers
  /// without ever clipping or crackling.
  void _writeBoostedPcm16(Uint8List rawPcm, Uint8List dst, int dstOffset) {
    final samples = rawPcm.length ~/ 2;
    final srcBd = ByteData.sublistView(rawPcm);
    final dstBd = ByteData.sublistView(dst, dstOffset, dstOffset + samples * 2);

    const double gain = 2.15;
    const double knee = 0.75;
    const double headroom = 0.23; // max output = 0.75 + 0.23 = 0.98

    for (int i = 0; i < samples; i++) {
      final s = srcBd.getInt16(i * 2, Endian.little) / 32768.0;
      final g = s * gain;
      final absG = g < 0 ? -g : g;
      double y;
      if (absG <= knee) {
        y = g;
      } else {
        final excess = absG - knee;
        final limited = knee + headroom * (excess / (excess + headroom));
        y = g < 0 ? -limited : limited;
      }
      final outInt = (y * 32767.0).round().clamp(-32768, 32767);
      dstBd.setInt16(i * 2, outInt, Endian.little);
    }
  }

  Uint8List _wrapPcmAsWav(Uint8List pcmBytes, int sampleRate) {
    final dataLen = pcmBytes.length;
    final header = ByteData(44);
    // "RIFF"
    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, 36 + dataLen, Endian.little);
    // "WAVE"
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x41);
    header.setUint8(10, 0x56);
    header.setUint8(11, 0x45);
    // "fmt "
    header.setUint8(12, 0x66);
    header.setUint8(13, 0x6D);
    header.setUint8(14, 0x74);
    header.setUint8(15, 0x20);
    header.setUint32(16, 16, Endian.little); // PCM fmt chunk size
    header.setUint16(20, 1, Endian.little); // PCM format
    header.setUint16(22, 1, Endian.little); // Mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    header.setUint16(32, 2, Endian.little); // BlockAlign
    header.setUint16(34, 16, Endian.little); // BitsPerSample
    // "data"
    header.setUint8(36, 0x64);
    header.setUint8(37, 0x61);
    header.setUint8(38, 0x74);
    header.setUint8(39, 0x61);
    header.setUint32(40, dataLen, Endian.little);

    final out = Uint8List(44 + dataLen);
    out.setRange(0, 44, header.buffer.asUint8List());
    _writeBoostedPcm16(pcmBytes, out, 44);
    return out;
  }

  Future<void> _flushPcmBufferToWavQueue() async {
    if (_pcmOutBuffer.isEmpty || _userStopped) return;
    final rawPcm = _pcmOutBuffer.takeBytes();
    final evenLen = rawPcm.length - (rawPcm.length % 2);
    if (evenLen <= 0) {
      _checkTurnFinished();
      return;
    }
    final pcmSlice = evenLen == rawPcm.length
        ? rawPcm
        : Uint8List.sublistView(rawPcm, 0, evenLen);

    try {
      final dir = await getTemporaryDirectory();
      final seq = ++_wavSeq;
      final filePath = '${dir.path}/live_voice_${DateTime.now().millisecondsSinceEpoch}_$seq.wav';
      final wavBytes = _wrapPcmAsWav(pcmSlice, _outSampleRate);
      await File(filePath).writeAsBytes(wavBytes, flush: true);

      if (_userStopped) {
        _deleteFileQuietly(filePath);
        return;
      }

      _wavQueue.add(filePath);
      if (!_isPlayingWav) {
        _playNextWav();
      }
    } catch (e) {
      debugPrint('[NativeLiveVoice] WAV write error: $e');
      _checkTurnFinished();
    }
  }

  Future<void> _playNextWav() async {
    if (_userStopped || _wavQueue.isEmpty || _player == null) {
      _isPlayingWav = false;
      _checkTurnFinished();
      return;
    }

    _isPlayingWav = true;
    final nextPath = _wavQueue.removeAt(0);
    _currentPlayingPath = nextPath;

    try {
      await _player!.play(DeviceFileSource(nextPath), volume: 1.0);
    } catch (e) {
      debugPrint('[NativeLiveVoice] WAV play error: $e');
      _deleteFileQuietly(nextPath);
      _currentPlayingPath = null;
      _isPlayingWav = false;
      _playNextWav();
    }
  }

  void _onCurrentWavFinished() {
    final finishedPath = _currentPlayingPath;
    _currentPlayingPath = null;
    if (finishedPath != null) {
      _deleteFileQuietly(finishedPath);
    }

    if (_userStopped) {
      _isPlayingWav = false;
      return;
    }

    if (_wavQueue.isNotEmpty) {
      _playNextWav();
    } else if (_pcmOutBuffer.isNotEmpty && _turnCompleteReceived) {
      _isPlayingWav = false;
      _flushPcmBufferToWavQueue();
    } else {
      _isPlayingWav = false;
      _checkTurnFinished();
    }
  }

  void _checkTurnFinished() {
    if (_turnCompleteReceived &&
        !_isPlayingWav &&
        _wavQueue.isEmpty &&
        _pcmOutBuffer.isEmpty) {
      _turnFinishTimer?.cancel();
      // 320ms room-reverb dampening so speaker tail doesn't echo back into mic
      _turnFinishTimer = Timer(const Duration(milliseconds: 320), () {
        if (!_userStopped &&
            _turnCompleteReceived &&
            !_isPlayingWav &&
            _wavQueue.isEmpty &&
            _pcmOutBuffer.isEmpty) {
          _isAiSpeaking = false;
          _safeState('listening');
        }
      });
    }
  }

  void interrupt({bool notifyServer = true}) {
    _turnFinishTimer?.cancel();
    _turnFinishTimer = null;
    _pcmOutBuffer.clear();
    _isAiSpeaking = false;
    _isPlayingWav = false;
    _turnCompleteReceived = true;
    _hasFlushedCurrentTurn = false;

    for (final path in _wavQueue) {
      _deleteFileQuietly(path);
    }
    _wavQueue.clear();

    final cur = _currentPlayingPath;
    _currentPlayingPath = null;
    try {
      _player?.stop();
    } catch (_) {}
    if (cur != null) {
      _deleteFileQuietly(cur);
    }

    if (notifyServer) {
      _sendJson({'type': 'interrupt'});
    }
  }

  void sendTextPrompt(String text) {
    final trimmed = text.trim();
    if (trimmed.isNotEmpty) {
      _sendJson({'type': 'text_prompt', 'text': trimmed});
    }
  }

  void _handleSocketClosed() {
    _clearTimers();
    if (!_userStopped && _lastParams != null && _reconnectAttempts < _maxReconnectAttempts) {
      _reconnectAttempts += 1;
      interrupt(notifyServer: false);
      _safeState('connecting');
      final delayMs = 1000 * _reconnectAttempts;
      debugPrint('[NativeLiveVoice] Auto-reconnecting in ${delayMs}ms (attempt $_reconnectAttempts)...');
      _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
        if (!_userStopped) {
          _openWebSocketAndMic(skipGreeting: _hasCompletedInitialGreeting).catchError((e) {
            debugPrint('[NativeLiveVoice] Reconnect failed: $e');
            _handleSocketClosed();
          });
        }
      });
      return;
    }

    if (!_userStopped) {
      _onError('Live voice connection closed.');
      _safeState('idle');
    }
  }

  void _sendJson(Map<String, dynamic> payload) {
    final ws = _ws;
    if (ws != null && ws.readyState == WebSocket.open) {
      try {
        ws.add(jsonEncode(payload));
      } catch (_) {}
    }
  }

  void _safeState(String state) {
    try {
      _onStateChange(state);
    } catch (_) {}
  }

  void _clearTimers() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _turnFinishTimer?.cancel();
    _turnFinishTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  Future<void> _closeSocketOnly() async {
    await _wsSub?.cancel();
    _wsSub = null;
    final ws = _ws;
    _ws = null;
    if (ws != null) {
      try {
        await ws.close();
      } catch (_) {}
    }
  }

  Future<void> _stopMicOnly() async {
    await _micSub?.cancel();
    _micSub = null;
    final rec = _recorder;
    _recorder = null;
    if (rec != null) {
      try {
        await rec.stop();
      } catch (_) {}
      try {
        await rec.dispose();
      } catch (_) {}
    }
  }

  void _deleteFileQuietly(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Future<void> stop() async {
    _userStopped = true;
    _clearTimers();
    interrupt(notifyServer: false);
    await _stopMicOnly();
    await _closeSocketOnly();
    await _playerCompleteSub?.cancel();
    _playerCompleteSub = null;
    final p = _player;
    _player = null;
    if (p != null) {
      try {
        await p.dispose();
      } catch (_) {}
    }
  }
}

void startLiveVoiceSession({
  required String language,
  required String voice,
  required String name,
  String? userId,
  String? token,
  int? studentClass,
  String? board,
  String? school,
  String? stream,
  String? subjects,
  double? previousClassPercentage,
  String? weakSubjects,
  String? strongSubjects,
  String mode = 'mentor',
  String? subject,
  String? topic,
  String? baseUrl,
  required void Function(String state) onStateChange,
  required void Function(String text) onTranscript,
  void Function(String text)? onUserTranscript,
  void Function()? onTurnComplete,
  void Function(String text)? onStatusHint,
  required void Function(double level) onAudioLevel,
  required void Function(String error) onError,
  required void Function(String detailsJson) onDetailsUpdated,
}) {
  _NativeLiveVoiceSession.instance.start(
    language: language,
    voice: voice,
    name: name,
    userId: userId,
    token: token,
    studentClass: studentClass,
    board: board,
    school: school,
    stream: stream,
    subjects: subjects,
    previousClassPercentage: previousClassPercentage,
    weakSubjects: weakSubjects,
    strongSubjects: strongSubjects,
    mode: mode,
    subject: subject,
    topic: topic,
    baseUrl: baseUrl,
    onStateChange: onStateChange,
    onTranscript: onTranscript,
    onUserTranscript: onUserTranscript,
    onTurnComplete: onTurnComplete,
    onStatusHint: onStatusHint,
    onAudioLevel: onAudioLevel,
    onError: onError,
    onDetailsUpdated: onDetailsUpdated,
  );
}

void interruptLiveVoiceSession() {
  _NativeLiveVoiceSession.instance.interrupt(notifyServer: true);
}

void stopLiveVoiceSession() {
  _NativeLiveVoiceSession.instance.stop();
}

void sendLiveTextPrompt(String text) {
  _NativeLiveVoiceSession.instance.sendTextPrompt(text);
}
