import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/flashcard_model.dart';
import '../services/learning_api_service.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/waveform_visualizer.dart';
import '../widgets/math_text.dart';
import '../widgets/talking_avatar_stage.dart';
import '../widgets/three_d_icons.dart';

class VivaScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialTopic;

  const VivaScreen({
    super.key,
    this.initialSubject,
    this.initialTopic,
  });

  @override
  State<VivaScreen> createState() => _VivaScreenState();
}

class _VivaScreenState extends State<VivaScreen> {
  String _subject = 'Science';
  final TextEditingController _topicController = TextEditingController();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SpeechToText _speech = SpeechToText();
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();

  List<String> _subjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  Map<String, List<String>> _chaptersBySubject = {};

  bool _vivaStarted = false;
  bool _isListening = false;
  bool _isThinking = false;
  bool _isSpeaking = false;
  bool _isEvaluating = false;
  bool _handsFreeMode = true;
  bool _showTranscript = false; // Default: pure Talking Avatar (no chat text)
  bool _speechReady = false;
  String _language = 'hinglish';
  String _liveTranscript = '';

  int _listenSessionId = 0;
  int _submittedSessionId = -1;
  String _lastSubmittedText = '';
  DateTime? _lastSubmittedAt;

  Timer? _silenceTimer;
  StreamSubscription<void>? _playerCompleteSub;

  final List<Map<String, String>> _turns = []; // {'role': 'examiner'|'student', 'text': '...'}
  VivaScorecard? _scorecard;

  @override
  void initState() {
    super.initState();
    _loadStudentCurriculum();
    _initAudioAndTts();
  }

  void _initAudioAndTts() {
    _playerCompleteSub = _player.onPlayerComplete.listen((_) {
      _onExaminerFinishedSpeaking();
    });
    _tts.setCompletionHandler(() {
      _onExaminerFinishedSpeaking();
    });
    _tts.setCancelHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setErrorHandler((_) {
      _onExaminerFinishedSpeaking();
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadStudentCurriculum() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
    if (!mounted) return;
    final subs = List<String>.from(data.subjects);
    if (widget.initialSubject != null &&
        widget.initialSubject!.trim().isNotEmpty &&
        !subs.contains(widget.initialSubject!.trim())) {
      subs.insert(0, widget.initialSubject!.trim());
    }
    setState(() {
      _subjects = subs;
      _chaptersBySubject = data.chaptersBySubject;
      _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
          ? widget.initialSubject!.trim()
          : _subjects.first;
      final chaps = _chaptersBySubject[_subject] ?? [];
      _topicController.text = (widget.initialTopic != null && widget.initialTopic!.trim().isNotEmpty)
          ? widget.initialTopic!.trim()
          : (chaps.isNotEmpty ? chaps.first : '$_subject Core Concept');
    });
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _playerCompleteSub?.cancel();
    _speech.stop();
    _player.dispose();
    _tts.stop();
    _scrollController.dispose();
    _topicController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _speakText(String text, {String? audioBase64}) async {
    if (!mounted) return;
    setState(() => _isSpeaking = true);

    if (audioBase64 != null && audioBase64.isNotEmpty) {
      try {
        await _player.stop();
        await _player.play(BytesSource(base64Decode(audioBase64)));
        return;
      } catch (_) {}
    }

    // Fallback to device TTS so AI ALWAYS speaks aloud like a real examiner
    try {
      final clean = text
          .replaceAll(RegExp(r'[\*\#`\$]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      await _tts.setLanguage(_language == 'en' ? 'en-IN' : 'hi-IN');
      await _tts.setSpeechRate(0.5);
      await _tts.speak(clean);
    } catch (_) {
      _onExaminerFinishedSpeaking();
    }
  }

  Future<void> _stopSpeaking() async {
    await _player.stop();
    await _tts.stop();
    if (mounted) setState(() => _isSpeaking = false);
  }

  void _onExaminerFinishedSpeaking() {
    if (!mounted) return;
    setState(() => _isSpeaking = false);
    // Natural human turn-taking: auto-open mic after examiner finishes speaking
    if (_handsFreeMode && _vivaStarted && !_isThinking && !_isEvaluating && _scorecard == null) {
      Future.delayed(const Duration(milliseconds: 450), () {
        if (mounted && _handsFreeMode && _vivaStarted && !_isListening && !_isThinking && !_isSpeaking) {
          _startListening();
        }
      });
    }
  }

  void _startViva() {
    final topic = _topicController.text.trim();
    if (topic.isEmpty) return;
    final greeting =
        'Namaste! Today YOU are the teacher for "$topic" in $_subject. Go ahead and explain the main concept to me in your own words — whenever you pause, I will ask my next question!';
    setState(() {
      _vivaStarted = true;
      _scorecard = null;
      _turns.clear();
      _turns.add({'role': 'examiner', 'text': greeting});
    });
    _scrollToBottom();
    // Speak greeting aloud -> automatically starts listening when greeting ends
    _speakText(greeting);
  }

  Future<void> _startListening() async {
    if (_isListening || _isThinking || _isEvaluating) return;
    if (_isSpeaking) {
      await _stopSpeaking();
    }

    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if ((status == 'done' || status == 'notListening') && _isListening) {
            _autoSubmitCapturedSpeech(_listenSessionId);
          }
        },
        onError: (_) {
          if (!mounted) return;
          if (_isListening) {
            _autoSubmitCapturedSpeech(_listenSessionId);
          }
        },
      );
    }

    if (!_speechReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone unavailable — tap Show Text icon above to type.')),
        );
      }
      return;
    }

    _silenceTimer?.cancel();
    _liveTranscript = '';
    _inputController.clear();
    final currentSession = ++_listenSessionId;
    setState(() => _isListening = true);

    await _speech.listen(
      localeId: _language == 'en' ? 'en_IN' : 'hi_IN',
      pauseFor: const Duration(milliseconds: 1800),
      listenFor: const Duration(seconds: 45),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (res) {
        // Strict session guard prevents stale/duplicate emissions
        if (!mounted ||
            currentSession != _listenSessionId ||
            _submittedSessionId == currentSession ||
            !_isListening ||
            _isThinking ||
            _isSpeaking) {
          return;
        }
        final words = res.recognizedWords.trim();
        if (words.isNotEmpty) {
          _liveTranscript = words;
          if (_showTranscript) {
            setState(() => _inputController.text = words);
          } else {
            _inputController.text = words;
          }

          // Reset silence debounce every time user speaks a new word
          _silenceTimer?.cancel();
          if (res.finalResult) {
            _autoSubmitCapturedSpeech(currentSession);
          } else {
            _silenceTimer = Timer(const Duration(milliseconds: 1550), () {
              if (mounted && currentSession == _listenSessionId && _isListening) {
                _autoSubmitCapturedSpeech(currentSession);
              }
            });
          }
        }
      },
    );
  }

  Future<void> _autoSubmitCapturedSpeech(int sessionId) async {
    // Hard single-fire lock per listening session so a question NEVER sends twice!
    if (sessionId != _listenSessionId || _submittedSessionId == sessionId) {
      return;
    }
    _submittedSessionId = sessionId;
    _silenceTimer?.cancel();

    final captured = (_liveTranscript.isNotEmpty ? _liveTranscript : _inputController.text).trim();
    _liveTranscript = '';
    _inputController.clear();

    if (mounted) {
      setState(() => _isListening = false);
    }
    if (_speech.isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
    }

    if (captured.isEmpty || _isThinking) return;

    // Extra safety: ignore exact duplicate utterance within 4 seconds
    final now = DateTime.now();
    if (_lastSubmittedText.toLowerCase() == captured.toLowerCase() &&
        _lastSubmittedAt != null &&
        now.difference(_lastSubmittedAt!) < const Duration(seconds: 4)) {
      return;
    }
    _lastSubmittedText = captured;
    _lastSubmittedAt = now;

    await _submitStudentTurn(captured);
  }

  Future<void> _toggleMic() async {
    if (_isSpeaking) {
      // Human barge-in: interrupt AI and start listening immediately
      await _stopSpeaking();
      await _startListening();
      return;
    }
    if (_isListening) {
      await _autoSubmitCapturedSpeech(_listenSessionId);
      return;
    }
    await _startListening();
  }

  Future<void> _submitStudentTurn(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isThinking) return;

    _silenceTimer?.cancel();
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (_isSpeaking) {
      await _stopSpeaking();
    }

    setState(() {
      _isListening = false;
      _turns.add({'role': 'student', 'text': trimmed});
      _inputController.clear();
      _isThinking = true;
    });
    _scrollToBottom();

    final res = await LearningApiService.sendVivaTurn(
      subject: _subject,
      topic: _topicController.text.trim(),
      studentAnswer: trimmed,
      history: _turns,
      language: _language,
    );

    final reply = (res?['examiner_reply'] ??
            'Great explanation! Can you also tell me one real-life application or the key formula for ${_topicController.text.trim()}?')
        .toString();

    if (!mounted) return;
    setState(() {
      _turns.add({'role': 'examiner', 'text': reply});
      _isThinking = false;
    });
    _scrollToBottom();

    // Immediately speak examiner reply -> auto-resumes mic when finished!
    await _speakText(reply, audioBase64: res?['audio_base64']?.toString());
  }

  Future<void> _finishAndEvaluate() async {
    if (_turns.where((t) => t['role'] == 'student').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please explain at least one point before evaluating!')),
      );
      return;
    }

    setState(() => _isEvaluating = true);
    final transcript = _turns.map((t) => '${t['role'] == 'student' ? 'Student' : 'Examiner'}: ${t['text']}').join('\n');

    final card = await LearningApiService.evaluateViva(
      subject: _subject,
      topic: _topicController.text.trim(),
      transcript: transcript,
    );

    if (!mounted) return;
    setState(() {
      _isEvaluating = false;
      _scorecard = card ??
          const VivaScorecard(
            score: 7.5,
            strengths: ['Clear intuitive explanation of the main concept.'],
            gaps: ['Mention exact SI units and formula derivation.'],
            revisionTip: 'Summarize the concept in 3 crisp bullet points before board exams.',
            xpEarned: 45,
          );
    });
    _showScorecardModal(_scorecard!);
  }

  void _showScorecardModal(VivaScorecard card) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    Text('VIVA SCORECARD',
                        style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.lavender, letterSpacing: 1.1)),
                    const SizedBox(height: 6),
                    Text('${card.score.toStringAsFixed(1)} / 10',
                        style: GoogleFonts.poppins(
                            fontSize: 38, fontWeight: FontWeight.w800, color: AppColors.primaryText)),
                    Text('+${card.xpEarned} XP Earned',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AppColors.successText)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text('Strong Points', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.successText)),
              const SizedBox(height: 6),
              ...card.strengths.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('✓  $s', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                  )),
              const SizedBox(height: 12),
              Text('Conceptual Gaps to Revise',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.marigoldDeep)),
              const SizedBox(height: 6),
              ...card.gaps.map((g) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('•  $g', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                  )),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lavenderTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Text(
                  'Quick Tip: ${card.revisionTip}',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primaryText),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryAction,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() => _vivaStarted = false);
                  },
                  child: const Text('Start Another Viva Topic'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    final isAvatarCallMode = _vivaStarted && !_showTranscript;
    return Scaffold(
      backgroundColor: isAvatarCallMode ? const Color(0xFF0A0D1E) : AppColors.paper,
      appBar: AppBar(
        backgroundColor: isAvatarCallMode ? const Color(0xFF10142A) : null,
        foregroundColor: isAvatarCallMode ? Colors.white : null,
        elevation: 0,
        title: Text(
          'Teach Buddy • Oral Viva',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            color: isAvatarCallMode ? Colors.white : AppColors.textDark,
          ),
        ),
        actions: [
          if (_vivaStarted) ...[
            IconButton(
              tooltip: _showTranscript ? 'Back to Talking Avatar' : 'Show Text Transcript',
              icon: Icon(
                _showTranscript ? Icons.face_rounded : Icons.subtitles_outlined,
                color: isAvatarCallMode ? Colors.white : AppColors.primaryText,
              ),
              onPressed: () => setState(() => _showTranscript = !_showTranscript),
            ),
            TextButton(
              onPressed: _isEvaluating ? null : _finishAndEvaluate,
              child: Text(
                _isEvaluating ? 'Scoring...' : 'End & Score',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: isAvatarCallMode ? const Color(0xFFFBBF24) : AppColors.marigoldDeep,
                ),
              ),
            ),
          ],
        ],
      ),
      body: _vivaStarted ? _buildLiveVivaBody() : _buildSetupBody(),
    );
  }

  Widget _buildSetupBody() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        LavenderHeroBanner(
          padding: const EdgeInsets.all(20),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ThreeDIconBadge.mic(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Feynman Technique Oral Viva',
                      style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Explain a chapter out loud in Hindi, English, or Hinglish. Buddy acts as a friendly examiner, asks 3-5 cross-questions, and scores your clarity out of 10.',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.92), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Select Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _subjects.map((s) {
            return LavenderChoiceChip(
              label: s,
              selected: s == _subject,
              onTap: () {
                final chaps = _chaptersBySubject[s] ?? [];
                setState(() {
                  _subject = s;
                  if (chaps.isNotEmpty) {
                    _topicController.text = chaps.first;
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text('Chapter / Topic to Teach', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: _topicController,
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
          decoration: InputDecoration(
            hintText: 'e.g., Ohm\'s Law, Gauss\'s Law, Photosynthesis...',
            filled: true,
            fillColor: AppColors.paperCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        if ((_chaptersBySubject[_subject] ?? []).isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: (_chaptersBySubject[_subject] ?? []).map((c) {
              return ActionChip(
                label: Text(c, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textDark)),
                backgroundColor: AppColors.lavenderTint,
                side: BorderSide(color: AppColors.cardBorder),
                onPressed: () => setState(() => _topicController.text = c),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 16),
        Text('Viva Language', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Row(
          children: [
            ('hinglish', 'Hinglish'),
            ('en', 'English'),
            ('hi', 'Hindi'),
          ].map((entry) {
            final active = _language == entry.$1;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Center(child: Text(entry.$2)),
                  selected: active,
                  selectedColor: AppColors.primaryAction,
                  backgroundColor: AppColors.paperCard,
                  side: BorderSide(color: active ? AppColors.primaryAction : AppColors.cardBorder),
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(color: active ? Colors.white : AppColors.textDark, fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _language = entry.$1),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 26),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _startViva,
            icon: const Icon(Icons.mic_rounded),
            label: Text('Start Oral Viva', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveVivaBody() {
    final studentTurnsCount = _turns.where((t) => t['role'] == 'student').length;

    AvatarVoiceState avatarState;
    String statusLabel;
    Color statusColor;
    if (_isListening) {
      avatarState = AvatarVoiceState.listening;
      statusLabel = 'Listening to your explanation...';
      statusColor = const Color(0xFF22D3A6);
    } else if (_isThinking) {
      avatarState = AvatarVoiceState.thinking;
      statusLabel = 'Mentor is evaluating your response...';
      statusColor = const Color(0xFFF59E0B);
    } else if (_isSpeaking) {
      avatarState = AvatarVoiceState.speaking;
      statusLabel = 'Mentor is speaking · Tap avatar to interrupt';
      statusColor = const Color(0xFF7B6EF6);
    } else {
      avatarState = AvatarVoiceState.idle;
      statusLabel = _handsFreeMode ? 'Hands-Free Ready · Tap mic to speak' : 'Tap mic to speak';
      statusColor = AppColors.textMuted;
    }

    // Default immersive 3D Talking Avatar view (no chat bubbles on screen!)
    if (!_showTranscript) {
      return TalkingAvatarStage(
        voiceState: avatarState,
        avatarName: 'AI Mentor',
        subtitle: '$_subject • ${_topicController.text.trim()} ($studentTurnsCount/4)',
        statusText: statusLabel,
        onAvatarOrMicTap: _toggleMic,
        bottomControls: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 26),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Hands-Free Auto Loop Toggle
                _avatarActionButton(
                  icon: _handsFreeMode ? Icons.record_voice_over_rounded : Icons.mic_off_rounded,
                  label: _handsFreeMode ? 'Auto ON' : 'Manual',
                  bg: _handsFreeMode
                      ? const Color(0xFF2A2E52)
                      : Colors.white.withOpacity(0.08),
                  fg: _handsFreeMode ? const Color(0xFF22D3A6) : Colors.white70,
                  onTap: () {
                    setState(() => _handsFreeMode = !_handsFreeMode);
                    if (_handsFreeMode && !_isListening && !_isSpeaking && !_isThinking) {
                      _startListening();
                    }
                  },
                ),

                // Main Big Mic / Interrupt Button
                GestureDetector(
                  onTap: _toggleMic,
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isListening
                          ? const Color(0xFFEF4444)
                          : (_isSpeaking
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF7B6EF6)),
                      boxShadow: [
                        BoxShadow(
                          color: (_isListening
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFF7B6EF6))
                              .withOpacity(0.45),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isListening
                          ? Icons.graphic_eq_rounded
                          : (_isSpeaking ? Icons.pan_tool_alt_rounded : Icons.mic_rounded),
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),

                // Show Text Toggle
                _avatarActionButton(
                  icon: Icons.subtitles_outlined,
                  label: 'Show Text',
                  bg: Colors.white.withOpacity(0.08),
                  fg: Colors.white,
                  onTap: () => setState(() => _showTranscript = true),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppColors.lavenderTint,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$_subject • ${_topicController.text.trim()} ($studentTurnsCount/4)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.primaryText),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  setState(() => _handsFreeMode = !_handsFreeMode);
                  if (_handsFreeMode && !_isListening && !_isSpeaking && !_isThinking) {
                    _startListening();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _handsFreeMode ? AppColors.primaryAction : AppColors.paperCard,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _handsFreeMode ? Icons.record_voice_over_rounded : Icons.mic_off_rounded,
                        size: 13,
                        color: _handsFreeMode ? Colors.white : AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _handsFreeMode ? 'Hands-Free ON' : 'Manual',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _handsFreeMode ? Colors.white : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: _turns.length + (_isThinking ? 1 : 0),
            itemBuilder: (ctx, i) {
              if (i == _turns.length) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('Examiner is preparing a cross-question...'),
                    ],
                  ),
                );
              }
              final t = _turns[i];
              final isStudent = t['role'] == 'student';
              return Align(
                alignment: isStudent ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  constraints: const BoxConstraints(maxWidth: 310),
                  decoration: BoxDecoration(
                    color: isStudent ? AppColors.primaryAction : AppColors.paperCard,
                    borderRadius: BorderRadius.circular(18),
                    border: isStudent ? null : Border.all(color: AppColors.cardBorder),
                    boxShadow: isStudent ? null : AppColors.cardShadow,
                  ),
                  child: MathText(
                    t['text'] ?? '',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: isStudent ? Colors.white : AppColors.textDark,
                      height: 1.4,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Waveform & Hands-Free Voice/Text Controls
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            border: Border(top: BorderSide(color: AppColors.cardBorder)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isListening || _isSpeaking)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: WaveformVisualizer(
                          isPlaying: true,
                          barCount: 10,
                          height: 18,
                          color: statusColor,
                        ),
                      ),
                    Flexible(
                      child: Text(
                        statusLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: _toggleMic,
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: _isListening
                          ? AppColors.errorAction
                          : (_isSpeaking ? AppColors.marigoldDeep : AppColors.primaryAction),
                      child: Icon(
                        _isListening
                            ? Icons.graphic_eq_rounded
                            : (_isSpeaking ? Icons.volume_up_rounded : Icons.mic_rounded),
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: _isListening
                            ? 'Listening... pause to send automatically'
                            : 'Speak freely or type here...',
                        filled: true,
                        fillColor: AppColors.inputBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: _submitStudentTurn,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    style: IconButton.styleFrom(backgroundColor: AppColors.lavenderTint),
                    icon: Icon(Icons.send_rounded, color: AppColors.primaryText),
                    onPressed: () => _submitStudentTurn(_inputController.text),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatarActionButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.14)),
            ),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
