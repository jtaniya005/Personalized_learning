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
import '../services/web_audio_helper.dart';
import '../services/learning_api_service.dart';
import 'study_material_screen.dart';
import 'ai_chat_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'student_details_screen.dart';
import 'games/brain_break_menu.dart';
import 'pomodoro_screen.dart';
import 'quiz_screen.dart';
import 'flashcards_screen.dart';
import 'cheat_sheet_screen.dart';
import 'career_roadmap_screen.dart';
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
  late int studentClass = widget.studentClass;
  late String studentName = widget.studentName;
  late int avatarIndex = widget.avatarIndex;

  @override
  void initState() {
    super.initState();
    _prewarmBackend();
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

  void _openAiChat() {
    Navigator.of(context).push(
      FadeSlidePageRoute(
        page: AiChatScreen(
          studentClass: studentClass,
          studentName: studentName,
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
        onSelectTab: (idx) => setState(() => navIndex = idx),
        onOpenSettings: _openSettings,
        onOpenAiChat: _openAiChat,
      ),
      const ProgressScreen(),
      StudyMaterialScreen(
        studentClass: studentClass,
        studentName: studentName,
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
            ? AnimatedScalePress(
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryAction.withOpacity(0.32),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _openAiChat,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.chat_bubble_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tr(context, 'ask_buddy'),
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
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
        icon: Icons.menu_book_outlined,
        activeIcon: Icons.menu_book_rounded,
        label: tr(context, 'nav_learn'),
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
        border: Border(top: BorderSide(color: AppColors.rule, width: 1)),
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

  @override
  void initState() {
    super.initState();
    _loadLiveStats();
  }

  Future<void> _loadLiveStats() async {
    final s = await LearningApiService.getProgressSummary();
    if (s != null && mounted) {
      setState(() => _summary = s);
    }
  }

  int _daysUntilBoardExam() {
    if (_summary.daysToExam != null) return _summary.daysToExam!;
    final targetStr = examTargetDateNotifier.value;
    final parsed = DateTime.tryParse(targetStr);
    if (parsed == null) return 60;
    final diff = parsed.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  List<Map<String, dynamic>> _subjects() => [
        {
          'name': 'Maths',
          'chapters': '12 chapters',
          'accuracy': 0.95,
          'icon': Icons.calculate_rounded,
          'color': AppColors.subjectMath,
          'bg': AppColors.subjectMathBg,
        },
        {
          'name': 'Physics',
          'chapters': '10 chapters',
          'accuracy': 0.72,
          'icon': Icons.science_rounded,
          'color': AppColors.subjectPhysics,
          'bg': AppColors.subjectPhysicsBg,
        },
        {
          'name': 'Chemistry',
          'chapters': '9 chapters',
          'accuracy': 0.68,
          'icon': Icons.biotech_rounded,
          'color': AppColors.subjectChemistry,
          'bg': AppColors.subjectChemistryBg,
        },
        {
          'name': 'English',
          'chapters': '8 chapters',
          'accuracy': 0.78,
          'icon': Icons.menu_book_rounded,
          'color': AppColors.subjectEnglish,
          'bg': AppColors.subjectEnglishBg,
        },
      ];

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
                  title: '12-Day Streak Active',
                  subtitle: 'Finish 1 more task today to keep your streak going.',
                  time: '2h ago',
                ),
                const SizedBox(height: 10),
                _buildNotificationItem(
                  icon: Icons.menu_book_rounded,
                  iconColor: AppColors.primaryText,
                  bg: AppColors.lavenderTint,
                  title: 'Chemistry Revision Ready',
                  subtitle: 'Quick flashcards are ready for Electrochemistry.',
                  time: '5h ago',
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
    final avatar = avatarOptions[widget.avatarIndex % avatarOptions.length];
    final subjects = _subjects();

    return Container(
      color: AppColors.paper,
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
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.lavenderTint,
                        border: Border.all(
                          color: AppColors.borderHighlight,
                          width: 1.4,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          avatar.icon,
                          size: 21,
                          color: AppColors.primaryText,
                        ),
                      ),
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

          const SizedBox(height: 16),

          // ── 1B. Live Board Exam Countdown & Daily Streak Strip ──
          FadeSlideIn(
            index: 1,
            child: ValueListenableBuilder<String>(
              valueListenable: examTargetDateNotifier,
              builder: (context, _, __) {
                final daysLeft = _daysUntilBoardExam();
                return Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.paperCard,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.rule),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: AppColors.lavenderTint,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.event_available_rounded,
                                  color: AppColors.primaryAction, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$daysLeft Days',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: AppColors.textDark)),
                                  Text('Board Countdown',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                          fontSize: 11, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                          ],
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
                          border: Border.all(color: AppColors.rule),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: AppColors.marigoldDeep.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.bolt_rounded,
                                  color: AppColors.marigoldDeep, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${_summary.xpPoints} XP',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: AppColors.textDark)),
                                  Text('${_summary.todayMinutes}/${_summary.dailyGoalMinutes}m Today',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                          fontSize: 11, color: AppColors.textMuted)),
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

          const SizedBox(height: 16),

          // ── 1C. Smart AI Study Tools Grid (Pomodoro, Viva, Flashcards, Cheat Sheet, Quiz, Careers) ──
          FadeSlideIn(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Study Tools',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.08,
                  children: [
                    _toolTile(
                      icon: Icons.timer_rounded,
                      label: 'Pomodoro',
                      color: AppColors.deepLavender,
                      onTap: () async {
                        await Navigator.of(context).push(FadeSlidePageRoute(page: const PomodoroScreen()));
                        _loadLiveStats();
                      },
                    ),
                    _toolTile(
                      icon: Icons.record_voice_over_rounded,
                      label: 'Oral Viva',
                      color: AppColors.marigoldDeep,
                      onTap: () => Navigator.of(context).push(FadeSlidePageRoute(page: const VivaScreen())),
                    ),
                    _toolTile(
                      icon: Icons.style_rounded,
                      label: 'Flashcards',
                      color: AppColors.lavender,
                      onTap: () => Navigator.of(context).push(FadeSlidePageRoute(page: const FlashcardsScreen())),
                    ),
                    _toolTile(
                      icon: Icons.picture_as_pdf_rounded,
                      label: 'Cheat Sheet',
                      color: Colors.teal,
                      onTap: () => Navigator.of(context).push(FadeSlidePageRoute(page: const CheatSheetScreen())),
                    ),
                    _toolTile(
                      icon: Icons.quiz_rounded,
                      label: 'AI Quiz',
                      color: Colors.indigo,
                      onTap: () async {
                        await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
                        _loadLiveStats();
                      },
                    ),
                    _toolTile(
                      icon: Icons.explore_rounded,
                      label: 'Careers',
                      color: Colors.green,
                      onTap: () => Navigator.of(context).push(FadeSlidePageRoute(page: const CareerRoadmapScreen())),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── 2. Today's Focus Card ──
          FadeSlideIn(
            index: 1,
            child: AnimatedScalePress(
              child: GestureDetector(
                onTap: () => widget.onSelectTab(1),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.deepLavender.withOpacity(0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        Positioned(
                          top: -36,
                          right: -28,
                          child: Container(
                            width: 132,
                            height: 132,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withOpacity(0.07),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: -44,
                          left: -24,
                          child: Container(
                            width: 118,
                            height: 118,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withOpacity(0.05),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr(context, 'todays_focus'),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withOpacity(0.76),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tr(context, 'goals_done'),
                                  style: GoogleFonts.poppins(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  tr(context, 'xp_level'),
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.lavenderSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedProgressRing(
                            progress: 0.75,
                            size: 74,
                            strokeWidth: 7,
                            progressColor: AppColors.lavenderSoft,
                            trackColor: Colors.white.withOpacity(0.18),
                            child: Text(
                              '75%',
                              style: GoogleFonts.poppins(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Divider(
                        height: 1,
                        color: Colors.white.withOpacity(0.14),
                      ),
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          _buildGoalChip('Vectors', true),
                          const SizedBox(width: 8),
                          _buildGoalChip('Gauss Law', true),
                          const SizedBox(width: 8),
                          _buildGoalChip('Chemistry', false),
                        ],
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
                      onTap: () => widget.onSelectTab(2),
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
                          onTap: () => widget.onSelectTab(2),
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
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        s['icon'] as IconData,
                                        color: color,
                                        size: 18,
                                      ),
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
                    onTap: () => widget.onSelectTab(2),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.rule),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.deepLavender.withOpacity(0.05),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.lavenderTint,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.menu_book_rounded,
                                    color: AppColors.primaryText,
                                    size: 22,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Vector & 3D Geometry',
                                      style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Maths · Chapter 10 · 64%',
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
                              value: 0.64,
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
                          onTap: () {
                            Navigator.of(context).push(
                              FadeSlidePageRoute(
                                page: StudentDetailsScreen(
                                  initialUser: {
                                    'name': widget.studentName,
                                    'student_class': widget.studentClass,
                                    'avatar_index': widget.avatarIndex,
                                  },
                                ),
                              ),
                            );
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
                          onTap: () {
                            Navigator.of(context).push(BrainBreakMenu.route());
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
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
    required Color color,
    required VoidCallback onTap,
  }) {
    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.rule),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
