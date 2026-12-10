import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/api_config.dart';
import '../services/auth_service.dart';
import '../services/voice_assistant_service.dart';
import '../services/web_audio_helper.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import 'voice_orb.dart';

enum AssistantState { idle, listening, thinking, speaking }

class VoiceAssistantModal extends StatefulWidget {
  final VoiceAssistantService voiceService;
  final Function(String userText, String assistantReply)? onInteractionComplete;

  const VoiceAssistantModal({
    super.key,
    required this.voiceService,
    this.onInteractionComplete,
  });

  @override
  State<VoiceAssistantModal> createState() => _VoiceAssistantModalState();
}

class _VoiceAssistantModalState extends State<VoiceAssistantModal> {
  AssistantState _state = AssistantState.idle;
  String _userSpeech = '';
  String _assistantReply = '';
  double _amplitude = 0.0;
  bool _isOnline = false;

  StreamSubscription<bool>? _speakingSub;
  StreamSubscription<double>? _amplitudeSub;

  @override
  void initState() {
    super.initState();

    _speakingSub = widget.voiceService.speakingStream.listen((isSpeaking) {
      if (!isSpeaking && _state == AssistantState.speaking) {
        if (mounted) {
          setState(() {
            _state = AssistantState.listening;
          });
          // Automatically start listening for student's voice response after speaking
          widget.voiceService.startRecording();
        }
      }
    });

    _amplitudeSub = widget.voiceService.amplitudeStream.listen((amp) {
      if (mounted && _state == AssistantState.listening) {
        setState(() => _amplitude = amp);
      }
    });

    _checkServer();

    // ── Instant Live Voice Session (Voice-to-Voice WebSocket with gemini-live-2.5-flash-native-audio) ──
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (kIsWeb) {
        _startLiveSession();
      } else {
        _speakInitialGreeting();
      }
    });
  }

  Future<void> _startLiveSession() async {
    final user = AuthService.currentUser;
    final token = await AuthService.getAccessToken();
    final name = (user?['name'] ?? 'Student').toString();
    final userId = user?['id']?.toString();
    final studentClass = (user?['student_class'] as num?)?.toInt() ?? 10;
    final board = user?['board']?.toString();
    final school = user?['school']?.toString();
    final stream = user?['stream']?.toString();
    final subjectsCsv = ((user?['subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .join(',');
    final prevPctRaw = user?['previous_class_percentage'] ??
        (user?['marksheet_data'] is Map ? user!['marksheet_data']['percentage'] : null);
    final prevPct = prevPctRaw is num ? prevPctRaw.toDouble() : null;
    final weakCsv = ((user?['weak_subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .join(',');
    final strongCsv = ((user?['strong_subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .join(',');
    final lang = languageNotifier.value == 'hi' ? 'hi' : 'hinglish';
    if (!mounted) return;
    setState(() {
      _state = AssistantState.thinking;
      _assistantReply = '';
    });

    startLiveVoiceSession(
      language: lang,
      voice: 'Puck',
      name: name,
      userId: userId,
      token: token,
      studentClass: studentClass,
      board: board,
      school: school,
      stream: stream,
      subjects: subjectsCsv.isNotEmpty ? subjectsCsv : null,
      previousClassPercentage: prevPct,
      weakSubjects: weakCsv.isNotEmpty ? weakCsv : null,
      strongSubjects: strongCsv.isNotEmpty ? strongCsv : null,
      baseUrl: ApiConfig.baseUrl,
      onStateChange: (stateStr) {
        if (!mounted) return;
        setState(() {
          if (stateStr == 'speaking') {
            _state = AssistantState.speaking;
          } else if (stateStr == 'listening') {
            _state = AssistantState.listening;
          } else if (stateStr == 'connecting') {
            _state = AssistantState.thinking;
          } else if (stateStr == 'idle') {
            _state = AssistantState.idle;
          }
        });
      },
      onUserTranscript: (chunk) {
        if (!mounted) return;
        setState(() {
          _userSpeech += chunk;
        });
      },
      onTranscript: (chunk) {
        if (!mounted) return;
        setState(() {
          _assistantReply += chunk;
        });
      },
      onTurnComplete: () {
        if (!mounted) return;
        final u = _userSpeech.trim();
        final a = _assistantReply.trim();
        if (u.isNotEmpty && a.isNotEmpty) {
          widget.onInteractionComplete?.call(u, a);
        }
      },
      onAudioLevel: (lvl) {
        if (!mounted) return;
        setState(() => _amplitude = lvl);
      },
      onError: (err) {
        debugPrint('[VoiceModal] Live voice error: $err');
        if (!mounted) return;
        setState(() {
          _state = AssistantState.idle;
        });
      },
      onDetailsUpdated: (details) {
        debugPrint('[VoiceModal] Details updated: $details');
      },
    );
  }

  Future<void> _speakInitialGreeting() async {
    const greeting = "नमस्ते! मैं आपका पर्सनल AI मेंटर लर्न बडी हूँ। आज किस टॉपिक में मदद चाहिए?";
    if (!mounted) return;
    setState(() {
      _state = AssistantState.speaking;
      _assistantReply = greeting;
    });

    try {
      await widget.voiceService.speakText(greeting, language: 'hi');
    } catch (e) {
      debugPrint('[VoiceModal] Greeting playback error: $e');
      if (mounted) {
        setState(() {
          _state = AssistantState.idle;
        });
      }
    }
  }

  Future<void> _checkServer() async {
    final online = await widget.voiceService.checkHealth();
    if (mounted) setState(() => _isOnline = online);
  }

  @override
  void dispose() {
    _speakingSub?.cancel();
    _amplitudeSub?.cancel();
    if (kIsWeb) {
      stopLiveVoiceSession();
    }
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (kIsWeb) {
      if (_state == AssistantState.speaking || _state == AssistantState.listening || _state == AssistantState.thinking) {
        stopLiveVoiceSession();
        setState(() {
          _state = AssistantState.idle;
        });
      } else {
        _startLiveSession();
      }
      return;
    }

    if (_state == AssistantState.listening) {
      setState(() {
        _state = AssistantState.thinking;
      });

      try {
        final response = await widget.voiceService.stopRecordingAndSend();
        if (response != null && mounted) {
          setState(() {
            _userSpeech = response.question;
            _assistantReply = response.reply;
            _state = AssistantState.speaking;
          });

          widget.onInteractionComplete?.call(response.question, response.reply);
          await widget.voiceService.playVoiceResponse(response);
        } else if (mounted) {
          setState(() {
            _state = AssistantState.idle;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _state = AssistantState.idle;
          });
        }
      }
    } else if (_state == AssistantState.speaking) {
      await widget.voiceService.stopSpeaking();
      if (!mounted) return;
      setState(() {
        _state = AssistantState.idle;
      });
    } else if (_state == AssistantState.idle) {
      final started = await widget.voiceService.startRecording();
      if (started && mounted) {
        setState(() {
          _state = AssistantState.listening;
          _userSpeech = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: AppColors.rule),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.14),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lavenderBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 14),

              // Top Header: Title, Status Pill, Close
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.deepLavender, AppColors.lavender],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.lavender.withOpacity(0.32),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(Icons.smart_toy_rounded, size: 22, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Voice AI Mentor',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _isOnline
                            ? AppColors.lightGreen.withOpacity(0.14)
                            : AppColors.softCoral.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _isOnline ? AppColors.lightGreen : AppColors.marigoldDeep,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isOnline ? AppColors.lightGreen : AppColors.marigoldDeep,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _isOnline ? 'Online' : 'Offline',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _isOnline ? AppColors.lightGreen : AppColors.marigoldDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.lavenderTint,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.rule),
                        ),
                        child: Icon(Icons.close_rounded, color: AppColors.textDark, size: 18),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Central Reactive VoiceOrb Widget
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: VoiceOrb(
                state: _state == AssistantState.listening
                    ? VoiceOrbState.listening
                    : _state == AssistantState.thinking
                        ? VoiceOrbState.processing
                        : _state == AssistantState.speaking
                            ? VoiceOrbState.speaking
                            : VoiceOrbState.idle,
                audioLevel: _amplitude,
                size: 155,
                onTap: _toggleVoice,
              ),
            ),

            const SizedBox(height: 8),

            // Live Conversational Status & Instruction (Only when active)
            if (_state != AssistantState.idle)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderTint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.lavender.withOpacity(0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _state == AssistantState.listening
                            ? Icons.graphic_eq_rounded
                            : (_state == AssistantState.speaking
                                ? Icons.volume_up_rounded
                                : Icons.hourglass_top_rounded),
                        size: 15,
                        color: AppColors.primaryText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _state == AssistantState.speaking
                            ? 'AI Mentor is speaking...'
                            : _state == AssistantState.listening
                                ? 'Listening... (Speak your question)'
                                : 'Connecting to your mentor...',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // Transcription & Live Subtitles Bubble
            if (_userSpeech.isNotEmpty || _assistantReply.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.paperCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.rule),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.deepLavender.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_userSpeech.isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(Icons.mic_rounded, size: 14, color: AppColors.primaryText),
                          const SizedBox(width: 6),
                          Text(
                            'You:',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _userSpeech,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (_assistantReply.isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.primaryText),
                          const SizedBox(width: 6),
                          Text(
                            'AI Mentor:',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 140),
                        child: SingleChildScrollView(
                          child: Text(
                            _assistantReply,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textDark,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // ── Lavender Cream Voice Control Dock ──
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 1. Speaker Audio Indicator / Mute Toggle Button
                  GestureDetector(
                    onTap: () async {
                      if (_state == AssistantState.speaking) {
                        if (kIsWeb) {
                          stopLiveVoiceSession();
                        } else {
                          await widget.voiceService.stopSpeaking();
                        }
                        if (mounted) {
                          setState(() => _state = AssistantState.idle);
                        }
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.lavenderBorder,
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.deepLavender.withOpacity(0.08),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          Icons.volume_up_rounded,
                          color: AppColors.primaryText,
                          size: 21,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 22),

                  // 2. Central Lavender Action Button (Speak / Pause)
                  GestureDetector(
                    onTap: _toggleVoice,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.deepLavender, AppColors.lavender],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.lavender.withOpacity(0.4),
                            blurRadius: 18,
                            spreadRadius: 2,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          _state == AssistantState.idle
                              ? Icons.mic_rounded
                              : (_state == AssistantState.listening
                                  ? Icons.graphic_eq_rounded
                                  : Icons.pause_rounded),
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 22),

                  // 3. Reset / Reconnect Live Voice Session
                  GestureDetector(
                    onTap: () {
                      if (kIsWeb) {
                        stopLiveVoiceSession();
                        _startLiveSession();
                      } else {
                        _speakInitialGreeting();
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.lavenderBorder,
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.deepLavender.withOpacity(0.08),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          Icons.refresh_rounded,
                          color: AppColors.primaryText,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
