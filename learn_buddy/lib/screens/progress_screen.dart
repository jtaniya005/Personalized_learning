import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/mock_data.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/empty_state.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';
import '../services/learning_api_service.dart';
import 'pomodoro_screen.dart';
import 'quiz_screen.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _selectedTab = 0; // 0: Overview, 1: Subjects, 2: Tests
  bool _isLoading = true;

  ProgressSummary _summary = const ProgressSummary();
  List<DayActivity> _weekDays = defaultEmptyWeekActivity;
  List<SubjectProgressItem> _subjects = [];
  List<Map<String, dynamic>> _weakChapters = [];
  List<Map<String, dynamic>> _marksheetHistory = [];

  @override
  void initState() {
    super.initState();
    _loadLiveProgress();
  }

  Future<void> _loadLiveProgress() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      LearningApiService.getProgressSummary(),
      LearningApiService.getWeeklyActivity(),
      LearningApiService.getSubjectProgress(),
      LearningApiService.getWeakChapters(),
    ]);

    if (!mounted) return;
    final summary = results[0] as ProgressSummary?;
    final days = results[1] as List<DayActivity>;
    final subjMap = results[2] as Map<String, dynamic>?;
    final weakChaps = results[3] as List<Map<String, dynamic>>;

    final rawSubs = (subjMap?['subjects'] as List?) ?? [];
    final rawHistory = (subjMap?['marksheet_history'] as List?) ?? [];

    setState(() {
      if (summary != null) _summary = summary;
      if (days.isNotEmpty) _weekDays = days;
      _subjects = rawSubs
          .whereType<Map<String, dynamic>>()
          .map(SubjectProgressItem.fromJson)
          .toList();
      _marksheetHistory = rawHistory.whereType<Map<String, dynamic>>().toList();
      _weakChapters = weakChaps;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: RefreshIndicator(
        onRefresh: _loadLiveProgress,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            // Header
            FadeSlideIn(
              index: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (canPop) ...[
                          IconButton(
                            icon: Icon(Icons.arrow_back_rounded, color: AppColors.textDark),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 2),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(context, 'my_learning'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                              Text(
                                'Live study analytics • ${_summary.xpPoints} XP • ${_summary.streakDays}d streak',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Log Focus Session',
                    style: IconButton.styleFrom(backgroundColor: AppColors.lavenderTint),
                    icon: Icon(Icons.timer_rounded, color: AppColors.primaryAction),
                    onPressed: () async {
                      await Navigator.of(context).push(FadeSlidePageRoute(page: const PomodoroScreen()));
                      _loadLiveProgress();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Segmented Tabs
            SegmentedPillTab(
              tabs: [
                tr(context, 'tab_overview'),
                tr(context, 'tab_subjects'),
                tr(context, 'tab_tests'),
              ],
              selectedIndex: _selectedTab,
              onTabSelected: (idx) => setState(() => _selectedTab = idx),
            ),
            const SizedBox(height: 18),

            if (_isLoading)
              const ShimmerListSkeleton(itemCount: 3, itemHeight: 92)
            else if (_selectedTab == 0)
              ..._buildOverviewTab()
            else if (_selectedTab == 1)
              ..._buildSubjectsTab()
            else
              ..._buildTestsTab(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOverviewTab() {
    final maxY = (_weekDays.fold<int>(30, (m, d) => d.minutes > m ? d.minutes : m) + 15).toDouble();

    return [
      // Live Weekly Study Time + fl_chart BarChart
      FadeSlideIn(
        index: 1,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder, width: 1.2),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, 'study_time'),
                        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
                      ),
                      Text(
                        '${_summary.thisWeekHours} hrs',
                        style: GoogleFonts.poppins(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${_summary.growthPercent >= 0 ? '+' : ''}${_summary.growthPercent}% vs last wk',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.successText,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 175,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => AppColors.deepLavender,
                        tooltipRoundedRadius: 10,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final day = _weekDays[group.x.toInt()];
                          return BarTooltipItem(
                            '${day.label}: ${rod.toY.round()}m',
                            GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: (maxY / 3).clamp(10, 60),
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: AppColors.divider.withOpacity(0.55),
                        strokeWidth: 1,
                        dashArray: [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, meta) {
                            final idx = v.toInt();
                            if (idx < 0 || idx >= _weekDays.length) return const SizedBox.shrink();
                            final d = _weekDays[idx];
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                d.label,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: d.isToday ? FontWeight.w800 : FontWeight.w500,
                                  color: d.isToday ? AppColors.primaryText : AppColors.textMuted,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(_weekDays.length, (i) {
                      final d = _weekDays[i];
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: d.minutes.toDouble(),
                            width: 18,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                            gradient: d.isToday
                                ? AppColors.primaryGradient
                                : LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      AppColors.lavenderLight.withOpacity(0.75),
                                      AppColors.lavender.withOpacity(0.45),
                                    ],
                                  ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),

      // KPI Strip
      FadeSlideIn(
        index: 2,
        child: Row(
          children: [
            _kpiCard('Today', '${_summary.todayMinutes}/${_summary.dailyGoalMinutes}m', Icons.flag_rounded, AppColors.primaryAction),
            const SizedBox(width: 10),
            _kpiCard('Streak', '${_summary.streakDays} Days', Icons.local_fire_department_rounded, AppColors.marigoldDeep),
            const SizedBox(width: 10),
            _kpiCard('Total XP', '${_summary.xpPoints}', Icons.bolt_rounded, AppColors.successText),
          ],
        ),
      ),
      const SizedBox(height: 18),

      // Weak Chapters to Focus
      if (_weakChapters.isNotEmpty) ...[
        Text(
          'Weak Chapters & Focus Queue',
          style: GoogleFonts.poppins(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        const SizedBox(height: 10),
        ..._weakChapters.map(
          (w) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.marigoldDeep.withOpacity(0.42)),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              children: [
                const ThreeDIconBadge(
                  icon: Icons.priority_high_rounded,
                  baseColor: AppColors.marigoldDeep,
                  size: 36,
                  iconSize: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${w['subject']} • ${w['chapter']}',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark),
                      ),
                      Text(
                        (w['reason'] ?? '').toString(),
                        style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                AnimatedScalePress(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.lavenderTint,
                      foregroundColor: AppColors.primaryText,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      FadeSlidePageRoute(
                        page: QuizScreen(
                          initialSubject: (w['subject'] ?? 'Science').toString(),
                          initialChapter: (w['chapter'] ?? 'Core Revision').toString(),
                        ),
                      ),
                    ),
                    child: const Text('Practice'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
  }

  Widget _kpiCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.cardBorder),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          children: [
            ThreeDIconBadge(
              icon: icon,
              baseColor: color,
              size: 34,
              iconSize: 17,
              isCircle: true,
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark),
            ),
            Text(
              label,
              style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSubjectsTab() {
    return [
      if (_subjects.isEmpty)
        const EmptyState(
          icon: Icons.auto_stories_rounded,
          title: 'No Subject Activity Yet',
          message: 'Complete a Pomodoro focus session or AI Quiz to see live mastery across your subjects.',
        )
      else
        ..._subjects.map((s) {
          final col = s.isWeak
              ? AppColors.marigoldDeep
              : (s.masteryPercent >= 85 ? AppColors.successText : AppColors.primaryText);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        s.subject,
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textDark),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: col.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${s.tier} • ${s.masteryPercent.round()}%',
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: col),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${s.studyMinutes} mins studied  •  ${s.quizCount} quizzes taken',
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (s.masteryPercent / 100.0).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.lavenderTint,
                    color: col,
                  ),
                ),
              ],
            ),
          );
        }),

      // Term 1 vs Term 2 Marksheet History Comparison
      if (_marksheetHistory.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          'Marksheet Progress History (Term Comparison)',
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        const SizedBox(height: 10),
        ..._marksheetHistory.map(
          (snap) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (snap['term_label'] ?? 'Marksheet').toString(),
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark),
                    ),
                    Text(
                      (snap['category_title'] ?? '').toString(),
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
                Text(
                  '${snap['percentage'] ?? 0}%',
                  style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildTestsTab() {
    final tests = _summary.recentTests;
    return [
      LavenderCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Text(
                  '${_summary.quizzesTaken}',
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                ),
                Text('Quizzes Taken', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            Container(width: 1, height: 34, color: AppColors.divider),
            Column(
              children: [
                Text(
                  '${_summary.averageQuizScore}%',
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.successText),
                ),
                Text('Avg Quiz Score', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            Container(width: 1, height: 34, color: AppColors.divider),
            Column(
              children: [
                Text(
                  '${_summary.averageVivaScore}/10',
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.marigoldDeep),
                ),
                Text('Avg Oral Viva', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (tests.isEmpty)
        EmptyState(
          icon: Icons.bolt_rounded,
          title: 'No Quiz Attempts Yet',
          message: 'Test your chapter understanding with instant board-pattern MCQs and earn XP.',
          buttonText: 'Take Your First AI Quiz',
          onAction: () async {
            await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
            _loadLiveProgress();
          },
        )
      else
        ...tests.map(
          (t) {
            final pct = (t['score_percent'] as num?)?.toDouble() ?? 0;
            final passed = pct >= 60;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.paperCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.cardBorder),
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t['subject']} • ${t['chapter']}',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark),
                        ),
                        Text(
                          '${t['correct']}/${t['total']} correct',
                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: passed ? AppColors.successBg : AppColors.marigoldDeep.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${t['score_percent']}%',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: passed ? AppColors.successText : AppColors.marigoldDeep,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
    ];
  }
}
