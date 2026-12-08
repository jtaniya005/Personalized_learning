import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../config/api_config.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/mock_data.dart';
import '../services/voice_assistant_service.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import '../services/web_audio_helper.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/waveform_visualizer.dart';
import '../widgets/math_text.dart';
import '../widgets/talking_avatar_stage.dart';
import '../widgets/three_d_icons.dart';

class AiChatScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final String? initialPrompt;
  final bool startInVoiceMode;

  const AiChatScreen({
    super.key,
    this.studentClass = 10,
    this.studentName = 'Amit',
    this.initialPrompt,
    this.startInVoiceMode = false,
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final VoiceAssistantService _voiceService = VoiceAssistantService();
  final SpeechToText _speech = SpeechToText();
  StreamSubscription<bool>? _speakingSub;
  StreamSubscription<double>? _amplitudeSub;
  Timer? _silenceTimer;

  bool _isTyping = false;
  bool _isConnecting = false;
  bool _isRecording = false;
  bool _isSpeaking = false;
  bool _handsFreeActive = false;
  bool _usingLiveWs = false;
  String _liveUserBuffer = '';
  String _liveAiBuffer = '';
  String _liveStatusHint = '';
  String _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
  bool _showVoiceTranscript = false; // Default during Voice Live: Talking Avatar only
  bool _speechReady = false;
  bool _usingSttMode = false;
  String _liveSpeechText = '';
  int _listenSessionId = 0;
  int _submittedSessionId = -1;
  String _lastSubmittedText = '';
  DateTime? _lastSubmittedAt;
  bool _audioSpeechDetected = false;
  DateTime? _lastAudioSpeechAt;
  late String _studentName = widget.studentName;

  final List<ChatMessage> _messages = [];

  List<Map<String, dynamic>> _quickPrompts() => [
    {
      'title': 'Explain a concept',
      'subtitle': 'Simple real-life examples',
      'icon': Icons.menu_book_rounded,
      'color': AppColors.primaryText,
      'prompt':
          'Can you explain the key concept in simple words with a real-life example?',
    },
    {
      'title': 'Solve a doubt',
      'subtitle': 'Step-by-step solution',
      'icon': Icons.lightbulb_outline_rounded,
      'color': AppColors.primaryText,
      'prompt':
          'I have a doubt in my chapter, can you solve it step-by-step?',
    },
    {
      'title': 'Create study plan',
      'subtitle': 'Daily revision timetable',
      'icon': Icons.calendar_month_rounded,
      'color': AppColors.primaryText,
      'prompt':
          'Create a high-impact daily revision study timetable for my upcoming board exams.',
    },
    {
      'title': 'Career Guidance',
      'subtitle': 'Streams, exams & colleges',
      'icon': Icons.explore_rounded,
      'color': AppColors.primaryText,
      'prompt':
          'Class ${widget.studentClass} ke baad mere liye kaunse best career options aur entrance exams hain?',
    },
  ];

  bool get _isPureVoiceMode => widget.startInVoiceMode;

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _initVoice();
    if (!_isPureVoiceMode) {
      _injectInitialMessage();
      _loadChatHistory();
    }
    final prompt = widget.initialPrompt?.trim();
    if (prompt != null && prompt.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendMessage(prompt);
      });
    } else if (_isPureVoiceMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startHandsFreeListening();
      });
    }
  }

  static const String _kSavedSessionsKey = 'ai_chat_saved_sessions_v1';

  Future<List<Map<String, dynamic>>> _readSavedSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSavedSessionsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _writeSavedSessions(List<Map<String, dynamic>> sessions) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSavedSessionsKey, jsonEncode(sessions));
    } catch (_) {}
  }

  Future<void> _archiveCurrentSessionIfNeeded() async {
    final hasUserTurn = _messages.any((m) => m.isUser);
    if (!hasUserTurn) return;

    final firstUserMsg = _messages.firstWhere((m) => m.isUser);
    final title = firstUserMsg.text.trim().isEmpty
        ? 'Study Session'
        : firstUserMsg.text.trim();
    final serializedMessages = _messages
        .map((m) => {
              'text': m.text,
              'isUser': m.isUser,
              'isVoice': m.isVoice,
              'hasImage': m.hasImage,
              'timestamp': m.timestamp.toIso8601String(),
            })
        .toList();

    final sessions = await _readSavedSessions();
    sessions.removeWhere((s) => s['id'] == _currentSessionId);
    sessions.insert(0, {
      'id': _currentSessionId,
      'title': title,
      'updatedAt': DateTime.now().toIso8601String(),
      'messages': serializedMessages,
    });
    if (sessions.length > 25) {
      sessions.removeRange(25, sessions.length);
    }
    await _writeSavedSessions(sessions);
  }

  Future<void> _startNewChat() async {
    if (_isRecording || _isSpeaking || _handsFreeActive) {
      await _stopHandsFreeMode();
    }
    await _archiveCurrentSessionIfNeeded();
    if (!mounted) return;
    setState(() {
      _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
      _messages.clear();
      _controller.clear();
      _isTyping = false;
      _isConnecting = false;
      _liveStatusHint = '';
      _injectInitialMessage();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Started a new conversation',
          style: GoogleFonts.inter(color: Colors.white),
        ),
        backgroundColor: AppColors.primaryAction,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _openChatHistorySheet() async {
    await _archiveCurrentSessionIfNeeded();
    final results = await Future.wait([
      _readSavedSessions(),
      LearningApiService.getChatHistory(limit: 40),
    ]);
    if (!mounted) return;

    final localSessions = results[0];
    final serverTurns = results[1];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return DraggableScrollableSheet(
            initialChildSize: 0.68,
            minChildSize: 0.42,
            maxChildSize: 0.90,
            expand: false,
            builder: (_, scrollCtrl) => Container(
              decoration: BoxDecoration(
                color: AppColors.paperCard,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: AppColors.rule)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.dotInactive,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                    child: Row(
                      children: [
                        ThreeDIconBadge(
                          icon: Icons.history_rounded,
                          baseColor: AppColors.primaryAction,
                          size: 38,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chat History',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                              Text(
                                'Resume past sessions or start fresh',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            _startNewChat();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.add_comment_rounded,
                                  size: 15,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'New Chat',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: AppColors.rule),
                  Expanded(
                    child: (localSessions.isEmpty && serverTurns.isEmpty)
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ThreeDIconBadge.chat(size: 56),
                                  const SizedBox(height: 14),
                                  Text(
                                    'No past chats yet',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Ask your AI Mentor any doubt or career question and your sessions will appear here.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                            children: [
                              if (localSessions.isNotEmpty) ...[
                                Text(
                                  'SAVED SESSIONS',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...localSessions.map((session) {
                                  final msgs = (session['messages'] as List?) ?? [];
                                  final userCount = msgs
                                      .where((m) => m is Map && m['isUser'] == true)
                                      .length;
                                  final isCurrent = session['id'] == _currentSessionId;
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? AppColors.lavenderTint.withOpacity(0.55)
                                          : AppColors.paper,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isCurrent
                                            ? AppColors.primaryAction
                                            : AppColors.rule,
                                      ),
                                    ),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 4,
                                      ),
                                      leading: ThreeDIconBadge.chat(size: 38),
                                      title: Text(
                                        (session['title'] ?? 'Study Session').toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textDark,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '$userCount ${userCount == 1 ? 'question' : 'questions'}${isCurrent ? ' • Active' : ''}',
                                        style: GoogleFonts.inter(
                                          fontSize: 11.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                          color: AppColors.textSubtle,
                                        ),
                                        onPressed: () async {
                                          localSessions.removeWhere(
                                              (s) => s['id'] == session['id']);
                                          await _writeSavedSessions(localSessions);
                                          setSheetState(() {});
                                        },
                                      ),
                                      onTap: () {
                                        final loaded = msgs
                                            .whereType<Map>()
                                            .map((m) => ChatMessage(
                                                  (m['text'] ?? '').toString(),
                                                  m['isUser'] == true,
                                                  isVoice: m['isVoice'] == true,
                                                  hasImage: m['hasImage'] == true,
                                                  timestamp: DateTime.tryParse(
                                                          (m['timestamp'] ?? '')
                                                              .toString()) ??
                                                      DateTime.now(),
                                                ))
                                            .toList();
                                        if (loaded.isNotEmpty) {
                                          setState(() {
                                            _currentSessionId =
                                                session['id'].toString();
                                            _messages
                                              ..clear()
                                              ..addAll(loaded);
                                          });
                                          _scrollToBottom();
                                        }
                                        Navigator.of(sheetCtx).pop();
                                      },
                                    ),
                                  );
                                }),
                              ],
                              if (serverTurns.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  'RECENT Q&A MEMORY',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...serverTurns.reversed.take(15).map((item) {
                                  final q = (item['query'] ?? '').toString().trim();
                                  final r = (item['response'] ?? '').toString().trim();
                                  if (q.isEmpty) return const SizedBox.shrink();
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: AppColors.paper,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: AppColors.rule),
                                    ),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 2,
                                      ),
                                      leading: Icon(
                                        Icons.question_answer_rounded,
                                        color: AppColors.primaryText,
                                        size: 20,
                                      ),
                                      title: Text(
                                        q,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textDark,
                                        ),
                                      ),
                                      subtitle: r.isNotEmpty
                                          ? Text(
                                              r,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 11.5,
                                                color: AppColors.textMuted,
                                              ),
                                            )
                                          : null,
                                      onTap: () {
                                        setState(() {
                                          _currentSessionId = DateTime.now()
                                              .millisecondsSinceEpoch
                                              .toString();
                                          _messages.clear();
                                          _injectInitialMessage();
                                          _messages.add(ChatMessage(q, true));
                                          if (r.isNotEmpty) {
                                            _messages.add(ChatMessage(r, false));
                                          }
                                        });
                                        _scrollToBottom();
                                        Navigator.of(sheetCtx).pop();
                                      },
                                    ),
                                  );
                                }),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _loadChatHistory() async {
    final hist = await LearningApiService.getChatHistory(limit: 25);
    if (!mounted || hist.isEmpty) return;
    setState(() {
      for (final item in hist) {
        final q = (item['query'] ?? '').toString().trim();
        final r = (item['response'] ?? '').toString().trim();
        if (q.isNotEmpty) _messages.add(ChatMessage(q, true));
        if (r.isNotEmpty) _messages.add(ChatMessage(r, false));
      }
    });
    _scrollToBottom();
  }

  Future<void> _snapADoubt() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.paperCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.camera_alt_rounded, color: AppColors.primaryAction),
              title: const Text('Take Photo (Camera)'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_rounded, color: AppColors.lavender),
              title: const Text('Pick from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 85);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final customPrompt = _controller.text.trim().isNotEmpty
        ? _controller.text.trim()
        : 'Please solve this question step-by-step and explain clearly.';

    setState(() {
      _messages.add(ChatMessage('[Photo Doubt] $customPrompt', true, hasImage: true));
      _controller.clear();
      _isTyping = true;
    });
    _scrollToBottom();

    final res = await LearningApiService.solveImageDoubt(
      imageBytes: bytes,
      fileName: picked.name,
      question: customPrompt,
      language: languageNotifier.value,
    );

    if (!mounted) return;
    setState(() {
      _isTyping = false;
      _messages.add(
        ChatMessage(
          (res?['response'] ??
                  'Could not process the image right now. Make sure the backend server is running and try again!')
              .toString(),
          false,
          audioBase64: res?['audio_base64']?.toString(),
          ttsProvider: res?['tts_provider']?.toString(),
        ),
      );
    });
    _scrollToBottom();
  }

  void _loadUserName() {
    final user = AuthService.currentUser;
    if (user != null && user['name'] != null) {
      final n = user['name'].toString().trim();
      if (n.isNotEmpty) {
        _studentName = n.split(' ').first;
      }
    }
  }

  void _injectInitialMessage() {
    _messages.add(
      ChatMessage(
        "Hi $_studentName, ask me any doubt or pick a quick topic below to get started.",
        false,
      ),
    );
  }

  Future<void> _initVoice() async {
    await _voiceService.init();
    if (!mounted) return;
    _speakingSub = _voiceService.speakingStream.listen((speaking) {
      if (!mounted) return;
      final wasSpeaking = _isSpeaking;
      setState(() {
        _isSpeaking = speaking;
      });
      // Human-like continuous turn-taking: once AI finishes speaking,
      // automatically reopen the mic if Hands-Free Voice mode is ON.
      if (wasSpeaking && !speaking && _handsFreeActive && !_isTyping && !_isRecording) {
        Future.delayed(const Duration(milliseconds: 450), () {
          if (mounted && _handsFreeActive && !_isTyping && !_isRecording && !_isSpeaking) {
            _startHandsFreeListening();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _archiveCurrentSessionIfNeeded();
    _silenceTimer?.cancel();
    _amplitudeSub?.cancel();
    _speakingSub?.cancel();
    if (_usingLiveWs && kIsWeb) {
      stopLiveVoiceSession();
    }
    _speech.stop();
    _voiceService.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _looksLikeKnowledgeLookup(String text) {
    final q = text.toLowerCase();
    const kws = [
      'career', 'college', 'iit', 'nit', 'aiims', 'jee', 'neet', 'cuet', 'clat',
      'nda', 'upsc', 'ca ', 'btech', 'b.tech', 'mbbs', 'stream', 'pcm', 'pcb',
      'commerce', 'arts', 'admission', 'scope', 'salary', 'course', 'syllabus',
      'chapter', 'exam', 'university', 'after 10', 'after 12', 'kya banu',
    ];
    return kws.any(q.contains);
  }

  void _sendMessage(String text, {bool fromVoice = false}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isTyping) return;

    if (_usingLiveWs && kIsWeb && _handsFreeActive) {
      setState(() {
        _messages.add(ChatMessage(trimmed, true, isVoice: fromVoice));
        _controller.clear();
      });
      _scrollToBottom();
      sendLiveTextPrompt(trimmed);
      return;
    }

    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
      if (!mounted) return;
    }

    final isLookup = _looksLikeKnowledgeLookup(trimmed);
    final hint = isLookup
        ? (languageNotifier.value == 'hi'
            ? 'आपके लिए सटीक जानकारी तैयार की जा रही है...'
            : 'Gathering verified mentor insights...')
        : '';

    setState(() {
      _messages.add(ChatMessage(trimmed, true, isVoice: fromVoice));
      _controller.clear();
      _isTyping = true;
      _liveStatusHint = hint;
    });
    _scrollToBottom();

    // In mobile / non-WS voice mode, speak reassuring filler immediately while fetching
    if (isLookup && (fromVoice || _handsFreeActive)) {
      _voiceService.speakText(
        hint,
        language: languageNotifier.value == 'hi' ? 'hi' : 'hinglish',
      );
    }

    try {
      final response = await _voiceService.sendTextMessage(
        trimmed,
        channel: (fromVoice || _handsFreeActive) ? 'voice' : 'chat',
      );
      if (!mounted) return;

      final botMessage = ChatMessage(
        response.reply,
        false,
        audioBase64: response.audioBase64,
        ttsProvider: response.ttsProvider,
        careerGrounded: response.careerGrounded,
      );

      setState(() {
        _isTyping = false;
        _liveStatusHint = '';
        _messages.add(botMessage);
      });
      _scrollToBottom();

      // Always speak reply aloud in voice mode (Edge-TTS or local TTS fallback)
      if (fromVoice ||
          _handsFreeActive ||
          (response.audioBase64 != null && response.audioBase64!.isNotEmpty)) {
        await _voiceService.stopSpeaking();
        await _voiceService.playVoiceResponse(response);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _liveStatusHint = '';
        _messages.add(
          ChatMessage(
            "I've noted your question (\"$trimmed\"), $_studentName. Make sure the backend server is running for live tutor replies.",
            false,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  Future<void> _stopHandsFreeMode() async {
    _silenceTimer?.cancel();
    _amplitudeSub?.cancel();
    if (_usingLiveWs && kIsWeb) {
      stopLiveVoiceSession();
      _usingLiveWs = false;
    }
    if (_speech.isListening) {
      await _speech.stop();
    }
    if (_voiceService.isRecording) {
      await _voiceService.cancelRecording();
    }
    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
    }
    if (mounted) {
      setState(() {
        _handsFreeActive = false;
        _showVoiceTranscript = false;
        _isRecording = false;
        _isSpeaking = false;
        _isTyping = false;
        _isConnecting = false;
        _liveSpeechText = '';
        _liveUserBuffer = '';
        _liveAiBuffer = '';
        _liveStatusHint = '';
      });
    }
  }

  Future<void> _startWebLiveVoiceSession() async {
    final user = AuthService.currentUser;
    final token = await AuthService.getAccessToken();
    final lang = languageNotifier.value == 'hi' ? 'hi' : 'hinglish';
    final name = (user?['name'] ?? _studentName).toString();
    final userId = user?['id']?.toString();
    final cls = (user?['student_class'] as num?)?.toInt() ?? widget.studentClass;
    final board = user?['board']?.toString();
    final school = user?['school']?.toString();
    final stream = user?['stream']?.toString();
    final subjectsList = ((user?['subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final subjectsCsv = subjectsList.join(',');

    if (!mounted) return;
    _liveUserBuffer = '';
    _liveAiBuffer = '';
    setState(() {
      _handsFreeActive = true;
      _usingLiveWs = true;
      _isConnecting = true;
      _isTyping = false;
      _isRecording = false;
      _isSpeaking = false;
    });

    startLiveVoiceSession(
      language: lang,
      voice: 'Puck',
      name: name,
      userId: userId,
      token: token,
      studentClass: cls,
      board: board,
      school: school,
      stream: stream,
      subjects: subjectsCsv.isNotEmpty ? subjectsCsv : null,
      mode: 'mentor',
      baseUrl: ApiConfig.baseUrl,
      onStateChange: (stateStr) {
        if (!mounted || !_usingLiveWs) return;
        setState(() {
          if (stateStr == 'speaking') {
            _isSpeaking = true;
            _isRecording = false;
            _isTyping = false;
            _isConnecting = false;
          } else if (stateStr == 'listening') {
            _isSpeaking = false;
            _isRecording = true;
            _isTyping = false;
            _isConnecting = false;
          } else if (stateStr == 'connecting') {
            _isConnecting = true;
            _isTyping = false;
            _isRecording = false;
            _isSpeaking = false;
          } else if (stateStr == 'idle') {
            _isSpeaking = false;
            _isRecording = false;
            _isTyping = false;
            _isConnecting = false;
          }
        });
      },
      onUserTranscript: (chunk) {
        if (!mounted || !_usingLiveWs) return;
        _liveUserBuffer += chunk;
      },
      onTranscript: (chunk) {
        if (!mounted || !_usingLiveWs) return;
        _liveAiBuffer += chunk;
      },
      onTurnComplete: () {
        if (!mounted || !_usingLiveWs) return;
        final userSaid = _liveUserBuffer.trim();
        final aiSaid = _liveAiBuffer.trim();
        _liveUserBuffer = '';
        _liveAiBuffer = '';
        if (userSaid.isNotEmpty || aiSaid.isNotEmpty || _liveStatusHint.isNotEmpty) {
          setState(() {
            _liveStatusHint = '';
            if (userSaid.isNotEmpty) {
              _messages.add(ChatMessage(userSaid, true, isVoice: true));
            }
            if (aiSaid.isNotEmpty) {
              _messages.add(ChatMessage(aiSaid, false));
            }
          });
          _scrollToBottom();
        }
      },
      onStatusHint: (hint) {
        if (!mounted || !_usingLiveWs) return;
        setState(() => _liveStatusHint = hint.trim());
      },
      onAudioLevel: (_) {},
      onError: (err) {
        debugPrint('[AiChat] Gemini Live WS failed ($err); switching to STT + LangGraph voice fallback.');
        if (!mounted || !_usingLiveWs) return;
        stopLiveVoiceSession();
        _usingLiveWs = false;
        setState(() {
          _isTyping = false;
          _isConnecting = false;
          _isRecording = false;
          _isSpeaking = false;
        });
        _startSttOrRecordHandsFree();
      },
      onDetailsUpdated: (_) {},
    );
  }

  Future<void> _startHandsFreeListening() async {
    if (!mounted || _isRecording || _isTyping) return;
    if (_isSpeaking) {
      if (_usingLiveWs && kIsWeb) {
        interruptLiveVoiceSession();
      } else {
        await _voiceService.stopSpeaking();
      }
    }

    // Primary on Web: True real-time Gemini Live Native Audio WebSocket (/ws/live)
    if (kIsWeb && !_usingLiveWs) {
      await _startWebLiveVoiceSession();
      return;
    }

    await _startSttOrRecordHandsFree();
  }

  Future<void> _startSttOrRecordHandsFree() async {
    if (!mounted || _isRecording || _isTyping) return;

    _silenceTimer?.cancel();
    _amplitudeSub?.cancel();
    _liveSpeechText = '';
    _controller.clear();

    // 1. Try real-time SpeechToText first (instant live transcript + silence auto-send)
    if (!_speechReady) {
      try {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if ((status == 'done' || status == 'notListening') && _isRecording && _usingSttMode) {
              _autoSubmitSttSpeech(_listenSessionId);
            }
          },
          onError: (_) {
            if (!mounted) return;
            if (_isRecording && _usingSttMode) {
              _autoSubmitSttSpeech(_listenSessionId);
            }
          },
        );
      } catch (_) {
        _speechReady = false;
      }
    }

    if (_speechReady) {
      _usingSttMode = true;
      final currentSession = ++_listenSessionId;
      setState(() {
        _handsFreeActive = true;
        _isRecording = true;
      });
      await _speech.listen(
        localeId: 'hi_IN',
        pauseFor: const Duration(milliseconds: 1800),
        listenFor: const Duration(seconds: 45),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (res) {
          if (!mounted ||
              currentSession != _listenSessionId ||
              _submittedSessionId == currentSession ||
              !_isRecording ||
              _isTyping ||
              _isSpeaking ||
              !_usingSttMode) {
            return;
          }
          final words = res.recognizedWords.trim();
          if (words.isNotEmpty) {
            _liveSpeechText = words;
            if (_showVoiceTranscript) {
              setState(() => _controller.text = words);
            } else {
              _controller.text = words;
            }
            _silenceTimer?.cancel();
            if (res.finalResult) {
              _autoSubmitSttSpeech(currentSession);
            } else {
              // Auto-send after 1.5s natural silence — no send button needed!
              _silenceTimer = Timer(const Duration(milliseconds: 1500), () {
                if (mounted && currentSession == _listenSessionId && _isRecording && _usingSttMode) {
                  _autoSubmitSttSpeech(currentSession);
                }
              });
            }
          }
        },
      );
      return;
    }

    // 2. Fallback: Audio recording with Amplitude-based Voice Activity Detection (VAD)
    _usingSttMode = false;
    final started = await _voiceService.startRecording();
    if (!mounted) return;
    if (!started) {
      setState(() => _handsFreeActive = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Microphone permission is required for voice chat.'),
        ),
      );
      return;
    }

    _audioSpeechDetected = false;
    _lastAudioSpeechAt = null;
    setState(() {
      _handsFreeActive = true;
      _isRecording = true;
    });

    _amplitudeSub = _voiceService.amplitudeStream.listen((amp) {
      if (!mounted || !_isRecording || _usingSttMode) return;
      final now = DateTime.now();
      if (amp > 0.22) {
        _audioSpeechDetected = true;
        _lastAudioSpeechAt = now;
      } else if (_audioSpeechDetected &&
          _lastAudioSpeechAt != null &&
          now.difference(_lastAudioSpeechAt!) >= const Duration(milliseconds: 1500)) {
        // User stopped speaking for 1.5s -> auto-stop & send to AI!
        _finishAudioRecordingAndSend();
      }
    });
  }

  Future<void> _autoSubmitSttSpeech(int sessionId) async {
    // Hard single-fire lock per listening session so a question NEVER repeats!
    if (sessionId != _listenSessionId || _submittedSessionId == sessionId) {
      return;
    }
    _submittedSessionId = sessionId;
    _silenceTimer?.cancel();

    final captured = (_liveSpeechText.isNotEmpty ? _liveSpeechText : _controller.text).trim();
    _liveSpeechText = '';
    _controller.clear();

    if (mounted) {
      setState(() => _isRecording = false);
    }
    if (_speech.isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
    }

    if (captured.isEmpty || _isTyping) return;

    final now = DateTime.now();
    if (_lastSubmittedText.toLowerCase() == captured.toLowerCase() &&
        _lastSubmittedAt != null &&
        now.difference(_lastSubmittedAt!) < const Duration(seconds: 4)) {
      return;
    }
    _lastSubmittedText = captured;
    _lastSubmittedAt = now;

    _sendMessage(captured, fromVoice: true);
  }

  Future<void> _finishAudioRecordingAndSend() async {
    _amplitudeSub?.cancel();
    if (!_isRecording) return;
    setState(() {
      _isRecording = false;
      _isTyping = true;
    });
    _scrollToBottom();
    try {
      final resp = await _voiceService.stopRecordingAndSend();
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        if (resp != null) {
          if (resp.question.isNotEmpty) {
            _messages.add(ChatMessage(resp.question, true, isVoice: true));
          }
          _messages.add(
            ChatMessage(
              resp.reply,
              false,
              audioBase64: resp.audioBase64,
              ttsProvider: resp.ttsProvider,
              careerGrounded: resp.careerGrounded,
            ),
          );
        }
      });
      _scrollToBottom();
      if (resp != null &&
          (resp.reply.isNotEmpty ||
              (resp.audioBase64 != null && resp.audioBase64!.isNotEmpty))) {
        await _voiceService.playVoiceResponse(resp);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isTyping = false;
          _handsFreeActive = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not process voice message. Please try again.'),
          ),
        );
      }
    }
  }

  void _toggleVoiceRecording() async {
    if (_isSpeaking && _handsFreeActive) {
      // Barge-in: interrupt Buddy while speaking and listen immediately
      if (_usingLiveWs && kIsWeb) {
        interruptLiveVoiceSession();
        setState(() {
          _isSpeaking = false;
          _isRecording = true;
        });
        return;
      }
      await _voiceService.stopSpeaking();
      await _startHandsFreeListening();
      return;
    }
    if (_handsFreeActive || _isRecording) {
      await _stopHandsFreeMode();
      return;
    }
    await _startHandsFreeListening();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final isStarterState = _messages.length <= 1;

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top Header ──
            Container(
              padding: const EdgeInsets.fromLTRB(8, 10, 14, 10),
              decoration: BoxDecoration(
                color: AppColors.paperCard,
                border: Border(bottom: BorderSide(color: AppColors.rule)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: AppColors.textDark),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 2),

                  // Gradient AI Buddy Avatar with online badge
                  Stack(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.lavenderTint,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderHighlight),
                        ),
                        child: const Center(
                          child: Robot3DMascot(size: 32),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: AppColors.lightGreen,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.paperCard,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, 'ai_buddy'),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        Text(
                          _isPureVoiceMode
                              ? '${tr(context, 'class_label')} ${(AuthService.currentUser?['student_class'] as num?)?.toInt() ?? widget.studentClass} · Live Voice'
                              : '${tr(context, 'class_label')} ${(AuthService.currentUser?['student_class'] as num?)?.toInt() ?? widget.studentClass} · ${tr(context, 'tutor_online')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Chat History, New Chat & Voice pill in Chat mode
                  if (!_isPureVoiceMode) ...[
                    Tooltip(
                      message: 'Chat History',
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          onTap: _openChatHistorySheet,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.lavenderTint,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderHighlight),
                            ),
                            child: Icon(
                              Icons.history_rounded,
                              color: AppColors.primaryText,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: 'New Chat',
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          onTap: _startNewChat,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.lavenderTint,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderHighlight),
                            ),
                            child: Icon(
                              Icons.add_comment_rounded,
                              color: AppColors.primaryText,
                              size: 17,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedScalePress(
                      child: GestureDetector(
                        onTap: _toggleVoiceRecording,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _isRecording
                                ? AppColors.errorAction
                                : (_handsFreeActive
                                    ? AppColors.primaryAction
                                    : AppColors.lavenderTint),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _isRecording
                                  ? AppColors.errorAction
                                  : (_handsFreeActive
                                      ? AppColors.primaryAction
                                      : AppColors.borderHighlight),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isRecording
                                    ? Icons.graphic_eq_rounded
                                    : (_isSpeaking
                                        ? Icons.volume_up_rounded
                                        : (_handsFreeActive
                                            ? Icons.stop_rounded
                                            : Icons.mic_rounded)),
                                color: (_isRecording || _handsFreeActive)
                                    ? Colors.white
                                    : AppColors.primaryText,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _isRecording
                                    ? tr(context, 'listening')
                                    : (_isSpeaking && _handsFreeActive
                                        ? 'Speaking...'
                                        : (_handsFreeActive
                                            ? 'Stop'
                                            : tr(context, 'voice'))),
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: (_isRecording || _handsFreeActive)
                                      ? Colors.white
                                      : AppColors.primaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // ── Pure Voice Mode ALWAYS stays on Talking Avatar (never flips to chat text) ──
            if (_isPureVoiceMode || (_handsFreeActive && !_showVoiceTranscript))
              Expanded(
                child: _buildVoiceAvatarView(),
              )
            else ...[
            // ── Messages & Clean Starter View ──
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                children: [
                  // Render messages cleanly
                  ..._messages.asMap().entries.map(
                        (entry) => _buildMessageBubble(entry.value, entry.key),
                      ),

                  // Show Quick Prompt Grid only before the conversation takes off
                  if (isStarterState) ...[
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      index: 1,
                      child: Text(
                        tr(context, 'try_asking'),
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FadeSlideIn(
                      index: 2,
                      child: GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.36,
                        children: _quickPrompts().map((p) {
                          final color = p['color'] as Color;
                          return AnimatedScalePress(
                            child: GestureDetector(
                              onTap: () => _sendMessage(p['prompt'] as String),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.paperCard,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.rule,
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.deepLavender
                                          .withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: AppColors.lavenderTint,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        p['icon'] as IconData,
                                        size: 17,
                                        color: color,
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p['title'] as String,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                        Text(
                                          p['subtitle'] as String,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 10.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],

                  if (_isTyping) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppColors.lavenderTint,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.school_rounded,
                            color: AppColors.primaryText,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.paperCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.rule),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _liveStatusHint.isNotEmpty
                                      ? _liveStatusHint
                                      : tr(context, 'buddy_thinking'),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primaryAction,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── Compact Active Voice Banner (only visible when recording/speaking) ──
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: (_isRecording || _isSpeaking)
                  ? Container(
                      key: const ValueKey('voice_banner'),
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _isRecording
                            ? AppColors.errorBg
                            : AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _isRecording
                              ? AppColors.errorText.withOpacity(0.45)
                              : AppColors.borderHighlight,
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildMiniWaveform(isActive: true),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _isRecording
                                  ? '${tr(context, 'listening')}...'
                                  : tr(context, 'ai_buddy'),
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              if (_isRecording) {
                                _toggleVoiceRecording();
                              } else {
                                _voiceService.stopSpeaking();
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.errorAction,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                tr(context, 'stop'),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            // ── Sleek Bottom Input Dock ──
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: AppColors.paperCard,
                border: Border(top: BorderSide(color: AppColors.rule)),
              ),
              child: Row(
                children: [
                  // Snap-a-Doubt Camera / Image Picker Button
                  AnimatedScalePress(
                    child: GestureDetector(
                      onTap: _snapADoubt,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.lavenderSurface,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.rule),
                        ),
                        child: Icon(
                          Icons.camera_alt_rounded,
                          color: AppColors.primaryText,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Message Input Field with Inline Mic
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.only(left: 14, right: 6),
                      decoration: BoxDecoration(
                        color: AppColors.inputBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.borderWarm),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              textInputAction: TextInputAction.send,
                              onSubmitted: _sendMessage,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppColors.textDark,
                              ),
                              decoration: InputDecoration(
                                filled: false,
                                hintText: tr(context, 'chat_input_hint'),
                                hintStyle: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  color: AppColors.textSubtle,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _toggleVoiceRecording,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _isRecording
                                    ? AppColors.errorAction
                                    : AppColors.lavenderTint,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isRecording
                                    ? Icons.stop_rounded
                                    : Icons.mic_rounded,
                                color: _isRecording
                                    ? Colors.white
                                    : AppColors.primaryText,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Solid Primary Send Button
                  AnimatedScalePress(
                    child: GestureDetector(
                      onTap: () => _sendMessage(_controller.text),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryAction.withOpacity(0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceAvatarView() {
    AvatarVoiceState state;
    String caption;
    if (_liveStatusHint.isNotEmpty) {
      state = AvatarVoiceState.thinking;
      caption = _liveStatusHint;
    } else if (_isConnecting) {
      state = AvatarVoiceState.thinking;
      caption = 'Connecting to your mentor...';
    } else if (_isRecording) {
      state = AvatarVoiceState.listening;
      caption = 'Listening · Speak naturally';
    } else if (_isTyping) {
      state = AvatarVoiceState.thinking;
      caption = 'Preparing your response...';
    } else if (_isSpeaking) {
      state = AvatarVoiceState.speaking;
      caption = 'Mentor is speaking · Tap avatar to interrupt';
    } else {
      state = AvatarVoiceState.idle;
      caption = 'Tap microphone to connect with your mentor';
    }

    return TalkingAvatarStage(
      voiceState: state,
      avatarName: 'AI Mentor',
      subtitle: 'Class ${widget.studentClass} • Live Mentor Session',
      statusText: caption,
      onAvatarOrMicTap: () {
        if (_usingLiveWs && kIsWeb) {
          if (_isSpeaking) {
            interruptLiveVoiceSession();
            setState(() {
              _isSpeaking = false;
              _isRecording = true;
            });
          }
          return;
        }
        if (_isSpeaking) {
          _voiceService.stopSpeaking().then((_) => _startHandsFreeListening());
        } else if (!_isRecording && !_isTyping) {
          _startHandsFreeListening();
        }
      },
      bottomControls: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Main Mic / Interrupt / Resume button (NO call-end icon, NO Show Text popup)
              GestureDetector(
                onTap: () {
                  if (_usingLiveWs && kIsWeb) {
                    if (_isSpeaking) {
                      interruptLiveVoiceSession();
                      setState(() {
                        _isSpeaking = false;
                        _isRecording = true;
                      });
                    } else if (!_handsFreeActive) {
                      _startHandsFreeListening();
                    }
                    return;
                  }
                  if (_isSpeaking) {
                    _voiceService.stopSpeaking().then((_) => _startHandsFreeListening());
                  } else if (_isRecording) {
                    if (_usingSttMode) {
                      _autoSubmitSttSpeech(_listenSessionId);
                    } else {
                      _finishAudioRecordingAndSend();
                    }
                  } else {
                    _startHandsFreeListening();
                  }
                },
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isRecording
                        ? const Color(0xFF22D3A6)
                        : (_isSpeaking ? const Color(0xFFF59E0B) : const Color(0xFF7B6EF6)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7B6EF6).withOpacity(0.45),
                        blurRadius: 22,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    _isRecording
                        ? Icons.graphic_eq_rounded
                        : (_isSpeaking ? Icons.pan_tool_alt_rounded : Icons.mic_rounded),
                    color: Colors.white,
                    size: 32,
                  ),
                ),
              ),
              if (_handsFreeActive || _isRecording || _isSpeaking) ...[
                const SizedBox(width: 24),
                GestureDetector(
                  onTap: _stopHandsFreeMode,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withOpacity(0.22)),
                        ),
                        child: const Icon(Icons.pause_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pause',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniWaveform({required bool isActive}) {
    return WaveformVisualizer(
      isPlaying: isActive,
      barCount: 7,
      height: 24,
      color: _isRecording ? AppColors.errorAction : AppColors.primaryText,
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, int index) {
    final isUser = msg.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.school_rounded,
                color: AppColors.primaryText,
                size: 15,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? AppColors.primaryAction : AppColors.paperCard,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isUser ? 18 : 6),
                  topRight: Radius.circular(isUser ? 6 : 18),
                  bottomLeft: const Radius.circular(18),
                  bottomRight: const Radius.circular(18),
                ),
                border: isUser ? null : Border.all(color: AppColors.rule),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.deepLavender.withOpacity(isUser ? 0.14 : 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (msg.hasImage) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ThreeDIconBadge.camera(size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Photo Doubt',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lavenderSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                  ],
                  if (msg.isVoice) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.mic_rounded,
                          size: 12,
                          color: AppColors.lavenderSoft,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          tr(context, 'voice'),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lavenderSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  isUser
                      ? Text(
                          msg.text,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: Colors.white,
                            height: 1.45,
                          ),
                        )
                      : _buildRichAiMessage(msg.text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Renders Markdown + LaTeX ($$...$$, \[...\], $...$, \(...\)) equations cleanly in AI replies.
  Widget _buildRichAiMessage(String text) {
    final blockMathRegex = RegExp(r'\$\$([\s\S]+?)\$\$|\\\[([\s\S]+?)\\\]');
    final inlineMathRegex = RegExp(r'\$([^\n$]+?)\$|\\\((.+?)\\\)');

    if (!blockMathRegex.hasMatch(text) && !inlineMathRegex.hasMatch(text)) {
      return MarkdownBody(
        data: text,
        selectable: true,
        styleSheet: MarkdownStyleSheet(
          p: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.45),
          strong: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
          listBullet: GoogleFonts.inter(fontSize: 14, color: AppColors.primaryAction),
          code: GoogleFonts.jetBrainsMono(fontSize: 12.5, backgroundColor: AppColors.lavenderTint),
        ),
      );
    }

    final widgets = <Widget>[];
    void addTextSegment(String seg) {
      final trimmed = seg.trim();
      if (trimmed.isEmpty) return;
      if (inlineMathRegex.hasMatch(trimmed)) {
        for (final line in trimmed.split('\n')) {
          if (line.trim().isEmpty) continue;
          if (inlineMathRegex.hasMatch(line)) {
            widgets.add(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: MathText(
                  line.replaceAll('**', ''),
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.5),
                ),
              ),
            );
          } else {
            widgets.add(
              MarkdownBody(
                data: line,
                styleSheet: MarkdownStyleSheet(
                  p: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.45),
                  strong: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
                ),
              ),
            );
          }
        }
      } else {
        widgets.add(
          MarkdownBody(
            data: trimmed,
            styleSheet: MarkdownStyleSheet(
              p: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.45),
              strong: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
            ),
          ),
        );
      }
    }

    int lastEnd = 0;
    for (final m in blockMathRegex.allMatches(text)) {
      if (m.start > lastEnd) {
        addTextSegment(text.substring(lastEnd, m.start));
      }
      final tex = (m.group(1) ?? m.group(2) ?? '').trim();
      if (tex.isNotEmpty) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Math.tex(
                MathText.toTex(tex),
                mathStyle: MathStyle.display,
                textStyle: TextStyle(fontSize: 15.5, color: AppColors.textDark),
                onErrorFallback: (_) => Text(
                  MathText.toPrettyUnicode(tex),
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
                ),
              ),
            ),
          ),
        );
      }
      lastEnd = m.end;
    }
    if (lastEnd < text.length) {
      addTextSegment(text.substring(lastEnd));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }
}
