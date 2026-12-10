import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/mock_data.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/student_avatar.dart';
import '../widgets/three_d_icons.dart';
import '../services/auth_service.dart';
import '../services/web_audio_helper.dart';
import '../services/learning_api_service.dart';
import 'ai_chat_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'student_details_screen.dart';
import 'games/brain_break_menu.dart';
import 'pomodoro_screen.dart';
import 'quiz_screen.dart';
import 'flashcards_screen.dart';
import 'cheat_sheet_screen.dart';
import 'viva_screen.dart';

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
  int _progressInitialTab = 0;
  late int studentClass = widget.studentClass;
  late String studentName = widget.studentName;
  late int avatarIndex = widget.avatarIndex;

  @override
  void initState() {
    super.initState();
    _prewarmBackend();
    _refreshUserProfile();
  }

  Future<void> _refreshUserProfile() async {
    final profile = await AuthService.getProfile();
    if (!mounted || profile == null) return;
    setState(() {
      studentClass = (profile['student_class'] as num?)?.toInt() ?? studentClass;
      final name = (profile['name'] ?? '').toString().trim();
      if (name.isNotEmpty) studentName = name;
      avatarIndex = (profile['avatar_index'] as num?)?.toInt() ?? avatarIndex;
    });
  }

  void _prewarmBackend() {
    if (kIsWeb) {
      initWebAudioContext();
    }
    http
        .get(Uri.parse('${ApiConfig.baseUrl}/api/warmup'))
        .catchError((_) => http.Response('', 500));
  }

  void _openSettings() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      FadeSlidePageRoute(
        page: SettingsScreen(
          studentClass: studentClass,
          studentName: studentName,
          avatarIndex: avatarIndex,
          onProfileUpdated: (name, avatar, cls) {
            if (!mounted) return;
            setState(() {
              studentName = name;
              avatarIndex = avatar;
              studentClass = cls;
            });
          },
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

  void _openAiChat({bool startInVoice = false}) {
    Navigator.of(context).push(
      FadeSlidePageRoute(
        page: AiChatScreen(
          studentClass: studentClass,
          studentName: studentName,
          startInVoiceMode: startInVoice,
        ),
      ),
    );
  }

  void _showAskBuddyModePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          border: Border(top: BorderSide(color: AppColors.cardBorder)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 28,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: AppColors.dotInactive,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // ── Header with 3D Robot Mentor & Live Badge ──
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.lavenderTint,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.borderHighlight,
                        width: 1.3,
                      ),
                    ),
                    child: const Center(
                      child: Robot3DMascot(size: 44),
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
                              'midnight_skipper',
                              style: GoogleFonts.poppins(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textDark,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.successBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.successText.withOpacity(0.32),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: AppColors.successText,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Online',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.successText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Talk live or type doubts — pick your mode',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Side-by-side 3D Extruded Tactile Mode Cards ──
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 3D Live Voice Card
                    Expanded(
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openAiChat(startInVoice: true);
                          },
                          child: Container(
                            padding: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2B1D5E),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF4C33A8).withOpacity(0.42),
                                  blurRadius: 20,
                                  spreadRadius: -2,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF8B74F7),
                                    Color(0xFF5D46C4),
                                    Color(0xFF3E2C8D),
                                  ],
                                  stops: [0.0, 0.52, 1.0],
                                ),
                                borderRadius: BorderRadius.circular(23),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.32),
                                  width: 1.3,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(22),
                                child: Stack(
                                  children: [
                                    // Top glossy 3D specular highlight arc
                                    Positioned(
                                      top: -12,
                                      left: -10,
                                      right: -10,
                                      child: Container(
                                        height: 54,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(40),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.white.withOpacity(0.28),
                                              Colors.white.withOpacity(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 3D Floating Volumetric Sphere (Top Right)
                                    Positioned(
                                      top: -26,
                                      right: -22,
                                      child: Container(
                                        width: 96,
                                        height: 96,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            center: const Alignment(-0.35, -0.35),
                                            colors: [
                                              Colors.white.withOpacity(0.26),
                                              Colors.white.withOpacity(0.05),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 3D Warm Glow Orb (Bottom Left)
                                    Positioned(
                                      bottom: -30,
                                      left: -24,
                                      child: Container(
                                        width: 88,
                                        height: 88,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: [
                                              AppColors.creamPeach.withOpacity(0.24),
                                              AppColors.creamPeach.withOpacity(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              ThreeDIconBadge.mic(size: 44),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withOpacity(0.22),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: Colors.white.withOpacity(0.26),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Container(
                                                      width: 6,
                                                      height: 6,
                                                      decoration: const BoxDecoration(
                                                        color: Color(0xFF4ADE80),
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      'LIVE',
                                                      style: GoogleFonts.poppins(
                                                        fontSize: 9.5,
                                                        fontWeight: FontWeight.w700,
                                                        letterSpacing: 0.7,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                tr(context, 'voice'),
                                                style: GoogleFonts.poppins(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Talk live for doubts, careers & colleges',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11.5,
                                                  color: Colors.white.withOpacity(0.88),
                                                  height: 1.35,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 14),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withOpacity(0.22),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(
                                                color: Colors.white.withOpacity(0.32),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Start Voice',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 3D Text Chat Card
                    Expanded(
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openAiChat(startInVoice: false);
                          },
                          child: Container(
                            padding: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: isDarkNotifier.value
                                  ? const Color(0xFF1A1633)
                                  : const Color(0xFFD4CAFA),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.deepLavender.withOpacity(0.18),
                                  blurRadius: 18,
                                  spreadRadius: -2,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDarkNotifier.value
                                      ? const [
                                          Color(0xFF2D2752),
                                          Color(0xFF211C3F),
                                        ]
                                      : const [
                                          Color(0xFFFFFFFF),
                                          Color(0xFFF3EEFF),
                                          Color(0xFFE7DFFE),
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(23),
                                border: Border.all(
                                  color: AppColors.borderHighlight,
                                  width: 1.4,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(22),
                                child: Stack(
                                  children: [
                                    // Top glossy highlight
                                    Positioned(
                                      top: -12,
                                      left: -10,
                                      right: -10,
                                      child: Container(
                                        height: 48,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(36),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.white.withOpacity(isDarkNotifier.value ? 0.10 : 0.80),
                                              Colors.white.withOpacity(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 3D Volumetric Bubble (Top Right)
                                    Positioned(
                                      top: -26,
                                      right: -22,
                                      child: Container(
                                        width: 96,
                                        height: 96,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            center: const Alignment(-0.3, -0.3),
                                            colors: [
                                              AppColors.lavender.withOpacity(0.24),
                                              AppColors.lavender.withOpacity(0.03),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 3D Accent Ring (Bottom Left)
                                    Positioned(
                                      bottom: -24,
                                      left: -20,
                                      child: Container(
                                        width: 72,
                                        height: 72,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.lavender.withOpacity(0.18),
                                            width: 8,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              ThreeDIconBadge.chat(size: 44),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.lavenderTint,
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: AppColors.borderHighlight,
                                                  ),
                                                ),
                                                child: Text(
                                                  'CHAT',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.7,
                                                    color: AppColors.primaryText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 16),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Chat',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.textDark,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Type doubts, formulas & snap photos',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11.5,
                                                  color: AppColors.textMuted,
                                                  height: 1.35,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 14),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: AppColors.primaryGradient,
                                              borderRadius: BorderRadius.circular(14),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppColors.primaryAction.withOpacity(0.26),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 3),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Open Chat',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.arrow_forward_rounded,
                                                  size: 14,
                                                  color: Colors.white,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.lavenderSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 16,
                      color: AppColors.primaryText,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Switch seamlessly between voice & text anytime',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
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

  @override
  Widget build(BuildContext context) {
    // Subscribe to both theme and locale so toggling Dark Mode or Language
    // rebuilds Home and its bottom navigation bar immediately.
    AppThemeScope.of(context);
    AppLocale.of(context);

    final pages = [
      _HomeDashboardBody(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
        onSelectTab: (idx) {
          setState(() {
            if (idx == 99) {
              // Shortcut from Subjects / Continue Learning -> Progress > Subjects & Chapters
              _progressInitialTab = 1;
              navIndex = 1;
            } else {
              _progressInitialTab = 0;
              navIndex = idx.clamp(0, 2);
            }
          });
        },
        onOpenSettings: _openSettings,
        onOpenAiChat: _showAskBuddyModePicker,
      ),
      ProgressScreen(
        key: ValueKey('progress_$_progressInitialTab'),
        initialTab: _progressInitialTab,
      ),
      SettingsScreen(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
        isEmbedded: true,
        onProfileUpdated: (name, avatar, cls) {
          if (!mounted) return;
          setState(() {
            studentName = name;
            avatarIndex = avatar;
            studentClass = cls;
          });
        },
      ),
    ];

    return PopScope(
      canPop: navIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && navIndex != 0) {
          setState(() => navIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(navIndex),
              child: pages[navIndex],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNavigationBar(),
        floatingActionButton: navIndex == 0
            ? AnimatedRobot3DFab(
                size: 74,
                onTap: _showAskBuddyModePicker,
              )
            : null,
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    final items = [
      (
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: tr(context, 'nav_home'),
      ),
      (
        icon: Icons.bar_chart_outlined,
        activeIcon: Icons.bar_chart_rounded,
        label: tr(context, 'nav_progress'),
      ),
      (
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: tr(context, 'nav_profile'),
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paperCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final item = items[i];
              final isActive = navIndex == i;
              return Expanded(
                child: AnimatedScalePress(
                  child: GestureDetector(
                    onTap: () => setState(() => navIndex = i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppColors.lavenderTint
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            isActive ? item.activeIcon : item.icon,
                            size: 22,
                            color: isActive
                                ? AppColors.primaryText
                                : AppColors.textSubtle,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight:
                                isActive ? FontWeight.w600 : FontWeight.w500,
                            color: isActive
                                ? AppColors.primaryText
                                : AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// Home Dashboard Body
// ══════════════════════════════════════════════════════════════
class _HomeDashboardBody extends StatefulWidget {
  final int studentClass;
  final String studentName;
  final int avatarIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAiChat;

  const _HomeDashboardBody({
    required this.studentClass,
    required this.studentName,
    required this.avatarIndex,
    required this.onSelectTab,
    required this.onOpenSettings,
    required this.onOpenAiChat,
  });

  @override
  State<_HomeDashboardBody> createState() => _HomeDashboardBodyState();
}

class _HomeDashboardBodyState extends State<_HomeDashboardBody> {
  bool _hasUnreadNotifications = true;
  ProgressSummary _summary = const ProgressSummary();
  List<Map<String, dynamic>> _liveSubjects = [];
  Map<String, dynamic>? _nextChapter;
  List<Map<String, dynamic>> _focusGoals = [];

  @override
  void initState() {
    super.initState();
    _initDefaultSubjects();
    _loadLiveStats();
  }

  void _initDefaultSubjects() {
    final user = AuthService.currentUser;
    final profileSubs = ((user?['subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final names = profileSubs.isNotEmpty
        ? profileSubs
        : (widget.studentClass == 10
            ? ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi']
            : ['Mathematics', 'Physics', 'Chemistry', 'English']);

    _liveSubjects = names.map((n) {
      final style = _styleForSubject(n);
      return {
        'name': n,
        'chapters': '4 chapters',
        'accuracy': 0.0,
        'icon': style['icon'],
        'color': style['color'],
        'bg': style['bg'],
      };
    }).toList();
    _focusGoals = names.take(3).map((n) => {'label': n, 'done': false}).toList();
  }

  Map<String, dynamic> _styleForSubject(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('math')) {
      return {
        'icon': Icons.calculate_rounded,
        'color': AppColors.subjectMath,
        'bg': AppColors.subjectMathBg,
      };
    }
    if (lower.contains('phys') || lower.contains('sci')) {
      return {
        'icon': Icons.science_rounded,
        'color': AppColors.subjectPhysics,
        'bg': AppColors.subjectPhysicsBg,
      };
    }
    if (lower.contains('chem') || lower.contains('bio')) {
      return {
        'icon': Icons.biotech_rounded,
        'color': AppColors.subjectChemistry,
        'bg': AppColors.subjectChemistryBg,
      };
    }
    if (lower.contains('social') || lower.contains('hist') || lower.contains('econ')) {
      return {
        'icon': Icons.public_rounded,
        'color': AppColors.marigoldDeep,
        'bg': AppColors.lavenderTint,
      };
    }
    return {
      'icon': Icons.menu_book_rounded,
      'color': AppColors.subjectEnglish,
      'bg': AppColors.subjectEnglishBg,
    };
  }

  Future<void> _loadLiveStats() async {
    final results = await Future.wait([
      LearningApiService.getProgressSummary(),
      LearningApiService.getSubjectsAndPlan(),
      LearningApiService.getSubjectProgress(),
    ]);

    if (!mounted) return;
    final summary = results[0] as ProgressSummary?;
    final planData = results[1] as Map<String, dynamic>?;
    final subjProgData = results[2] as Map<String, dynamic>?;

    final masteryBySubj = <String, double>{};
    if (subjProgData != null) {
      for (final item in ((subjProgData['subjects'] as List?) ?? []).whereType<Map<String, dynamic>>()) {
        final sName = (item['subject'] ?? '').toString().toLowerCase();
        final m = (item['mastery_percent'] as num?)?.toDouble() ?? 0.0;
        if (sName.isNotEmpty) masteryBySubj[sName] = (m / 100.0).clamp(0.0, 1.0);
      }
    }

    final parsedSubjects = <Map<String, dynamic>>[];
    Map<String, dynamic>? pickedChapter;
    final goals = <Map<String, dynamic>>[];

    if (planData != null) {
      final apiSubs = ((planData['subjects'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
      for (final s in apiSubs) {
        final name = (s['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        final chapters = ((s['chapters'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
        final avgProg = ((s['progress_percent'] as num?)?.toDouble() ?? 0.0) / 100.0;
        final mastery = masteryBySubj[name.toLowerCase()] ?? avgProg;
        final style = _styleForSubject(name);

        parsedSubjects.add({
          'name': name,
          'chapters': '${chapters.length} ${chapters.length == 1 ? 'chapter' : 'chapters'}',
          'accuracy': mastery.clamp(0.0, 1.0),
          'is_weak': s['is_weak'] == true,
          'icon': style['icon'],
          'color': style['color'],
          'bg': style['bg'],
        });

        if (goals.length < 3) {
          goals.add({
            'label': name,
            'done': mastery >= 0.75 || avgProg >= 0.75,
          });
        }

        for (final ch in chapters) {
          final chProg = (ch['progress'] as num?)?.toDouble() ?? 0.0;
          if (pickedChapter == null ||
              (ch['is_weak'] == true && pickedChapter['is_weak'] != true && chProg < 1.0)) {
            pickedChapter = {
              'title': (ch['title'] ?? '$name Fundamentals').toString(),
              'subject': name,
              'hours': (ch['hours'] ?? '1.5h').toString(),
              'progress': chProg.clamp(0.0, 1.0),
              'is_weak': ch['is_weak'] == true,
            };
          }
        }
      }
    }

    final dbExamDate = (summary?.examTargetDate ??
            AuthService.currentUser?['exam_target_date']?.toString() ??
            '')
        .trim();
    if (dbExamDate.isNotEmpty) {
      examTargetDateNotifier.value = dbExamDate;
    } else if (summary != null && summary.examTargetDate == null) {
      // Only clear if backend explicitly reports null and local user also has none
      final cachedDate = (AuthService.currentUser?['exam_target_date'] ?? '').toString().trim();
      if (cachedDate.isEmpty) {
        examTargetDateNotifier.value = '';
      }
    }

    setState(() {
      if (summary != null) _summary = summary;
      if (parsedSubjects.isNotEmpty) _liveSubjects = parsedSubjects;
      if (pickedChapter != null) _nextChapter = pickedChapter;
      if (goals.isNotEmpty) _focusGoals = goals;
    });
  }

  DateTime? _parsedExamDate() {
    final candidate = examTargetDateNotifier.value.trim().isNotEmpty
        ? examTargetDateNotifier.value.trim()
        : (_summary.examTargetDate ??
                AuthService.currentUser?['exam_target_date']?.toString() ??
                '')
            .trim();
    if (candidate.isEmpty) return null;
    return DateTime.tryParse(candidate);
  }

  int? _daysUntilBoardExam() {
    final parsed = _parsedExamDate();
    if (parsed == null) return _summary.daysToExam;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final targetDate = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = targetDate.difference(todayDate).inDays;
    return diff < 0 ? 0 : diff;
  }

  String _formatShortDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _pickBoardExamDate() async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final existing = _parsedExamDate();
    final initialDate = (existing != null && existing.isAfter(tomorrow))
        ? existing
        : DateTime(now.year + (now.month >= 3 ? 1 : 0), 2, 15);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(tomorrow) ? tomorrow : initialDate,
      firstDate: tomorrow,
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Select Expected Board Exam Date',
      confirmText: 'Save Date',
    );
    if (picked == null || !mounted) return;

    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';

    examTargetDateNotifier.value = iso;
    setState(() {});

    // Persist to DB via both user details & user settings endpoints
    await Future.wait([
      AuthService.updateDetails(examTargetDate: iso),
      LearningApiService.syncUserSettings({'exam_target_date': iso}),
    ]);

    if (!mounted) return;
    await _loadLiveStats();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primaryAction,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text(
          'Expected Board Exam date saved: ${_formatShortDate(picked)}',
          style: GoogleFonts.inter(color: Colors.white),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _subjects() => _liveSubjects;

  void _showNotificationsSheet() {
    setState(() => _hasUnreadNotifications = false);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: AppColors.rule)),
        ),
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.dotInactive,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        tr(context, 'study_reminders'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tr(context, 'today'),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildNotificationItem(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: AppColors.primaryText,
                  bg: AppColors.lavenderTint,
                  title: _summary.streakDays > 0
                      ? '${_summary.streakDays}-Day Study Streak Active'
                      : 'Start Your Study Streak Today!',
                  subtitle: _summary.todayMinutes >= _summary.dailyGoalMinutes
                      ? 'Daily goal of ${_summary.dailyGoalMinutes}m completed! Keep crushing it.'
                      : 'Complete ${_summary.dailyGoalMinutes - _summary.todayMinutes} more focus mins today to reach your goal.',
                  time: 'Live',
                ),
                const SizedBox(height: 10),
                _buildNotificationItem(
                  icon: Icons.menu_book_rounded,
                  iconColor: AppColors.primaryText,
                  bg: AppColors.lavenderTint,
                  title: '${_nextChapter?['subject'] ?? (_liveSubjects.isNotEmpty ? _liveSubjects.first['name'] : 'Subject')} Revision Ready',
                  subtitle: 'Quick flashcards & cheat sheet ready for ${_nextChapter?['title'] ?? 'your next chapter'}.',
                  time: 'Today',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required String title,
    required String subtitle,
    required String time,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.rule),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSubtle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _greetingKey() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'greet_morning';
    if (hour < 17) return 'greet_afternoon';
    return 'greet_evening';
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final displayName =
        widget.studentName.trim().isNotEmpty ? widget.studentName.trim() : 'Amit';
    final subjects = _subjects();

    return Container(
      color: AppColors.paper,
      child: RefreshIndicator(
        onRefresh: _loadLiveStats,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 92),
          children: [
          // ── 1. Compact Editorial Header ──
          FadeSlideIn(
            index: 0,
            child: Row(
              children: [
                AnimatedScalePress(
                  child: GestureDetector(
                    onTap: widget.onOpenSettings,
                    child: StudentAvatar(
                      avatarIndex: widget.avatarIndex,
                      size: 46,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, _greetingKey()),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(
                        '$displayName · ${tr(context, 'class_label')} ${widget.studentClass}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                // Streak Pill (Pure Lavender)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderHighlight),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.primaryText,
                        size: 16,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${_summary.streakDays}',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Notification Bell
                AnimatedScalePress(
                  child: GestureDetector(
                    onTap: _showNotificationsSheet,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.paperCard,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.rule),
                          ),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            color: AppColors.textDark,
                            size: 20,
                          ),
                        ),
                        if (_hasUnreadNotifications)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: AppColors.primaryAction,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.paper,
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ── 2. Today's Focus Hero Card (Primary Visual Anchor) ──
          FadeSlideIn(
            index: 1,
            child: LavenderHeroBanner(
              onTap: () => widget.onSelectTab(1),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                tr(context, 'todays_focus'),
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withOpacity(0.95),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_summary.todayMinutes} of ${_summary.dailyGoalMinutes} min today',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${_summary.xpPoints} XP · Level ${(_summary.xpPoints ~/ 250) + 1} · ${_summary.quizzesTaken} Quizzes',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.lavenderSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      AnimatedProgressRing(
                        progress: (_summary.dailyGoalPercent / 100.0).clamp(0.0, 1.0),
                        size: 76,
                        strokeWidth: 7.5,
                        progressColor: AppColors.creamPeach,
                        trackColor: Colors.white.withOpacity(0.18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_summary.dailyGoalPercent}%',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.0,
                              ),
                            ),
                            Text(
                              'GOAL',
                              style: GoogleFonts.inter(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: Colors.white.withOpacity(0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: Colors.white.withOpacity(0.16),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (int i = 0; i < _focusGoals.take(3).length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _buildGoalChip(
                          (_focusGoals[i]['label'] ?? '').toString(),
                          _focusGoals[i]['done'] == true,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // ── 2B. Live Board Exam Countdown & Daily XP Strip ──
          FadeSlideIn(
            index: 2,
            child: ValueListenableBuilder<String>(
              valueListenable: examTargetDateNotifier,
              builder: (context, _, __) {
                final daysLeft = _daysUntilBoardExam();
                final parsedDate = _parsedExamDate();
                return Row(
                  children: [
                    Expanded(
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          key: const Key('set_exam_date_card'),
                          onTap: _pickBoardExamDate,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.paperCard,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: daysLeft == null
                                    ? AppColors.primaryAction.withOpacity(0.45)
                                    : AppColors.cardBorder,
                              ),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: Row(
                              children: [
                                ThreeDIconBadge(
                                  icon: Icons.event_available_rounded,
                                  baseColor: AppColors.primaryAction,
                                  size: 38,
                                  iconSize: 19,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              daysLeft != null
                                                  ? '$daysLeft Days'
                                                  : 'Set Exam Date',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.w800,
                                                fontSize: daysLeft != null ? 15 : 13.5,
                                                color: daysLeft != null
                                                    ? AppColors.textDark
                                                    : AppColors.primaryText,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.edit_calendar_rounded,
                                            size: 14,
                                            color: AppColors.textMuted,
                                          ),
                                        ],
                                      ),
                                      Text(
                                        parsedDate != null
                                            ? 'Expected · ${_formatShortDate(parsedDate)}'
                                            : 'Expected Exam Date · Tap',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 10.5,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.paperCard,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.cardBorder),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Row(
                          children: [
                            ThreeDIconBadge.bolt(size: 38),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_summary.xpPoints} XP',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  Text(
                                    '${_summary.todayMinutes}/${_summary.dailyGoalMinutes}m Today',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 22),

          // ── 3. Smart AI Study Tools Grid (3 compact + 2 featured wide tiles) ──
          FadeSlideIn(
            index: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Smart Study Tools',
                      style: GoogleFonts.poppins(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'AI Powered',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 112,
                        child: _toolTile(
                          icon: Icons.timer_rounded,
                          label: 'Pomodoro',
                          subtitle: '25m Focus',
                          color: AppColors.deepLavender,
                          onTap: () async {
                            await Navigator.of(context).push(FadeSlidePageRoute(page: const PomodoroScreen()));
                            _loadLiveStats();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 112,
                        child: _toolTile(
                          icon: Icons.record_voice_over_rounded,
                          label: 'Oral Viva',
                          subtitle: 'Voice Prep',
                          color: AppColors.marigoldDeep,
                          onTap: () async {
                            await Navigator.of(context).push(FadeSlidePageRoute(page: const VivaScreen()));
                            _loadLiveStats();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 112,
                        child: _toolTile(
                          icon: Icons.style_rounded,
                          label: 'Flashcards',
                          subtitle: 'Swipe Cards',
                          color: AppColors.lavender,
                          onTap: () async {
                            await Navigator.of(context).push(FadeSlidePageRoute(page: const FlashcardsScreen()));
                            _loadLiveStats();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _wideToolTile(
                        icon: Icons.picture_as_pdf_rounded,
                        label: 'Cheat Sheet',
                        subtitle: '1-Page PDF',
                        color: AppColors.subjectEnglish,
                        onTap: () async {
                          await Navigator.of(context).push(FadeSlidePageRoute(page: const CheatSheetScreen()));
                          _loadLiveStats();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _wideToolTile(
                        icon: Icons.quiz_rounded,
                        label: 'AI Quiz',
                        subtitle: 'Board MCQs',
                        color: AppColors.subjectPhysics,
                        onTap: () async {
                          await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
                          _loadLiveStats();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── 3. Horizontal Subjects Rail ──
          FadeSlideIn(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tr(context, 'subjects'),
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => widget.onSelectTab(99),
                      child: Text(
                        tr(context, 'view_all'),
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 148,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: subjects.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final s = subjects[index];
                      final color = s['color'] as Color;
                      final bg = s['bg'] as Color;
                      final acc = s['accuracy'] as double;
                      final pct = (acc * 100).round();

                      return AnimatedScalePress(
                        child: GestureDetector(
                          onTap: () => widget.onSelectTab(99),
                          child: Container(
                            width: 126,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.paperCard,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.cardBorder),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    ThreeDIconBadge(
                                      icon: s['icon'] as IconData,
                                      baseColor: color,
                                      size: 36,
                                      iconSize: 18,
                                    ),
                                    AnimatedProgressRing(
                                      progress: acc,
                                      size: 36,
                                      strokeWidth: 4,
                                      progressColor: color,
                                      trackColor: bg,
                                      child: Text(
                                        '$pct',
                                        style: GoogleFonts.poppins(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    Text(
                                      s['chapters'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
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
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── 4. Continue Learning Card ──
          FadeSlideIn(
            index: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'continue_learning'),
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedScalePress(
                  child: GestureDetector(
                    onTap: () => widget.onSelectTab(99),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.cardBorder),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: (_nextChapter?['is_weak'] == true)
                                  ? AppColors.marigoldDeep.withOpacity(0.14)
                                  : AppColors.lavenderTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              (_nextChapter?['is_weak'] == true)
                                  ? 'PRIORITY FOCUS'
                                  : 'UP NEXT',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: (_nextChapter?['is_weak'] == true)
                                    ? AppColors.marigoldDeep
                                    : AppColors.primaryText,
                              ),
                            ),
                          ),
                          const SizedBox(height: 11),
                          Row(
                            children: [
                              ThreeDIconBadge(
                                icon: Icons.menu_book_rounded,
                                baseColor: AppColors.primaryAction,
                                size: 46,
                                iconSize: 22,
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (_nextChapter?['title'] ??
                                              (widget.studentClass == 10
                                                  ? 'Chemical Reactions & Equations'
                                                  : 'Electric Charges & Fields'))
                                          .toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_nextChapter?['subject'] ?? (_liveSubjects.isNotEmpty ? _liveSubjects.first['name'] : 'Science')} · ${_nextChapter?['hours'] ?? '1.5h'} · ${(((_nextChapter?['progress'] as num?)?.toDouble() ?? 0.0) * 100).round()}%',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 38,
                                height: 38,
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
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              value: ((_nextChapter?['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: AppColors.lavenderTint,
                              valueColor: AlwaysStoppedAnimation(
                                AppColors.primaryAction,
                              ),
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

          const SizedBox(height: 22),

          // ── 5. Quick Tools Row (Pure Lavender) ──
          FadeSlideIn(
            index: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'quick_tools'),
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildQuickToolCard(
                          icon: Icons.document_scanner_rounded,
                          iconColor: AppColors.subjectPhysics,
                          iconBg: AppColors.subjectPhysicsBg,
                          title: tr(context, 'marksheet_scan'),
                          subtitle: tr(context, 'score_breakdown'),
                          onTap: () async {
                            await Navigator.of(context).push(
                              FadeSlidePageRoute(
                                page: StudentDetailsScreen(
                                  startAtMarksheet: true,
                                  initialUser: AuthService.currentUser ??
                                      {
                                        'name': widget.studentName,
                                        'student_class': widget.studentClass,
                                        'avatar_index': widget.avatarIndex,
                                      },
                                ),
                              ),
                            );
                            _loadLiveStats();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildQuickToolCard(
                          icon: Icons.sports_esports_rounded,
                          iconColor: AppColors.subjectMath,
                          iconBg: AppColors.subjectMathBg,
                          title: tr(context, 'brain_break'),
                          subtitle: tr(context, 'focus_games'),
                          onTap: () async {
                            await Navigator.of(context).push(BrainBreakMenu.route());
                            _loadLiveStats();
                          },
                        ),
                      ),
                    ],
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

  Widget _buildGoalChip(String label, bool done) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(done ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 13,
              color: done ? AppColors.lavenderSoft : Colors.white54,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: done ? Colors.white : Colors.white70,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickToolCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ThreeDIconBadge(
                    icon: icon,
                    baseColor: iconColor,
                    size: 42,
                    iconSize: 21,
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.lavenderSurface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: AppColors.primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ThreeDIconBadge(
                icon: icon,
                baseColor: color,
                size: 42,
                iconSize: 21,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wideToolTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              ThreeDIconBadge(
                icon: icon,
                baseColor: color,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.textSubtle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
