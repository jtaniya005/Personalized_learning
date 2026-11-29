import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/mock_data.dart';
import '../services/voice_assistant_service.dart';
import '../services/auth_service.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/voice_assistant_modal.dart';
import '../widgets/voice_orb.dart';
import '../services/web_audio_helper.dart';

class AiChatScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;

  const AiChatScreen({
    super.key,
    this.studentClass = 10,
    this.studentName = 'Amit Singh',
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> with SingleTickerProviderStateMixin {
  final TextEditingController controller = TextEditingController();
  final ScrollController scrollController = ScrollController();
  final VoiceAssistantService _voiceService = VoiceAssistantService();

  bool isTyping = false;
  bool _isSpeaking = false;
  int? _activePlayingIndex;
  late String studentName = widget.studentName;
  bool _showMentorHub = true;
  String? _lastDoubtQuery;

  final List<ChatMessage> messages = [];

  final List<Map<String, dynamic>> promptCards = [
    {
      'title': 'Explain a concept',
      'subtitle': 'Deep-dive with real world examples',
      'icon': Icons.lightbulb_outline_rounded,
      'color': CyberpunkColors.neonCyan,
      'prompt': 'Can you explain the most important concept in simple words with real-life examples?',
    },
    {
      'title': 'Solve a question',
      'subtitle': 'Step-by-step logical reasoning',
      'icon': Icons.psychology_rounded,
      'color': CyberpunkColors.neonGold,
      'prompt': 'Help me solve this difficult question step-by-step with clear reasoning.',
    },
    {
      'title': 'Career guidance',
      'subtitle': 'Top colleges & high-growth careers',
      'icon': Icons.rocket_launch_rounded,
      'color': CyberpunkColors.neonPurple,
      'prompt': 'What are the best career options, entrance exams, and college pathways based on my stream and marks?',
    },
    {
      'title': 'Make study plan',
      'subtitle': 'Custom daily revision timetable',
      'icon': Icons.calendar_month_rounded,
      'color': CyberpunkColors.neonPink,
      'prompt': 'Create a high-impact daily revision study timetable for my upcoming board exams.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _initVoiceService();
    _loadChatHistory();
  }

  void _loadUserName() {
    final user = AuthService.currentUser;
    if (user != null && user['name'] != null) {
      final n = user['name'].toString().trim();
      if (n.isNotEmpty) {
        setState(() => studentName = n.split(' ').first);
      }
    }
  }

  Future<void> _loadChatHistory() async {
    try {
      final history = await AuthService.getChatHistory();
      if (history.isNotEmpty && mounted) {
        setState(() {
          for (final item in history) {
            final query = (item['query'] ?? item['question'] ?? '').toString().trim();
            final reply = (item['response'] ?? item['reply'] ?? '').toString().trim();
            if (query.isNotEmpty) {
              _lastDoubtQuery = query;
              messages.add(ChatMessage(query, true));
            }
            if (reply.isNotEmpty) {
              messages.add(ChatMessage(
                reply,
                false,
                careerGrounded: query.toLowerCase().contains('career') ||
                    query.toLowerCase().contains('job') ||
                    query.toLowerCase().contains('college') ||
                    query.toLowerCase().contains('exam') ||
                    query.toLowerCase().contains('stream'),
              ));
            }
          }
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('[AiChatScreen] Error loading ChromaDB chat history: $e');
    }
  }

  String _getTimeGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 12) {
      return 'Good Morning';
    } else if (hour >= 12 && hour < 17) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  void _activateChatMentor() {
    setState(() {
      _showMentorHub = false;
      _injectProactiveWelcome();
    });
  }

  void _injectProactiveWelcome() {
    final greeting = _getTimeGreeting();
    final name = studentName.isNotEmpty ? studentName : widget.studentName;
    final cls = widget.studentClass > 0 ? widget.studentClass : 12;

    // Check if greeting already exists in current list
    if (messages.any((m) => !m.isUser && m.text.contains(greeting))) {
      return;
    }

    String welcomeText = "Arre $greeting, $name! 🌟\n\n";
    welcomeText += "Aaj padhai ka kya plan hai? Aapki Class $cls ki taiyari kaisi chal rahi hai? 📚\n\n";

    if (_lastDoubtQuery != null && _lastDoubtQuery!.trim().isNotEmpty) {
      welcomeText += "Pichli baar humne discuss kiya tha: \"$_lastDoubtQuery\" — kya usme se to ab koi doubt nahi bacha na? Ya aaj koi naya topic ya career option explore karna hai? 🎯\n\n";
    } else {
      welcomeText += "\"Life is just like a race — jo kabhi rukte nahi, wahi itihaas rachte hain!\" 🚀\n\n";
    }

    welcomeText += "Boliye, aaj kis subject, chapter ya career guidance me help chahiye? Main aapki poori madad karne ke liye ready hoon!";

    // Insert welcome greeting message
    if (messages.isEmpty) {
      messages.add(ChatMessage(welcomeText, false, careerGrounded: true));
    } else {
      messages.insert(0, ChatMessage(welcomeText, false, careerGrounded: true));
    }
  }

  Future<void> _initVoiceService() async {
    await _voiceService.init();
    _voiceService.speakingStream.listen((speaking) {
      if (mounted) {
        setState(() {
          _isSpeaking = speaking;
          if (!speaking) {
            _activePlayingIndex = null;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _voiceService.dispose();
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void _send(String text, {bool isVoice = false}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
    }

    setState(() {
      messages.add(ChatMessage(trimmed, true, isVoice: isVoice));
      controller.clear();
      isTyping = true;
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
        isTyping = false;
        messages.add(botMessage);
      });
      _scrollToBottom();

      // Automatically play voice audio if available
      if (response.audioBase64 != null && response.audioBase64!.isNotEmpty) {
        setState(() => _activePlayingIndex = messages.length - 1);
        await _voiceService.playVoiceResponse(response);
      }
    } catch (e) {
      debugPrint('[AiChatScreen] Error communicating with Buddy AI: $e');
      if (!mounted) return;
      setState(() {
        isTyping = false;
        messages.add(ChatMessage(
          "Arre waah $studentName! Maine aapka doubt (\"$trimmed\") note kar liya hai. Abhi backend se connect karne me problem aayi ($e). Kripya check karein ki FastAPI backend '${_voiceService.baseUrl}' par live run ho raha hai.",
          false,
        ));
      });
      _scrollToBottom();
    }
  }

  void _togglePlayMessageAudio(int index, ChatMessage msg) async {
    if (_activePlayingIndex == index && _isSpeaking) {
      await _voiceService.stopSpeaking();
      setState(() => _activePlayingIndex = null);
      return;
    }

    setState(() => _activePlayingIndex = index);

    final vResp = VoiceResponse(
      question: '',
      reply: msg.text,
      audioBase64: msg.audioBase64,
      ttsProvider: msg.ttsProvider ?? 'edge_tts',
    );
    await _voiceService.playVoiceResponse(vResp);
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _openVoiceModal() {
    initWebAudioContext();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceAssistantModal(
        voiceService: _voiceService,
        onInteractionComplete: (userText, assistantReply) {
          if (mounted && userText.isNotEmpty) {
            setState(() {
              messages.add(ChatMessage(userText, true, isVoice: true));
              messages.add(ChatMessage(
                assistantReply,
                false,
                careerGrounded: userText.toLowerCase().contains('career') ||
                    userText.toLowerCase().contains('job') ||
                    userText.toLowerCase().contains('course'),
              ));
            });
            _scrollToBottom();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: CyberpunkBackground(
        child: SafeArea(
          child: _showMentorHub ? _buildMentorSelectionHub() : _buildChatInterface(),
        ),
      ),
    );
  }

  // ── 1. Mentor Selection Hub (Option 1: Chat Mentor | Option 2: Voice Mentor) ──
  Widget _buildMentorSelectionHub() {
    final greeting = _getTimeGreeting();
    final name = studentName.isNotEmpty ? studentName : widget.studentName;
    final cls = widget.studentClass > 0 ? widget.studentClass : 12;

    return Column(
      children: [
        // Top Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: CyberpunkColors.cyanPurpleGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: CyberpunkColors.neonCyan.withOpacity(0.35),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(Icons.smart_toy_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Mentor Hub',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Midnight Skipper · FreeKey AI',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: CyberpunkColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF141933),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.school_rounded, size: 12, color: CyberpunkColors.neonCyan),
                    const SizedBox(width: 5),
                    Text(
                      'Class $cls',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: CyberpunkColors.neonCyan,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 8),
                // Central Glowing Mentor Avatar
                VoiceOrb(
                  state: VoiceOrbState.idle,
                  size: 96,
                  onTap: _openVoiceModal,
                ),
                const SizedBox(height: 14),
                Text(
                  '$greeting, $name! 👋',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Apne studies aur career doubts solve karne ke liye mentor mode select karein:',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: CyberpunkColors.textMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 22),

                // ── Option 1: Chat Mentor (टेक्स्ट चैट मेंटर) ──
                NeonGlassCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: 22,
                  borderColors: [
                    CyberpunkColors.neonCyan.withOpacity(0.85),
                    CyberpunkColors.neonBlue.withOpacity(0.55),
                  ],
                  onTap: _activateChatMentor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: CyberpunkColors.neonCyan.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.4)),
                            ),
                            child: const Center(
                              child: Icon(Icons.chat_bubble_outline_rounded, color: CyberpunkColors.neonCyan, size: 25),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Chat Mentor',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: CyberpunkColors.neonCyan.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.35)),
                                      ),
                                      child: Text(
                                        'टेक्स्ट चैट',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: CyberpunkColors.neonCyan,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Doubt Solving & Pinecone Career Guide',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CyberpunkColors.neonCyan,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '• Personalized $greeting greeting & daily study check-in\n• Previous ChromaDB doubts review & memory\n• Verified Pinecone Grounded Career DB & formulas',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: Colors.white.withOpacity(0.88),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00E5FF), Color(0xFF0077FF)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: CyberpunkColors.neonCyan.withOpacity(0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.forum_rounded, color: Colors.white, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              'Start Chatting with Mentor →',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Option 2: Voice AI Mentor (वॉइस मेंटर) ──
                NeonGlassCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: 22,
                  borderColors: [
                    CyberpunkColors.neonPurple.withOpacity(0.85),
                    CyberpunkColors.neonPink.withOpacity(0.6),
                  ],
                  onTap: _openVoiceModal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: CyberpunkColors.neonPurple.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: CyberpunkColors.neonPurple.withOpacity(0.4)),
                            ),
                            child: const Center(
                              child: Icon(Icons.record_voice_over_rounded, color: CyberpunkColors.neonPurple, size: 25),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Voice AI Mentor',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: CyberpunkColors.neonPurple.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: CyberpunkColors.neonPurple.withOpacity(0.35)),
                                      ),
                                      child: Text(
                                        'लाइव वॉइस',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: CyberpunkColors.neonMagenta,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Real-Time Human-Like Speech Discussion',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CyberpunkColors.neonMagenta,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '• Sub-second instant replies (Gemini Live Native Audio)\n• Polite & lighthearted comedy banter ("Sorry yrr!")\n• Direct voice guidance for entrance exams & careers',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: Colors.white.withOpacity(0.88),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          gradient: CyberpunkColors.cyanPurpleGradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: CyberpunkColors.neonPurple.withOpacity(0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.mic_rounded, color: Colors.white, size: 17),
                            const SizedBox(width: 8),
                            Text(
                              'Start Voice Discussion 🎙️ →',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── 2. Full Chat Interface View ──
  Widget _buildChatInterface() {
    return Column(
      children: [
        // ── Top Navigation Bar: Back Arrow, AI Doubt Assistant, Sparkles ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FrostedGlassButton(
                size: 40,
                borderRadius: 20,
                onTap: () => setState(() => _showMentorHub = true),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.white),
              ),
              Row(
                children: [
                  // Voice Avatar button
                  GestureDetector(
                    onTap: _openVoiceModal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: CyberpunkColors.cyanPurpleGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: CyberpunkColors.neonCyan.withOpacity(0.35),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.mic_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            'Voice Mentor',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161B33),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.35)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, size: 14, color: CyberpunkColors.neonCyan),
                        const SizedBox(width: 4),
                        Text(
                          'AI Active',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: CyberpunkColors.neonCyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

              // ── Screen Header Title & Subtitle ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Doubt Assistant',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ask anything, get instant help!',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFA5B4FC).withOpacity(0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── Main Content Area (Mascot, Prompt Cards & Chat Messages) ──
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  children: [
                    // Mascot Speech Bubble & Interactive Voice Avatar Banner
                    Container(
                      margin: const EdgeInsets.only(bottom: 18),
                      child: NeonGlassCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 20,
                        borderColors: [
                          CyberpunkColors.neonCyan.withOpacity(0.4),
                          CyberpunkColors.neonPurple.withOpacity(0.4),
                        ],
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: _openVoiceModal,
                                  child: VoiceOrb(
                                    state: _isSpeaking ? VoiceOrbState.speaking : VoiceOrbState.idle,
                                    size: 64,
                                    onTap: _openVoiceModal,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Hi $studentName! 👋',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: CyberpunkColors.neonCyan.withOpacity(0.15),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.35)),
                                            ),
                                            child: Text(
                                              'Midnight Skipper',
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: CyberpunkColors.neonCyan,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Main aapka AI Voice Mentor hoon. "Life is just like a race — jo rukte nahi, wahi itihaas rachte hain!" Poochhein koi bhi doubt!',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: CyberpunkColors.textMuted,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Action Button: Tap to Talk with Voice Avatar
                            GestureDetector(
                              onTap: _openVoiceModal,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: CyberpunkColors.cyanPurpleGradient,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: CyberpunkColors.neonCyan.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.mic_rounded, color: Colors.white, size: 17),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Voice Avatar Se Poochhein 🎙️',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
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
                    ),

                    // 4 Quick Prompt Cards (Screen 9)
                    if (messages.isEmpty) ...[
                      ...promptCards.map((item) {
                        final titleStr = (item['title'] ?? 'Concept').toString();
                        final subtitleStr = (item['subtitle'] ?? 'Tap to ask instantly').toString();
                        final promptStr = (item['prompt'] ?? '').toString();

                        return GestureDetector(
                          onTap: () => _send(promptStr),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 11),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1426).withOpacity(0.75),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withOpacity(0.12)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: (item['color'] as Color? ?? CyberpunkColors.neonCyan).withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(item['icon'] as IconData? ?? Icons.bolt_rounded, size: 20, color: item['color'] as Color? ?? CyberpunkColors.neonCyan),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        titleStr,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitleStr,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11.5,
                                          color: CyberpunkColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.white70),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],

                    // Chat Message Bubbles
                    ...messages.asMap().entries.map((entry) {
                      final index = entry.key;
                      final msg = entry.value;

                      if (msg.isUser) {
                        return _buildUserBubble(msg);
                      } else {
                        return _buildBuddyBubble(index, msg);
                      }
                    }),

                    if (isTyping) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141933).withOpacity(0.85),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white.withOpacity(0.12)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: CyberpunkColors.neonCyan),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Buddy is typing an answer...',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: CyberpunkColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                ],
              ),
            ),

            // ── Quick Chips when messages exist ──
            if (messages.isNotEmpty)
              Container(
                height: 38,
                margin: const EdgeInsets.only(bottom: 6),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: promptCards.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final item = promptCards[i];
                    return GestureDetector(
                      onTap: () => _send((item['prompt'] ?? '').toString()),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141933).withOpacity(0.8),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: Row(
                          children: [
                            Icon(item['icon'] as IconData? ?? Icons.bolt_rounded, size: 14, color: item['color'] as Color? ?? CyberpunkColors.neonCyan),
                            const SizedBox(width: 6),
                            Text(
                              (item['title'] ?? '').toString(),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

            // ── Bottom Input Bar: Textfield, Microphone, Send Button ──
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Container(
                height: 54,
                padding: const EdgeInsets.only(left: 18, right: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1426).withOpacity(0.85),
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(color: Colors.white.withOpacity(0.14)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        onSubmitted: (txt) => _send(txt),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: Colors.white,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type your question...',
                          hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: CyberpunkColors.textMuted,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    // Microphone Icon -> launches Voice Assistant Modal (Voice AI Mentor)
                    IconButton(
                      icon: const Icon(Icons.mic_rounded, color: CyberpunkColors.neonCyan, size: 23),
                      tooltip: 'Voice AI Mentor',
                      onPressed: _openVoiceModal,
                    ),
                    // Circular Gradient Send Button
                    GestureDetector(
                      onTap: () => _send(controller.text),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: CyberpunkColors.cyanPurpleGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: CyberpunkColors.neonCyan.withOpacity(0.4),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 21),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

  // ── User Message Bubble ──
  Widget _buildUserBubble(ChatMessage msg) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8, left: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: CyberpunkColors.cyanPurpleGradient,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
          boxShadow: [
            BoxShadow(
              color: CyberpunkColors.neonPurple.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (msg.isVoice)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.mic_rounded, size: 12, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      'Voice Question',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withOpacity(0.85),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              msg.text,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Buddy Assistant Message Bubble ──
  Widget _buildBuddyBubble(int index, ChatMessage msg) {
    final isPlaying = _activePlayingIndex == index && _isSpeaking;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 8, bottom: 8, right: 28),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF12172E).withOpacity(0.85),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Avatar + Name + Grounded Badge + Copy
            Row(
              children: [
                const GlowingRobotMascot(size: 26),
                const SizedBox(width: 8),
                Text(
                  'Buddy',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                if (msg.careerGrounded)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: CyberpunkColors.neonCyan.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: CyberpunkColors.neonCyan.withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.explore_outlined, size: 11, color: CyberpunkColors.neonCyan),
                        const SizedBox(width: 4),
                        Text(
                          'Pinecone Career DB',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: CyberpunkColors.neonCyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                // Copy text button
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white70),
                  tooltip: 'Copy reply',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied to clipboard'),
                        duration: Duration(seconds: 1),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Formatted Message Text (White in Dark Mode)
            _buildFormattedText(msg.text),

            const SizedBox(height: 10),
            Divider(height: 1, color: Colors.white.withOpacity(0.08)),
            const SizedBox(height: 8),

            // Bottom Audio Control Bar
            Row(
              children: [
                GestureDetector(
                  onTap: () => _togglePlayMessageAudio(index, msg),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isPlaying ? const Color(0xFF3B1520) : const Color(0xFF1E243D),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isPlaying ? CyberpunkColors.neonPink : CyberpunkColors.neonCyan.withOpacity(0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPlaying ? Icons.stop_rounded : Icons.volume_up_rounded,
                          size: 15,
                          color: isPlaying ? CyberpunkColors.neonPink : CyberpunkColors.neonCyan,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isPlaying ? 'Stop Voice' : 'Listen Voice',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isPlaying ? CyberpunkColors.neonPink : Colors.white,
                          ),
                        ),
                        if (isPlaying) ...[
                          const SizedBox(width: 6),
                          const SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(strokeWidth: 2, color: CyberpunkColors.neonPink),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'AI Voice',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    color: CyberpunkColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Helper to render clean structured paragraphs, bullet points, and bold styling (White text) ──
  Widget _buildFormattedText(String content) {
    final lines = content.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((line) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) return const SizedBox(height: 6);

        // Check for bullet lines
        final isBullet = trimmed.startsWith('•') || trimmed.startsWith('-') || trimmed.startsWith('*');
        final displayText = isBullet ? trimmed.replaceFirst(RegExp(r'^[•\-\*]\s*'), '') : trimmed;

        return Padding(
          padding: EdgeInsets.only(bottom: isBullet ? 4 : 5, left: isBullet ? 6 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isBullet)
                const Padding(
                  padding: EdgeInsets.only(top: 5, right: 6),
                  child: Icon(Icons.circle, size: 5, color: CyberpunkColors.neonCyan),
                ),
              Expanded(
                child: Text(
                  displayText.replaceAll('**', ''),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: (trimmed.startsWith('#') || trimmed.contains('**') && trimmed.length < 50)
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: Colors.white,
                    height: 1.42,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
