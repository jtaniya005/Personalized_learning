import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/mock_data.dart';
import '../models/static_curriculum.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/empty_state.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import 'cheat_sheet_screen.dart';
import 'flashcards_screen.dart';
import 'pomodoro_screen.dart';
import 'quiz_screen.dart';

class ProgressScreen extends StatefulWidget {
  final int initialTab;

  const ProgressScreen({
    super.key,
    this.initialTab = 0,
  });

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late int _selectedTab = widget.initialTab.clamp(0, 2); // 0: Overview, 1: Chapters, 2: Quiz Marks
  bool _isLoading = true;

  ProgressSummary _summary = const ProgressSummary();
  List<DayActivity> _weekDays = defaultEmptyWeekActivity;
  List<SubjectProgressItem> _subjects = [];
  List<Map<String, dynamic>> _weakChapters = [];
  List<Map<String, dynamic>> _marksheetHistory = [];
  List<Map<String, dynamic>> _mergedQuizMarks = [];
  Map<String, dynamic>? _quizLeaderboard;

  // Merged Learn -> Subjects & Chapters interactive study tracker
  List<Map<String, dynamic>> _subjectChapters = [];
  String _selectedSubjectFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadLiveProgress();
  }

  Future<List<Map<String, dynamic>>> _readLocalQuizAttempts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('local_recent_quiz_attempts_v1');
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _loadLiveProgress() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      LearningApiService.getProgressSummary(),
      LearningApiService.getWeeklyActivity(),
      LearningApiService.getSubjectProgress(),
      LearningApiService.getWeakChapters(),
      LearningApiService.getSubjectsAndPlan(),
      _readLocalQuizAttempts(),
      LearningApiService.getClassQuizLeaderboard(),
    ]);

    if (!mounted) return;
    final summary = results[0] as ProgressSummary?;
    final days = results[1] as List<DayActivity>;
    final subjMap = results[2] as Map<String, dynamic>?;
    final weakChaps = results[3] as List<Map<String, dynamic>>;
    final planData = results[4] as Map<String, dynamic>?;
    final localAttempts = results[5] as List<Map<String, dynamic>>;
    final quizLeaderboard = results[6] as Map<String, dynamic>?;

    final rawSubs = (subjMap?['subjects'] as List?) ?? [];
    final rawHistory = (subjMap?['marksheet_history'] as List?) ?? [];

    // Build complete subject + chapter checklist using full static NCERT chapters
    // merged with any saved backend chapter progress
    final parsedSubjectGroups = <Map<String, dynamic>>[];
    final user = AuthService.currentUser;
    final cls = (user?['student_class'] as num?)?.toInt() ?? 10;
    final stream = user?['stream']?.toString();
    final apiSubs = ((planData?['subjects'] as List?) ?? []).whereType<Map<String, dynamic>>().toList();
    final enrolled = ((user?['subjects'] as List?) ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final subjectEntries = <({String name, bool isWeak, List<Map<String, dynamic>> apiChaps})>[];
    if (apiSubs.isNotEmpty) {
      for (final s in apiSubs) {
        final sName = (s['name'] ?? '').toString().trim();
        if (sName.isEmpty) continue;
        subjectEntries.add((
          name: sName,
          isWeak: s['is_weak'] == true,
          apiChaps: ((s['chapters'] as List?) ?? []).whereType<Map<String, dynamic>>().toList(),
        ));
      }
    } else {
      final subs = enrolled.isNotEmpty
          ? enrolled
          : StaticCurriculum.defaultSubjects(studentClass: cls, stream: stream);
      for (final sName in subs) {
        subjectEntries.add((name: sName, isWeak: false, apiChaps: const []));
      }
    }

    for (final entry in subjectEntries) {
      final sName = entry.name;
      final canon = StaticCurriculum.canonicalSubject(sName);
      final staticTitles = StaticCurriculum.getChapters(cls, sName);
      final hasOfficialStatic = (cls == 12
              ? StaticCurriculum.class12Chapters.containsKey(canon)
              : StaticCurriculum.class10Chapters.containsKey(canon)) ||
          StaticCurriculum.class12Chapters.containsKey(canon) ||
          StaticCurriculum.class10Chapters.containsKey(canon);

      final apiByTitle = <String, Map<String, dynamic>>{};
      for (final ch in entry.apiChaps) {
        final t = (ch['title'] ?? '').toString().trim().toLowerCase();
        if (t.isNotEmpty) apiByTitle[t] = ch;
      }

      final chaps = <Map<String, dynamic>>[];
      if (hasOfficialStatic && staticTitles.isNotEmpty) {
        for (int i = 0; i < staticTitles.length; i++) {
          final title = staticTitles[i];
          final existing = apiByTitle[title.toLowerCase()];
          final slug = '${sName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}_${i + 1}';
          chaps.add({
            'id': (existing?['id'] ?? 'c${cls}_$slug').toString(),
            'subject': sName,
            'title': title,
            'hours': (existing?['hours'] ?? '1.5h').toString(),
            'topics': existing != null && ((existing['topics'] as List?)?.isNotEmpty ?? false)
                ? (existing['topics'] as List).map((e) => e.toString()).join(' · ')
                : 'NCERT Class $cls • Chapter ${i + 1}',
            'progress_percent': existing != null
                ? (((existing['progress_percent'] as num?)?.toDouble() ??
                        (((existing['progress'] as num?)?.toDouble() ?? 0.0) * 100.0))
                    .clamp(0.0, 100.0))
                : 0.0,
            'is_weak': existing?['is_weak'] == true || entry.isWeak,
          });
        }
      } else if (entry.apiChaps.isNotEmpty) {
        for (final ch in entry.apiChaps) {
          chaps.add({
            'id': (ch['id'] ?? '').toString(),
            'subject': sName,
            'title': (ch['title'] ?? '').toString(),
            'hours': (ch['hours'] ?? '1.5h').toString(),
            'topics': ((ch['topics'] as List?) ?? []).map((e) => e.toString()).join(' · '),
            'progress_percent': ((ch['progress_percent'] as num?)?.toDouble() ??
                    (((ch['progress'] as num?)?.toDouble() ?? 0.0) * 100.0))
                .clamp(0.0, 100.0),
            'is_weak': ch['is_weak'] == true || entry.isWeak,
          });
        }
      } else {
        for (int i = 0; i < staticTitles.length; i++) {
          chaps.add({
            'id': 'c${cls}_${sName.toLowerCase().replaceAll(' ', '_')}_${i + 1}',
            'subject': sName,
            'title': staticTitles[i],
            'hours': '1.5h',
            'topics': 'Key definitions, formulas & Board PYQs',
            'progress_percent': 0.0,
            'is_weak': entry.isWeak,
          });
        }
      }

      parsedSubjectGroups.add({
        'name': sName,
        'is_weak': entry.isWeak,
        'chapters': chaps,
      });
    }

    // Merge server quiz marks + local quiz attempts (prefer server when present)
    final serverTests = (summary?.recentTests ?? []).cast<Map<String, dynamic>>();
    final mergedTests = <Map<String, dynamic>>[...serverTests];
    if (mergedTests.isEmpty && localAttempts.isNotEmpty) {
      mergedTests.addAll(localAttempts);
    } else if (localAttempts.isNotEmpty) {
      // Include any recent local attempt not yet synced to server
      for (final loc in localAttempts) {
        final alreadyOnServer = mergedTests.any((st) =>
            (st['subject'] ?? '').toString().toLowerCase() ==
                (loc['subject'] ?? '').toString().toLowerCase() &&
            (st['chapter'] ?? '').toString().toLowerCase() ==
                (loc['chapter'] ?? '').toString().toLowerCase() &&
            st['correct'] == loc['correct'] &&
            st['total'] == loc['total']);
        if (!alreadyOnServer) {
          mergedTests.add(loc);
        }
      }
    }

    setState(() {
      if (summary != null) _summary = summary;
      if (days.isNotEmpty) _weekDays = days;
      _subjects = rawSubs
          .whereType<Map<String, dynamic>>()
          .map(SubjectProgressItem.fromJson)
          .toList();
      _marksheetHistory = rawHistory.whereType<Map<String, dynamic>>().toList();
      _weakChapters = weakChaps;
      _subjectChapters = parsedSubjectGroups;
      _mergedQuizMarks = mergedTests;
      _quizLeaderboard = quizLeaderboard;
      _isLoading = false;
    });
  }

  Future<void> _setChapterProgress(
    Map<String, dynamic> ch,
    double nextPercent,
  ) async {
    final prev = (ch['progress_percent'] as num?)?.toDouble() ?? 0.0;
    setState(() {
      ch['progress_percent'] = nextPercent;
    });

    final ok = await LearningApiService.updateChapterProgress(
      chapterId: (ch['id'] ?? '').toString(),
      subject: (ch['subject'] ?? 'General').toString(),
      chapterTitle: (ch['title'] ?? '').toString(),
      progressPercent: nextPercent,
      isWeak: ch['is_weak'] == true,
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primaryAction,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(
            nextPercent >= 100
                ? 'Marked "${ch['title']}" as Completed (+20 XP)!'
                : 'Updated "${ch['title']}" progress to ${nextPercent.round()}%',
            style: GoogleFonts.inter(color: Colors.white),
          ),
        ),
      );
    } else {
      // Keep UI updated locally even if offline, just show subtle note if needed
      if (prev == nextPercent) return;
    }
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
                                'Syllabus tracker, quiz marks • ${_summary.xpPoints} XP • ${_summary.streakDays}d streak',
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

            // Segmented Tabs: Overview | Chapters | Quiz Marks
            SegmentedPillTab(
              tabs: const [
                'Overview',
                'Chapters',
                'Quiz Marks',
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
              ..._buildChaptersAndSubjectsTab()
            else
              ..._buildQuizMarksTab(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOverviewTab() {
    final maxY = (_weekDays.fold<int>(30, (m, d) => d.minutes > m ? d.minutes : m) + 15).toDouble();
    final totalChaps = _subjectChapters.fold<int>(
      0,
      (sum, g) => sum + ((g['chapters'] as List?)?.length ?? 0),
    );
    final completedChaps = _subjectChapters.fold<int>(
      0,
      (sum, g) =>
          sum +
          ((g['chapters'] as List?) ?? [])
              .where((c) => ((c['progress_percent'] as num?)?.toDouble() ?? 0) >= 100)
              .length,
    );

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
            _kpiCard('Chapters', '$completedChaps/$totalChaps', Icons.check_circle_rounded, AppColors.primaryAction),
            const SizedBox(width: 10),
            _kpiCard('Quizzes', '${_mergedQuizMarks.length}', Icons.quiz_rounded, AppColors.marigoldDeep),
            const SizedBox(width: 10),
            _kpiCard('Total XP', '${_summary.xpPoints}', Icons.bolt_rounded, AppColors.successText),
          ],
        ),
      ),
      if (_quizLeaderboard != null || _summary.classRank != null) ...[
        const SizedBox(height: 12),
        _buildClassRankBanner(),
      ],
      const SizedBox(height: 18),

      // Recent Quiz Marks Quick Preview on Overview
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Recent Quiz Marks',
            style: GoogleFonts.poppins(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textDark),
          ),
          TextButton(
            onPressed: () => setState(() => _selectedTab = 2),
            child: Text(
              'View All →',
              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryText),
            ),
          ),
        ],
      ),
      if (_mergedQuizMarks.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              ThreeDIconBadge.bolt(size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Take a chapter quiz to see your marks & score breakdown right here.',
                  style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
                  _loadLiveProgress();
                },
                child: const Text('Start Quiz'),
              ),
            ],
          ),
        )
      else
        ..._mergedQuizMarks.take(3).map(_buildQuizMarkRow),

      const SizedBox(height: 16),

      // Syllabus Chapters Quick CTA
      GestureDetector(
        onTap: () => setState(() => _selectedTab = 1),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.lavenderTint,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderHighlight),
          ),
          child: Row(
            children: [
              const ThreeDIconBadge(
                icon: Icons.menu_book_rounded,
                baseColor: AppColors.deepLavender,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Track Chapters You Have Studied',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      '$completedChaps of $totalChaps chapters completed · Tap to mark progress',
                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.primaryText),
            ],
          ),
        ),
      ),

      // Weak Chapters to Focus
      if (_weakChapters.isNotEmpty) ...[
        const SizedBox(height: 18),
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
                    onPressed: () async {
                      await Navigator.of(context).push(
                        FadeSlidePageRoute(
                          page: QuizScreen(
                            initialSubject: (w['subject'] ?? 'Science').toString(),
                            initialChapter: (w['chapter'] ?? 'Core Revision').toString(),
                          ),
                        ),
                      );
                      _loadLiveProgress();
                    },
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

  /// Merged Learn + Subjects Tab: Students see all enrolled subjects, expand chapters,
  /// and mark chapters as Studied / 50% / Done directly inside Progress!
  List<Widget> _buildChaptersAndSubjectsTab() {
    final subjectNames = ['All', ..._subjectChapters.map((g) => g['name'].toString())];
    if (!subjectNames.contains(_selectedSubjectFilter)) {
      _selectedSubjectFilter = 'All';
    }

    final visibleGroups = _selectedSubjectFilter == 'All'
        ? _subjectChapters
        : _subjectChapters.where((g) => g['name'] == _selectedSubjectFilter).toList();

    final allChaps = _subjectChapters
        .expand((g) => (g['chapters'] as List).cast<Map<String, dynamic>>())
        .toList();
    final overallPct = allChaps.isEmpty
        ? 0.0
        : allChaps.fold<double>(
              0.0,
              (s, c) => s + ((c['progress_percent'] as num?)?.toDouble() ?? 0.0),
            ) /
            allChaps.length;

    return [
      // Overall Syllabus Mastery Banner
      LavenderHeroBanner(
        padding: const EdgeInsets.all(18),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Syllabus Completion',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${overallPct.round()}%',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.creamPeach,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Check off chapters as you finish studying them — progress saves straight to your profile.',
              style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withOpacity(0.88)),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (overallPct / 100.0).clamp(0.0, 1.0),
                minHeight: 8,
                color: AppColors.creamPeach,
                backgroundColor: Colors.white.withOpacity(0.22),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),

      // Subject Filter Chips
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: subjectNames.map((name) {
            final sel = _selectedSubjectFilter == name;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LavenderChoiceChip(
                label: name,
                selected: sel,
                onTap: () => setState(() => _selectedSubjectFilter = name),
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 14),

      // Subject Cards with Interactive Chapter Checklists
      if (visibleGroups.isEmpty)
        const EmptyState(
          icon: Icons.auto_stories_rounded,
          title: 'No Subjects Found',
          message: 'Add your subjects in Profile Settings to track chapters here.',
        )
      else
        ...visibleGroups.map((group) {
          final subjName = group['name'].toString();
          final chaps = (group['chapters'] as List).cast<Map<String, dynamic>>();
          final isWeak = group['is_weak'] == true;
          final doneCount = chaps
              .where((c) => ((c['progress_percent'] as num?)?.toDouble() ?? 0) >= 100)
              .length;
          final subjAvg = chaps.isEmpty
              ? 0.0
              : chaps.fold<double>(
                    0.0,
                    (s, c) => s + ((c['progress_percent'] as num?)?.toDouble() ?? 0.0),
                  ) /
                  chaps.length;

          // Match subject stats from _subjects if available
          final matchedStat = _subjects.cast<SubjectProgressItem?>().firstWhere(
                (item) => item != null && item.subject.toLowerCase() == subjName.toLowerCase(),
                orElse: () => null,
              );

          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.paperCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isWeak ? AppColors.marigoldDeep.withOpacity(0.45) : AppColors.cardBorder,
              ),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subjName,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            '$doneCount/${chaps.length} chapters done'
                            '${matchedStat != null ? ' • ${matchedStat.quizCount} quizzes' : ''}',
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: (subjAvg >= 80 ? AppColors.successText : AppColors.primaryText)
                            .withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${subjAvg.round()}%',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: subjAvg >= 80 ? AppColors.successText : AppColors.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (subjAvg / 100.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.lavenderTint,
                    color: subjAvg >= 80 ? AppColors.successText : AppColors.primaryAction,
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: AppColors.rule),
                const SizedBox(height: 8),

                // Chapter rows with checkbox + 50% / Done controls + quick study actions
                for (final ch in chaps) _buildChapterChecklistTile(ch),
              ],
            ),
          );
        }),

      // Term Marksheet History Comparison
      if (_marksheetHistory.isNotEmpty) ...[
        const SizedBox(height: 12),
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

  Widget _buildChapterChecklistTile(Map<String, dynamic> ch) {
    final pct = (ch['progress_percent'] as num?)?.toDouble() ?? 0.0;
    final isDone = pct >= 100.0;
    final subject = ch['subject'].toString();
    final title = ch['title'].toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDone ? AppColors.successBg.withOpacity(0.55) : AppColors.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDone ? AppColors.successText.withOpacity(0.35) : AppColors.rule,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _setChapterProgress(ch, isDone ? 0.0 : 100.0),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isDone ? AppColors.successText : AppColors.paperCard,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isDone ? AppColors.successText : AppColors.borderHighlight,
                      width: 1.6,
                    ),
                  ),
                  child: isDone
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if ((ch['topics'] ?? '').toString().isNotEmpty)
                      Text(
                        ch['topics'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Quick progress toggle pill: 0% -> 50% -> 100%
              GestureDetector(
                onTap: () {
                  final next = pct < 50 ? 50.0 : (pct < 100 ? 100.0 : 0.0);
                  _setChapterProgress(ch, next);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDone
                        ? AppColors.successBg
                        : (pct >= 50 ? AppColors.creamPeach.withOpacity(0.6) : AppColors.lavenderTint),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isDone ? 'Done' : '${pct.round()}%',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDone
                          ? AppColors.successText
                          : (pct >= 50 ? AppColors.marigoldDeep : AppColors.primaryText),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _miniChapterAction(
                icon: Icons.bolt_rounded,
                label: 'Quiz',
                onTap: () async {
                  await Navigator.of(context).push(
                    FadeSlidePageRoute(
                      page: QuizScreen(initialSubject: subject, initialChapter: title),
                    ),
                  );
                  _loadLiveProgress();
                },
              ),
              const SizedBox(width: 6),
              _miniChapterAction(
                icon: Icons.style_rounded,
                label: 'Cards',
                onTap: () => Navigator.of(context).push(
                  FadeSlidePageRoute(
                    page: FlashcardsScreen(initialSubject: subject, initialChapter: title),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _miniChapterAction(
                icon: Icons.picture_as_pdf_rounded,
                label: 'Sheet',
                onTap: () => Navigator.of(context).push(
                  FadeSlidePageRoute(
                    page: CheatSheetScreen(initialSubject: subject, initialChapter: title),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniChapterAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppColors.primaryText),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizMarkRow(Map<String, dynamic> t) {
    final pct = (t['score_percent'] as num?)?.toDouble() ?? 0;
    final correct = (t['correct'] as num?)?.toInt() ?? 0;
    final total = (t['total'] as num?)?.toInt() ?? 5;
    final passed = pct >= 60;
    final subject = (t['subject'] ?? 'Subject').toString();
    final chapter = (t['chapter'] ?? 'Chapter Quiz').toString();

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
        children: [
          ThreeDIconBadge(
            icon: passed ? Icons.emoji_events_rounded : Icons.quiz_rounded,
            baseColor: passed ? AppColors.successText : AppColors.marigoldDeep,
            size: 38,
            iconSize: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$subject • $chapter',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Marks: $correct / $total',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: passed ? AppColors.successBg : AppColors.marigoldDeep.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${pct.round()}%',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: passed ? AppColors.successText : AppColors.marigoldDeep,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () async {
                  await Navigator.of(context).push(
                    FadeSlidePageRoute(
                      page: QuizScreen(initialSubject: subject, initialChapter: chapter),
                    ),
                  );
                  _loadLiveProgress();
                },
                child: Text(
                  'Retake',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildQuizMarksTab() {
    final tests = _mergedQuizMarks;
    final quizCount = tests.length > _summary.quizzesTaken ? tests.length : _summary.quizzesTaken;
    final avgPct = tests.isNotEmpty
        ? double.parse(
            (tests.fold<double>(0.0, (s, t) => s + ((t['score_percent'] as num?)?.toDouble() ?? 0.0)) /
                    tests.length)
                .toStringAsFixed(1),
          )
        : _summary.averageQuizScore;

    return [
      LavenderCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(
              children: [
                Text(
                  '$quizCount',
                  style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                ),
                Text('Quizzes Taken', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
            Container(width: 1, height: 34, color: AppColors.divider),
            Column(
              children: [
                Text(
                  '$avgPct%',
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
      if (_quizLeaderboard != null) ...[
        _buildClassQuizLeaderboardCard(),
        const SizedBox(height: 16),
      ],
      if (tests.isEmpty)
        EmptyState(
          icon: Icons.bolt_rounded,
          title: 'No Quiz Attempts Yet',
          message: 'Attempt a chapter quiz to see your marks, score percentage & revision insights here.',
          buttonText: 'Take Your First AI Quiz',
          onAction: () async {
            await Navigator.of(context).push(FadeSlidePageRoute(page: const QuizScreen()));
            _loadLiveProgress();
          },
        )
      else
        ...tests.map(_buildQuizMarkRow),
    ];
  }

  Widget _buildClassRankBanner() {
    final lb = _quizLeaderboard;
    final cls = (lb?['student_class'] as num?)?.toInt() ??
        (AuthService.currentUser?['student_class'] as num?)?.toInt() ??
        10;
    final myRank = (lb?['my_rank'] as num?)?.toInt() ?? _summary.classRank;
    final attempters =
        (lb?['quiz_attempters_count'] as num?)?.toInt() ?? _summary.quizAttemptersCount;
    final totalInClass =
        (lb?['total_class_students'] as num?)?.toInt() ?? _summary.totalClassStudents;

    final rankLabel = myRank != null ? 'Class $cls Rank #$myRank' : 'Class $cls Quiz Rank';
    final subtitle = myRank != null
        ? 'Ranked #$myRank out of $attempters quiz attempters ($totalInClass in Class $cls)'
        : (attempters > 0
            ? 'Attempt an AI quiz to get ranked among $attempters classmates'
            : 'Be the first in Class $cls to attempt an AI quiz!');

    return GestureDetector(
      onTap: () => setState(() => _selectedTab = 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderHighlight),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            const ThreeDIconBadge(
              icon: Icons.emoji_events_rounded,
              baseColor: AppColors.marigoldDeep,
              size: 40,
              iconSize: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rankLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(fontSize: 11.8, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 15, color: AppColors.primaryText),
          ],
        ),
      ),
    );
  }

  Widget _buildClassQuizLeaderboardCard() {
    final lb = _quizLeaderboard!;
    final cls = (lb['student_class'] as num?)?.toInt() ?? 10;
    final totalStudents = (lb['total_class_students'] as num?)?.toInt() ?? 0;
    final attempters = (lb['quiz_attempters_count'] as num?)?.toInt() ?? 0;
    final myRank = (lb['my_rank'] as num?)?.toInt();
    final rows = ((lb['leaderboard'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paperCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ThreeDIconBadge(
                icon: Icons.emoji_events_rounded,
                baseColor: AppColors.marigoldDeep,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Class $cls AI Quiz Ranking',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      '$attempters of $totalStudents Class $cls students attempted quizzes',
                      style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: myRank != null ? AppColors.lavenderTint : AppColors.paper,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: myRank != null ? AppColors.borderHighlight : AppColors.rule,
                  ),
                ),
                child: Text(
                  myRank != null ? 'Rank #$myRank' : 'Unranked',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: myRank != null ? AppColors.primaryText : AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Text(
              'No students in Class $cls have attempted an AI quiz yet. Attempt a quiz to claim Rank #1!',
              style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
            )
          else
            ...rows.map((entry) {
              final rank = (entry['rank'] as num?)?.toInt() ?? 0;
              final name = (entry['name'] ?? 'Student').toString();
              final isMe = entry['is_current_user'] == true;
              final avgScore =
                  (entry['average_score_percent'] as num?)?.toDouble() ?? 0.0;
              final correct = (entry['total_correct'] as num?)?.toInt() ?? 0;
              final totalQ = (entry['total_questions'] as num?)?.toInt() ?? 0;
              final quizzesTaken = (entry['quizzes_taken'] as num?)?.toInt() ?? 0;

              Color badgeColor = AppColors.lavenderTint;
              Color badgeText = AppColors.primaryText;
              if (rank == 1) {
                badgeColor = const Color(0xFFFFF3C4);
                badgeText = const Color(0xFFB45309);
              } else if (rank == 2) {
                badgeColor = const Color(0xFFE5E7EB);
                badgeText = const Color(0xFF374151);
              } else if (rank == 3) {
                badgeColor = const Color(0xFFFDE6D8);
                badgeText = const Color(0xFF9A3412);
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isMe ? AppColors.lavenderTint : AppColors.paper,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isMe ? AppColors.borderHighlight : AppColors.rule,
                    width: isMe ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '#$rank',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: badgeText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMe ? '$name (You)' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: isMe ? FontWeight.w700 : FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            '$correct/$totalQ marks • $quizzesTaken ${quizzesTaken == 1 ? 'quiz' : 'quizzes'}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${avgScore.round()}%',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.successText,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
