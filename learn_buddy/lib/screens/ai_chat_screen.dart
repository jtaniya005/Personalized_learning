import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/mock_data.dart';
import '../services/voice_assistant_service.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/waveform_visualizer.dart';

class AiChatScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final String? initialPrompt;

  const AiChatScreen({
    super.key,
    this.studentClass = 10,
    this.studentName = 'Amit',
    this.initialPrompt,
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final VoiceAssistantService _voiceService = VoiceAssistantService();
  StreamSubscription<bool>? _speakingSub;

  bool _isTyping = false;
  bool _isRecording = false;
  bool _isSpeaking = false;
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
      'title': 'Quick Quiz',
      'subtitle': '3 MCQs to test yourself',
      'icon': Icons.bolt_rounded,
      'color': AppColors.primaryText,
      'prompt':
          'Ask me 3 quick multiple-choice questions on Class ${widget.studentClass} syllabus to test my preparation.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _initVoice();
    _injectInitialMessage();
<<<<<<< HEAD
    _loadChatHistory();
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
      _messages.add(ChatMessage('📷 [Photo Doubt] $customPrompt', true, hasImage: true));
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
=======
    final prompt = widget.initialPrompt?.trim();
    if (prompt != null && prompt.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendMessage(prompt);
      });
    }
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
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
      if (mounted) {
        setState(() {
          _isSpeaking = speaking;
        });
      }
    });
  }

  @override
  void dispose() {
    _speakingSub?.cancel();
    _voiceService.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isTyping) return;

    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
      if (!mounted) return;
    }

    setState(() {
      _messages.add(ChatMessage(trimmed, true));
      _controller.clear();
      _isTyping = true;
    });
    _scrollToBottom();

    try {
      final response = await _voiceService.sendTextMessage(trimmed);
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
        _messages.add(botMessage);
      });
      _scrollToBottom();

      if (response.audioBase64 != null && response.audioBase64!.isNotEmpty) {
        await _voiceService.playVoiceResponse(response);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTyping = false;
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

  void _toggleVoiceRecording() async {
    if (_isRecording) {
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
          setState(() => _isTyping = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not process voice message. Please try again.'),
            ),
          );
        }
      }
    } else {
      final started = await _voiceService.startRecording();
      if (!mounted) return;
      if (started) {
        setState(() => _isRecording = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Microphone permission is required for voice chat.'),
          ),
        );
      }
    }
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
                        child: Center(
                          child: Icon(
                            Icons.school_rounded,
                            color: AppColors.primaryText,
                            size: 20,
                          ),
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
                          '${tr(context, 'class_label')} ${widget.studentClass} · ${tr(context, 'tutor_online')}',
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

                  // Voice Toggle Pill
                  AnimatedScalePress(
                    child: GestureDetector(
                      onTap: _toggleVoiceRecording,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: _isRecording
                              ? AppColors.errorAction
                              : AppColors.lavenderTint,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _isRecording
                                ? AppColors.errorAction
                                : AppColors.borderHighlight,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isRecording
                                  ? Icons.stop_rounded
                                  : Icons.graphic_eq_rounded,
                              color: _isRecording
                                  ? Colors.white
                                  : AppColors.primaryText,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _isRecording
                                  ? tr(context, 'listening')
                                  : tr(context, 'voice'),
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _isRecording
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
              ),
            ),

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
                              Text(
                                tr(context, 'buddy_thinking'),
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  color: AppColors.textMuted,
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
<<<<<<< HEAD
                          Icons.camera_alt_rounded,
                          color: AppColors.primaryAction,
=======
                          Icons.checklist_rounded,
                          color: AppColors.primaryText,
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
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

  /// Renders Markdown + LaTeX ($...$ and $$...$$) equations cleanly in AI replies.
  Widget _buildRichAiMessage(String text) {
    final mathRegex = RegExp(r'\$\$([\s\S]+?)\$\$|\$([^\n$]+?)\$');
    if (!mathRegex.hasMatch(text)) {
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
    int lastEnd = 0;
    for (final m in mathRegex.allMatches(text)) {
      if (m.start > lastEnd) {
        final seg = text.substring(lastEnd, m.start).trim();
        if (seg.isNotEmpty) {
          widgets.add(
            MarkdownBody(
              data: seg,
              styleSheet: MarkdownStyleSheet(
                p: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.45),
                strong: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
              ),
            ),
          );
        }
      }
      final blockTex = m.group(1);
      final inlineTex = m.group(2);
      final tex = (blockTex ?? inlineTex ?? '').trim();
      if (tex.isNotEmpty) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Math.tex(
                tex,
                mathStyle: blockTex != null ? MathStyle.display : MathStyle.text,
                textStyle: TextStyle(fontSize: blockTex != null ? 15.5 : 14, color: AppColors.textDark),
                onErrorFallback: (_) => Text(tex, style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
              ),
            ),
          ),
        );
      }
      lastEnd = m.end;
    }
    if (lastEnd < text.length) {
      final tail = text.substring(lastEnd).trim();
      if (tail.isNotEmpty) {
        widgets.add(
          MarkdownBody(
            data: tail,
            styleSheet: MarkdownStyleSheet(
              p: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark, height: 1.45),
              strong: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
            ),
          ),
        );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }
}
