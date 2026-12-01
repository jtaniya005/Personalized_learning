import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/mock_data.dart';
import '../services/voice_assistant_service.dart';
import '../services/auth_service.dart';

class AiChatScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;

  const AiChatScreen({
    super.key,
    this.studentClass = 10,
    this.studentName = 'Amit',
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final VoiceAssistantService _voiceService = VoiceAssistantService();

  bool _isTyping = false;
  bool _isRecording = false;
  bool _isSpeaking = false;
  late String _studentName = widget.studentName;

  final List<ChatMessage> _messages = [];

  final List<Map<String, dynamic>> _quickPrompts = [
    {
      'title': 'Explain a concept',
      'icon': Icons.menu_book_rounded,
      'color': const Color(0xFF7B62B1),
      'prompt': 'Can you explain the key concept in simple words with a real-life example?',
    },
    {
      'title': 'Solve a doubt',
      'icon': Icons.help_outline_rounded,
      'color': const Color(0xFFF0C38E),
      'prompt': 'I have a doubt in my chapter, can you solve it step-by-step?',
    },
    {
      'title': 'Create a study plan',
      'icon': Icons.calendar_month_outlined,
      'color': const Color(0xFF483F72),
      'prompt': 'Create a high-impact daily revision study timetable for my upcoming board exams.',
    },
    {
      'title': 'Quiz me',
      'icon': Icons.bolt_rounded,
      'color': const Color(0xFFE07A5F),
      'prompt': 'Ask me 3 quick multiple-choice questions on Class 10/12 syllabus to test my preparation.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _initVoice();
    _injectInitialMessage();
  }

  void _loadUserName() {
    final user = AuthService.currentUser;
    if (user != null && user['name'] != null) {
      final n = user['name'].toString().trim();
      if (n.isNotEmpty) {
        setState(() => _studentName = n.split(' ').first);
      }
    }
  }

  void _injectInitialMessage() {
    _messages.add(
      ChatMessage(
        "Hi $_studentName! 👋\nI'm your AI Buddy. Ask me anything about concepts, doubts, study plan or exam preparation.",
        false,
      ),
    );
  }

  Future<void> _initVoice() async {
    await _voiceService.init();
    _voiceService.speakingStream.listen((speaking) {
      if (mounted) {
        setState(() {
          _isSpeaking = speaking;
        });
      }
    });
  }

  @override
  void dispose() {
    _voiceService.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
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

      // Play neural speech audio if available
      if (response.audioBase64 != null && response.audioBase64!.isNotEmpty) {
        await _voiceService.playVoiceResponse(response);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add(
          ChatMessage(
            "Arre waah $_studentName! Maine aapka question (\"$trimmed\") note kar liya hai.\n\nTips: Board exam me scoring badhane ke liye formulas aur derivation steps regular revise karein! 🚀",
            false,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  void _toggleVoiceRecording() async {
    if (_isRecording) {
      setState(() => _isRecording = false);
      final resp = await _voiceService.stopRecordingAndSend();
      if (resp != null && mounted) {
        if (resp.question.isNotEmpty) {
          _messages.add(ChatMessage(resp.question, true, isVoice: true));
        }
        _messages.add(
          ChatMessage(
            resp.reply,
            false,
            audioBase64: resp.audioBase64,
            ttsProvider: resp.ttsProvider,
          ),
        );
        setState(() {});
        _scrollToBottom();
      }
    } else {
      final started = await _voiceService.startRecording();
      if (started && mounted) {
        setState(() => _isRecording = true);
      }
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: SafeArea(
        child: Column(
          children: [
            // ── Top Header ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2D2342)),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 4),

                  // Robot Avatar with green online dot
                  Stack(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEDE7F6),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(Icons.smart_toy_rounded, color: Color(0xFF483F72), size: 22),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Buddy',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF2D2342),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4CAF50),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Online',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF4CAF50),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Waveform Icon button on right
                  IconButton(
                    icon: const Icon(Icons.graphic_eq_rounded, color: Color(0xFF7B62B1), size: 24),
                    onPressed: _toggleVoiceRecording,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1EAE2)),

            // ── Messages & Interactive Prompts List ──
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                children: [
                  // First Bot Bubble
                  if (_messages.isNotEmpty) _buildMessageBubble(_messages.first, 0),

                  const SizedBox(height: 18),

                  // ── 4 Quick Prompt Cards (2x2 Grid) matching Screen 8 ──
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.3,
                    children: _quickPrompts.map((p) {
                      return GestureDetector(
                        onTap: () => _sendMessage(p['prompt'] as String),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFECE4D9), width: 1.2),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF483F72).withOpacity(0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(p['icon'] as IconData, size: 20, color: p['color'] as Color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p['title'] as String,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF2D2342),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),

                  // ── Voice Waveform & Glowing Center Mic Section (Screen 8) ──
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Left Waveform Bars
                            _buildMiniWaveform(isActive: _isRecording || _isSpeaking),
                            const SizedBox(width: 24),

                            // Center Glowing Purple Mic Button
                            GestureDetector(
                              onTap: _toggleVoiceRecording,
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF483F72),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF483F72).withOpacity(0.35),
                                      blurRadius: 18,
                                      spreadRadius: 2,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Icon(
                                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),

                            // Right Waveform Bars
                            _buildMiniWaveform(isActive: _isRecording || _isSpeaking),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _isRecording ? 'Listening...' : 'Tap to speak',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF7C728E),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Divider(height: 1, color: Color(0xFFF1EAE2)),
                  const SizedBox(height: 12),

                  // Subsequent Messages in conversation
                  ..._messages.skip(1).map((msg) {
                    final idx = _messages.indexOf(msg);
                    return _buildMessageBubble(msg, idx);
                  }),

                  if (_isTyping) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFECE4D9)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'AI Buddy is thinking...',
                                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF7C728E)),
                              ),
                              const SizedBox(width: 8),
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF483F72),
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

            // ── Bottom Chat Input Row ──
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFF1EAE2))),
              ),
              child: Row(
                children: [
                  // Attachment + Button
                  GestureDetector(
                    onTap: () {
                      _sendMessage('Can you give me a summary checklist for my exam revision?');
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF4EFF9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add_rounded, color: Color(0xFF483F72), size: 22),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Message Input Field
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDFBF7),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFECE4D9)),
                      ),
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _sendMessage,
                        style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF2D2342)),
                        decoration: InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFFA59CB6)),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Purple Send Button
                  GestureDetector(
                    onTap: () => _sendMessage(_controller.text),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: Color(0xFF483F72),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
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
    final heights = [14.0, 26.0, 36.0, 20.0, 28.0];
    return Row(
      children: heights.map((h) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          width: 3.5,
          height: isActive ? h : (h * 0.4),
          decoration: BoxDecoration(
            color: const Color(0xFF7B62B1).withOpacity(isActive ? 0.9 : 0.4),
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, int index) {
    final isUser = msg.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: Color(0xFFEDE7F6),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.smart_toy_rounded, color: Color(0xFF483F72), size: 18),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isUser ? const Color(0xFF483F72) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: isUser ? null : Border.all(color: const Color(0xFFECE4D9)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                msg.text,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: isUser ? Colors.white : const Color(0xFF2D2342),
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
