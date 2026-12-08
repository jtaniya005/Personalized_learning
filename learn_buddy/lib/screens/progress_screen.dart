import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/mock_data.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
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
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator(color: AppColors.deepLavender)),
              )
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
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.rule, width: 1.2),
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
                    Text(tr(context, 'study_time'),
                        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted)),
                    Text(
                      '${_summary.thisWeekHours} hrs',
                      style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textDark),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${_summary.growthPercent >= 0 ? '+' : ''}${_summary.growthPercent}% vs last wk',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.green),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: const FlGridData(show: false),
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
                                color: d.isToday ? AppColors.deepLavender : AppColors.textMuted,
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
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                          color: d.isToday ? AppColors.deepLavender : AppColors.lavender.withOpacity(0.55),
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
      const SizedBox(height: 14),

      // KPI Strip
      Row(
        children: [
          _kpiCard('Today', '${_summary.todayMinutes}/${_summary.dailyGoalMinutes}m', Icons.flag_rounded, AppColors.deepLavender),
          const SizedBox(width: 10),
          _kpiCard('Streak', '${_summary.streakDays} Days', Icons.local_fire_department_rounded, AppColors.marigoldDeep),
          const SizedBox(width: 10),
          _kpiCard('Total XP', '${_summary.xpPoints}', Icons.bolt_rounded, Colors.green),
        ],
      ),
      const SizedBox(height: 18),

      // Weak Chapters to Focus
      if (_weakChapters.isNotEmpty) ...[
        Text('Weak Chapters & Focus Queue',
            style: GoogleFonts.poppins(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
        const SizedBox(height: 10),
        ..._weakChapters.map(
          (w) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.marigoldDeep.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.priority_high_rounded, color: AppColors.marigoldDeep),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${w['subject']} • ${w['chapter']}',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark)),
                      Text((w['reason'] ?? '').toString(),
                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                TextButton(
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
          border: Border.all(color: AppColors.rule),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark)),
            Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSubjectsTab() {
    return [
      if (_subjects.isEmpty)
        const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Complete a Pomodoro or Quiz to track subjects!')))
      else
        ..._subjects.map((s) {
          final col = s.isWeak ? AppColors.marigoldDeep : (s.masteryPercent >= 85 ? Colors.green : AppColors.deepLavender);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.rule),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.subject, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textDark)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: col.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
                      child: Text('${s.tier} • ${s.masteryPercent.round()}%',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: col)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('${s.studyMinutes} mins studied  •  ${s.quizCount} quizzes taken',
                    style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (s.masteryPercent / 100.0).clamp(0.0, 1.0),
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(5),
                  backgroundColor: AppColors.lavenderSoft,
                  color: col,
                ),
              ],
            ),
          );
        }),

      // Term 1 vs Term 2 Marksheet History Comparison
      if (_marksheetHistory.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Marksheet Progress History (Term Comparison)',
            style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
        const SizedBox(height: 10),
        ..._marksheetHistory.map(
          (snap) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.rule),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((snap['term_label'] ?? 'Marksheet').toString(),
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
                    Text((snap['category_title'] ?? '').toString(),
                        style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
                Text('${snap['percentage'] ?? 0}%',
                    style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.deepLavender)),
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
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.rule),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Text('${_summary.quizzesTaken}',
                    style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.deepLavender)),
                Text('Quizzes Taken', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            Column(
              children: [
                Text('${_summary.averageQuizScore}%',
                    style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.green)),
                Text('Avg Quiz Score', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            Column(
              children: [
                Text('${_summary.averageVivaScore}/10',
                    style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.marigoldDeep)),
                Text('Avg Oral Viva', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (tests.isEmpty)
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text('No quiz attempts recorded yet.', style: GoogleFonts.inter(color: AppColors.textMuted)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.deepLavender, foregroundColor: Colors.white),
                  onPressed: () async {
                    await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
                    _loadLiveProgress();
                  },
                  icon: const Icon(Icons.bolt_rounded),
                  label: const Text('Take Your First AI Quiz'),
                ),
              ],
            ),
          ),
        )
      else
        ...tests.map(
          (t) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.rule),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${t['subject']} • ${t['chapter']}',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark)),
                      Text('${t['correct']}/${t['total']} correct',
                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Text(
                  '${t['score_percent']}%',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: ((t['score_percent'] as num?)?.toDouble() ?? 0) >= 60 ? Colors.green : AppColors.marigoldDeep,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}
