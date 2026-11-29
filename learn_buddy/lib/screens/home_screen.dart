import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../theme/app_theme.dart';
import '../state/app_settings.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import '../services/web_audio_helper.dart';
import 'study_material_screen.dart';
import 'ai_chat_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'voice_assistant_screen.dart';
import 'games/brain_break_menu.dart';
import 'student_details_screen.dart';

class HomeScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final int avatarIndex;

  const HomeScreen({
    super.key,
    required this.studentClass,
    this.studentName = 'Amit',
    this.avatarIndex = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int navIndex = 0;
  late int studentClass = widget.studentClass;
  late String studentName = widget.studentName;
  late int avatarIndex = widget.avatarIndex;

  @override
  void initState() {
    super.initState();
    _prewarmVoiceModel();
  }

  void _prewarmVoiceModel() {
    // Warmup backend Gemini & Web Audio context right upon landing on HomeScreen
    if (kIsWeb) {
      initWebAudioContext();
    }
    http.get(Uri.parse('http://localhost:8000/api/warmup')).catchError((_) => http.Response('', 500));
  }

  void _openSettings() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      FadeSlidePageRoute(
        page: SettingsScreen(
          studentClass: studentClass,
          studentName: studentName,
          avatarIndex: avatarIndex,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        studentName = (result['name'] ?? studentName).toString();
        avatarIndex = (result['avatarIndex'] as num?)?.toInt() ?? avatarIndex;
        studentClass = (result['studentClass'] as num?)?.toInt() ?? studentClass;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeBody(
        studentClass: studentClass,
        studentName: studentName,
        onSelectTab: (idx) => setState(() => navIndex = idx),
        onOpenSettings: _openSettings,
      ),
      const StudyMaterialScreen(),
      AiChatScreen(
        studentClass: studentClass,
        studentName: studentName,
      ),
      const ProgressScreen(),
      SettingsScreen(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
      ),
    ];

    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: SafeArea(
        child: Stack(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: KeyedSubtree(
                key: ValueKey(navIndex),
                child: pages[navIndex],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildCyberpunkBottomBar(),
      floatingActionButton: navIndex == 0
          ? Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => setState(() => navIndex = 2), // Open Buddy AI Chat & Voice
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: CyberpunkColors.cyanPurpleGradient,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: CyberpunkColors.neonCyan.withOpacity(0.4),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'AI Chat & Voice',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.mic_rounded, color: Colors.white, size: 14),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }

  // ── Neon Glassmorphic Bottom Navigation Bar ──
  Widget _buildCyberpunkBottomBar() {
    final navItems = [
      (icon: Icons.home_rounded, label: 'Home'),
      (icon: Icons.menu_book_rounded, label: 'Learn'),
      (icon: Icons.auto_awesome_rounded, label: 'Buddy'),
      (icon: Icons.bar_chart_rounded, label: 'Progress'),
      (icon: Icons.person_outline_rounded, label: 'Profile'),
    ];

    return Container(
      color: CyberpunkColors.bgDark,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF0F1426).withOpacity(0.85),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withOpacity(0.08),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: CyberpunkColors.neonPurple.withOpacity(0.12),
                  blurRadius: 16,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(navItems.length, (i) {
                final item = navItems[i];
                final isActive = navIndex == i;
                return GestureDetector(
                  onTap: () => setState(() => navIndex = i),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 22,
                          color: isActive
                              ? CyberpunkColors.neonPurple
                              : CyberpunkColors.textMuted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive
                                ? Colors.white
                                : CyberpunkColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 6),
          // Bottom glowing capsule gesture line
          Container(
            width: 120,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                colors: [CyberpunkColors.neonCyan, CyberpunkColors.neonPurple],
              ),
              boxShadow: [
                BoxShadow(
                  color: CyberpunkColors.neonCyan.withOpacity(0.6),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// Cyberpunk Glassmorphic Home Body
// ══════════════════════════════════════════════════════════════
class _HomeBody extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenSettings;

  const _HomeBody({
    required this.studentClass,
    required this.studentName,
    required this.onSelectTab,
    required this.onOpenSettings,
  });

  @override
  State<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends State<_HomeBody> {
  Map<String, dynamic>? _profile;
  List<dynamic> _careerRecs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await AuthService.getProfile();
    if (profile != null && mounted) {
      setState(() {
        _profile = profile;
        _careerRecs = (profile['career_recommendations'] as List?) ?? [];
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  String _getTimeBasedGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning';
    if (hour >= 12 && hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  void _showPlannerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1020),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: CyberpunkColors.neonPurple.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your Study Planner',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Daily adaptive goals personalized for your upcoming exams:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: CyberpunkColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            _buildPlanItem('Vectors & 3D Geometry', 'Mathematics · 45 mins', 'In Progress', 0.65),
            const SizedBox(height: 10),
            _buildPlanItem('Electromagnetic Induction', 'Physics · 30 mins', 'Up Next', 0.20),
            const SizedBox(height: 10),
            _buildPlanItem('Coordination Compounds', 'Chemistry · 40 mins', 'Scheduled', 0.0),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanItem(String title, String subtitle, String status, double progress) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF14192E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14)),
              Text(status, style: const TextStyle(color: CyberpunkColors.neonCyan, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: CyberpunkColors.textMuted, fontSize: 12)),
          if (progress > 0) ...[
            const SizedBox(height: 8),
            NeonLinearProgressBar(percent: progress, height: 5),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final greeting = _getTimeBasedGreeting();
    final displayName = widget.studentName.isNotEmpty ? widget.studentName : 'Amit';

    return CyberpunkBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        children: [
          // ── 1. Top Bar: Menu Button, Notification Bell, User Avatar ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FrostedGlassButton(
                size: 42,
                borderRadius: 21,
                onTap: widget.onOpenSettings,
                child: const Icon(Icons.menu_rounded, color: Colors.white, size: 22),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      FrostedGlassButton(
                        size: 42,
                        borderRadius: 21,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: Color(0xFF1E243D),
                              content: Text(
                                'You are on track with 60% of today\'s goal! Keep going! 🚀',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          );
                        },
                        child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 22),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          width: 8.5,
                          height: 8.5,
                          decoration: BoxDecoration(
                            color: CyberpunkColors.neonPink,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: CyberpunkColors.neonPink.withOpacity(0.8),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  FrostedGlassButton(
                    size: 42,
                    borderRadius: 21,
                    onTap: widget.onOpenSettings,
                    child: const Icon(Icons.person_rounded, color: Colors.white, size: 22),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),

          // ── 2. Greeting Header: Good Evening, Amit 👋 ──
          Text(
            '$greeting, $displayName 👋',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your Personalized Learning Journey',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: const Color(0xFFA5B4FC).withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 18),

          // ── 3. "Today's Goal" Card (Neon Glowing Container) ──
          NeonGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Row(
              children: [
                // Left Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.track_changes_rounded,
                            color: CyberpunkColors.neonCyan,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Today's Goal",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: CyberpunkColors.textWhite,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '3/5 ',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            TextSpan(
                              text: 'Lessons',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: CyberpunkColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const NeonLinearProgressBar(percent: 0.60, height: 8),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                // Right Column: Glowing Circular Progress Ring
                const NeonCircularProgress(percent: 0.60, size: 74),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 4. Stat Cards (Streak, XP, Level) ──
          Row(
            children: [
              // Card 1: Day Streak
              Expanded(
                child: NeonGlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  borderRadius: 18,
                  borderColors: [
                    CyberpunkColors.neonOrange.withOpacity(0.4),
                    CyberpunkColors.neonPurple.withOpacity(0.3),
                  ],
                  child: Column(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: CyberpunkColors.neonOrange,
                        size: 26,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '12',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Day Streak',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: CyberpunkColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Card 2: XP
              Expanded(
                child: NeonGlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  borderRadius: 18,
                  borderColors: [
                    CyberpunkColors.neonGold.withOpacity(0.4),
                    CyberpunkColors.neonPurple.withOpacity(0.3),
                  ],
                  child: Column(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: CyberpunkColors.neonGold,
                        size: 26,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '2,450',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'XP',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: CyberpunkColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Card 3: Learner Level
              Expanded(
                child: NeonGlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  borderRadius: 18,
                  borderColors: [
                    CyberpunkColors.neonCyan.withOpacity(0.4),
                    CyberpunkColors.neonPurple.withOpacity(0.3),
                  ],
                  child: Column(
                    children: [
                      const Icon(
                        Icons.bar_chart_rounded,
                        color: CyberpunkColors.neonCyan,
                        size: 26,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Level 4',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Learner',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: CyberpunkColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── 5. "Your Learning Plan" Header + Card ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your Learning Plan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              GestureDetector(
                onTap: () => widget.onSelectTab(1), // Learn tab
                behavior: HitTestBehavior.opaque,
                child: Text(
                  'View All →',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFA78BFA),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Learning Plan Card
          NeonGlassCard(
            onTap: () => widget.onSelectTab(1),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Frosted Play Thumbnail
                FrostedGlassButton(
                  size: 46,
                  borderRadius: 14,
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),

                // Title & Progress Bar
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vectors & 3D Geometry',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'JEE • Mathematics',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: CyberpunkColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Expanded(
                            child: NeonLinearProgressBar(percent: 0.65, height: 6),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '65%',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: CyberpunkColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Circular Purple Play Action Button
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFA855F7), Color(0xFF9333EA)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFA855F7).withOpacity(0.5),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── 6. Quick Action Grid (4 Buttons: Practice, Tests, Progress, Planner) ──
          Row(
            children: [
              _buildQuickActionTile(
                icon: Icons.menu_book_rounded,
                label: 'Practice',
                onTap: () => widget.onSelectTab(1), // Learn tab
              ),
              const SizedBox(width: 10),
              _buildQuickActionTile(
                icon: Icons.check_box_outlined,
                label: 'Tests',
                onTap: () {
                  Navigator.of(context).push(BrainBreakMenu.route());
                },
              ),
              const SizedBox(width: 10),
              _buildQuickActionTile(
                icon: Icons.bar_chart_rounded,
                label: 'Progress',
                onTap: () => widget.onSelectTab(3), // Progress tab
              ),
              const SizedBox(width: 10),
              _buildQuickActionTile(
                icon: Icons.calendar_month_outlined,
                label: 'Planner',
                onTap: _showPlannerModal,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── 7. "AI Study Coach & Voice Avatar" Card ──
          NeonGlassCard(
            onTap: () => widget.onSelectTab(2), // Buddy Tab
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Glowing Voice Avatar (from Voice_AI)
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: CyberpunkColors.cyanPurpleGradient,
                    boxShadow: [
                      BoxShadow(
                        color: CyberpunkColors.neonCyan.withOpacity(0.4),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/avatar.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const GlowingRobotMascot(size: 46),
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Coach Text
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'AI Study Coach',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: CyberpunkColors.neonCyan.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Voice & Chat',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: CyberpunkColors.neonCyan,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Ask doubts, get explanations and personalized study tips.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: CyberpunkColors.textMuted,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Right Chat & Mic Action Button
                Container(
                  padding: const EdgeInsets.all(9),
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
                  child: const Icon(
                    Icons.chat_bubble_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: FrostedGlassButton(
        height: 68,
        borderRadius: 16,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 8),
        borderColor: Colors.white.withOpacity(0.12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: Colors.white),
            const SizedBox(height: 5),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
