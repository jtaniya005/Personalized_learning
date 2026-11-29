import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/voice_assistant_service.dart';
import '../services/web_audio_helper.dart';
import 'cyberpunk_decorations.dart';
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

class _VoiceAssistantModalState extends State<VoiceAssistantModal>
    with TickerProviderStateMixin {
  AssistantState _state = AssistantState.idle;
  String _statusText = 'Tap microphone to speak with Buddy';
  String _userSpeech = '';
  String _assistantReply = '';
  double _amplitude = 0.0;
  bool _isOnline = false;

  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _breatheController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    widget.voiceService.speakingStream.listen((isSpeaking) {
      if (!isSpeaking && _state == AssistantState.speaking) {
        if (mounted) {
          setState(() {
            _state = AssistantState.listening;
            _statusText = 'Listening... Speak your question';
          });
          // Automatically start listening for student's voice response after speaking
          widget.voiceService.startRecording();
        }
      }
    });

    widget.voiceService.amplitudeStream.listen((amp) {
      if (mounted && _state == AssistantState.listening) {
        setState(() => _amplitude = amp);
      }
    });

    _checkServer();

    // ── Instant Live Voice Session (Voice-to-Voice WebSocket with gemini-live-2.5-flash-native-audio) ──
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kIsWeb) {
        _startLiveSession();
      } else {
        _speakInitialGreeting();
      }
    });
  }

  void _startLiveSession() {
    final user = AuthService.currentUser;
    final name = user?['name'] ?? 'Amit';
    setState(() {
      _state = AssistantState.thinking;
      _statusText = 'Connecting to Gemini Live Voice...';
      _assistantReply = '';
    });

    startLiveVoiceSession(
      language: 'hi',
      voice: 'Puck',
      name: name,
      onStateChange: (stateStr) {
        if (!mounted) return;
        setState(() {
          if (stateStr == 'speaking') {
            _state = AssistantState.speaking;
            _statusText = 'Midnight Skipper is speaking...';
          } else if (stateStr == 'listening') {
            _state = AssistantState.listening;
            _statusText = 'Listening... Speak your question';
          } else if (stateStr == 'connecting') {
            _state = AssistantState.thinking;
            _statusText = 'Connecting to Gemini Live Voice...';
          } else if (stateStr == 'idle') {
            _state = AssistantState.idle;
            _statusText = 'Tap avatar to talk with Midnight Skipper';
          }
        });
      },
      onTranscript: (chunk) {
        if (!mounted) return;
        setState(() {
          _assistantReply += chunk;
        });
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
          _statusText = 'Tap avatar to start live voice';
        });
      },
      onDetailsUpdated: (details) {
        debugPrint('[VoiceModal] Details updated: $details');
      },
    );
  }

  Future<void> _speakInitialGreeting() async {
    const greeting = "नमस्ते! मैं आपका पर्सनल मेंटर मिडनाइट स्किपर हूँ। Life is just like a race — जो कभी रुकते नहीं, वही इतिहास रचते हैं! तो चलिए शुरू करते हैं, आपका शुभ नाम क्या है?";
    if (!mounted) return;
    setState(() {
      _state = AssistantState.speaking;
      _statusText = 'Midnight Skipper is speaking...';
      _assistantReply = greeting;
    });

    try {
      await widget.voiceService.speakText(greeting, language: 'hi');
    } catch (e) {
      debugPrint('[VoiceModal] Greeting playback error: $e');
      if (mounted) {
        setState(() {
          _state = AssistantState.idle;
          _statusText = 'Tap avatar to speak with Buddy';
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
    if (kIsWeb) {
      stopLiveVoiceSession();
    }
    _pulseController.dispose();
    _rotationController.dispose();
    _breatheController.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (kIsWeb) {
      if (_state == AssistantState.speaking || _state == AssistantState.listening || _state == AssistantState.thinking) {
        stopLiveVoiceSession();
        setState(() {
          _state = AssistantState.idle;
          _statusText = 'Voice paused. Tap avatar to talk.';
        });
      } else {
        _startLiveSession();
      }
      return;
    }

    if (_state == AssistantState.listening) {
      setState(() {
        _state = AssistantState.thinking;
        _statusText = 'Thinking with Gemini 2.5 Flash...';
      });

      try {
        final response = await widget.voiceService.stopRecordingAndSend();
        if (response != null && mounted) {
          setState(() {
            _userSpeech = response.question;
            _assistantReply = response.reply;
            _state = AssistantState.speaking;
            _statusText = 'Buddy is speaking...';
          });

          widget.onInteractionComplete?.call(response.question, response.reply);
          await widget.voiceService.playVoiceResponse(response);
        } else if (mounted) {
          setState(() {
            _state = AssistantState.idle;
            _statusText = 'No speech detected. Please tap again.';
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _state = AssistantState.idle;
            _statusText = 'Voice query processed. Tap to continue.';
          });
        }
      }
    } else if (_state == AssistantState.speaking) {
      await widget.voiceService.stopSpeaking();
      setState(() {
        _state = AssistantState.idle;
        _statusText = 'Voice stopped. Tap avatar to speak.';
      });
    } else if (_state == AssistantState.idle) {
      final started = await widget.voiceService.startRecording();
      if (started && mounted) {
        setState(() {
          _state = AssistantState.listening;
          _statusText = 'Listening... Tap again when finished';
          _userSpeech = '';
        });
      }
    }
  }

  Future<void> _askQuickPrompt(String prompt) async {
    if (kIsWeb) {
      setState(() {
        _userSpeech = prompt;
        _assistantReply = '';
        _state = AssistantState.thinking;
        _statusText = 'Midnight Skipper is thinking...';
      });
      sendLiveTextPrompt(prompt);
      return;
    }

    if (_state == AssistantState.listening) {
      await widget.voiceService.cancelRecording();
    }
    setState(() {
      _state = AssistantState.thinking;
      _userSpeech = prompt;
      _statusText = 'Thinking with Gemini 2.5 Flash...';
    });

    try {
      final response = await widget.voiceService.sendTextMessage(prompt);
      if (mounted) {
        setState(() {
          _assistantReply = response.reply;
          _state = AssistantState.speaking;
          _statusText = 'Buddy is speaking...';
        });

        widget.onInteractionComplete?.call(prompt, response.reply);
        await widget.voiceService.playVoiceResponse(response);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _state = AssistantState.idle;
          _statusText = 'Tap microphone to speak';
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
        color: const Color(0xFF0C1022),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 14),

            // Top Header: Title, Status Pill, Close
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: CyberpunkColors.cyanPurpleGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: CyberpunkColors.neonCyan.withOpacity(0.4),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(Icons.smart_toy_rounded, size: 22, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Voice AI Mentor',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _isOnline ? const Color(0xFF064E3B) : const Color(0xFF7F1D1D),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _isOnline ? CyberpunkColors.neonCyan : Colors.redAccent,
                        ),
                        boxShadow: [
                          if (_isOnline)
                            BoxShadow(
                              color: CyberpunkColors.neonCyan.withOpacity(0.3),
                              blurRadius: 6,
                            ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isOnline ? CyberpunkColors.neonCyan : Colors.redAccent,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _isOnline ? 'Online' : 'Offline',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
                          color: Colors.white.withOpacity(0.08),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withOpacity(0.15)),
                        ),
                        child: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Central Reactive VoiceOrb Widget (matching Voice_AI)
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
                    color: (_state == AssistantState.listening
                            ? CyberpunkColors.neonCyan
                            : CyberpunkColors.neonPurple)
                        .withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (_state == AssistantState.listening
                              ? CyberpunkColors.neonCyan
                              : CyberpunkColors.neonPurple)
                          .withOpacity(0.35),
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
                        color: _state == AssistantState.listening
                            ? CyberpunkColors.neonCyan
                            : CyberpunkColors.neonPurple,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _state == AssistantState.speaking
                            ? 'Midnight Skipper is speaking...'
                            : _state == AssistantState.listening
                                ? 'Listening... (Speak your question)'
                                : 'Thinking...',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _state == AssistantState.listening
                              ? CyberpunkColors.neonCyan
                              : CyberpunkColors.neonPurple,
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
                  color: const Color(0xFF141933).withOpacity(0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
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
                          const Icon(Icons.mic_rounded, size: 14, color: CyberpunkColors.neonCyan),
                          const SizedBox(width: 6),
                          Text(
                            'You:',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: CyberpunkColors.neonCyan,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _userSpeech,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (_assistantReply.isNotEmpty) ...[
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 14, color: CyberpunkColors.neonPurple),
                          const SizedBox(width: 6),
                          Text(
                            'Midnight Skipper:',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: CyberpunkColors.neonPurple,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _assistantReply,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.92),
                          height: 1.4,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

            // ── Attractive Neon Glassmorphic Voice Control Dock ──
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 1. Speaker Audio Indicator / Mute Toggle Button
                  GestureDetector(
                    onTap: () {
                      if (_state == AssistantState.speaking) {
                        widget.voiceService.stopSpeaking();
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF141933).withOpacity(0.85),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CyberpunkColors.neonCyan.withOpacity(0.4),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: CyberpunkColors.neonCyan.withOpacity(0.2),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.volume_up_rounded,
                          color: CyberpunkColors.neonCyan,
                          size: 21,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 22),

                  // 2. Central Glowing Neon Action Button (Speak / Pause)
                  GestureDetector(
                    onTap: _toggleVoice,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: CyberpunkColors.cyanPurpleGradient,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (_state == AssistantState.listening
                                    ? CyberpunkColors.neonCyan
                                    : CyberpunkColors.neonPurple)
                                .withOpacity(0.55),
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
                        color: const Color(0xFF141933).withOpacity(0.85),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CyberpunkColors.neonPurple.withOpacity(0.4),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: CyberpunkColors.neonPurple.withOpacity(0.2),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.refresh_rounded,
                          color: CyberpunkColors.neonPurple,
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
    );
  }
}
