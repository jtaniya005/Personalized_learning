import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import 'ai_chat_screen.dart';
import 'quiz_screen.dart';
import 'flashcards_screen.dart';
import 'cheat_sheet_screen.dart';
import 'pomodoro_screen.dart';
import 'career_roadmap_screen.dart';

class StudyMaterialScreen extends StatefulWidget {
  final int studentClass;
  final String studentName;

  const StudyMaterialScreen({
    super.key,
    this.studentClass = 10,
    this.studentName = 'Amit',
  });

  @override
  State<StudyMaterialScreen> createState() => _StudyMaterialScreenState();
}

class _StudyMaterialScreenState extends State<StudyMaterialScreen> {
  int _selectedFilter = 0;
  bool _isLoading = true;
  List<String> _filters = ['All Tasks'];
  List<Map<String, dynamic>> _tasks = [];
  List<String> _weakSubjects = [];
  Map<String, dynamic> _studyPlan = {};
  List<dynamic> _careerRecs = [];
  int _studentClass = 10;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  IconData _iconForSubject(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('math')) return Icons.calculate_outlined;
    if (s.contains('phy')) return Icons.science_outlined;
    if (s.contains('chem')) return Icons.biotech_outlined;
    if (s.contains('bio') || s.contains('sci')) return Icons.eco_outlined;
    if (s.contains('acc') || s.contains('eco') || s.contains('bus')) return Icons.account_balance_outlined;
    if (s.contains('comp')) return Icons.computer_rounded;
    return Icons.menu_book_rounded;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      LearningApiService.getSubjectsAndPlan(),
      AuthService.getProfile(),
    ]);

    final subjectResp = results[0];
    final profile = results[1];

    final loadedFilters = <String>['All Tasks'];
    final loadedTasks = <Map<String, dynamic>>[];

    final weak = <String>[
      ...((subjectResp?['weak_subjects'] as List?) ?? []).map((e) => e.toString()),
      ...((profile?['weak_subjects'] as List?) ?? []).map((e) => e.toString()),
    ].toSet().toList();

    final plan = (subjectResp?['study_plan'] as Map<String, dynamic>?) ??
        (profile?['study_plan'] as Map<String, dynamic>?) ??
        {};
    final cls = (subjectResp?['student_class'] as num?)?.toInt() ??
        (profile?['student_class'] as num?)?.toInt() ??
        10;

    final subjectsList = (subjectResp?['subjects'] as List?) ?? [];
    for (final s in subjectsList.whereType<Map<String, dynamic>>()) {
      final sName = (s['name'] ?? 'General').toString();
      if (!loadedFilters.contains(sName)) loadedFilters.add(sName);
      final chaps = (s['chapters'] as List?) ?? [];
      for (final ch in chaps.whereType<Map<String, dynamic>>()) {
        final topics = ((ch['topics'] as List?) ?? []).map((e) => e.toString()).join(' • ');
        loadedTasks.add({
          'id': (ch['id'] ?? '').toString(),
          'subject': sName,
          'title': (ch['title'] ?? '').toString(),
          'subtitle': topics.isNotEmpty ? topics : 'NCERT core revision & PYQs',
          'hours': (ch['hours'] ?? '1.5h').toString(),
          'weightage': (ch['weightage'] ?? 'High').toString(),
          'icon': _iconForSubject(sName),
          'isWeak': ch['is_weak'] == true || weak.any((w) => w.toLowerCase() == sName.toLowerCase()),
          'progress': ((ch['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
        });
      }
    }

    // Fallback using profile subjects if backend is temporarily offline
    if (loadedTasks.isEmpty) {
      final profileSubs = ((profile?['subjects'] as List?) ?? []).map((e) => e.toString()).toList();
      final fallbackSubs = profileSubs.isNotEmpty
          ? profileSubs
          : (cls == 10
              ? ['Mathematics', 'Science', 'Social Science', 'English']
              : ['Mathematics', 'Physics', 'Chemistry', 'English']);
      for (final sName in fallbackSubs) {
        if (!loadedFilters.contains(sName)) loadedFilters.add(sName);
        loadedTasks.add({
          'id': 'offline_${sName.toLowerCase()}',
          'subject': sName,
          'title': '$sName Core Chapters',
          'subtitle': 'NCERT solved examples, formulas & board PYQs',
          'hours': '1.5h',
          'weightage': weak.contains(sName) ? 'Priority Weak' : 'High',
          'icon': _iconForSubject(sName),
          'isWeak': weak.contains(sName),
          'progress': 0.25,
        });
      }
    }

    // Sort weak priority subjects to the top
    loadedTasks.sort((a, b) => (b['isWeak'] == true ? 1 : 0).compareTo(a['isWeak'] == true ? 1 : 0));

    if (!mounted) return;
    setState(() {
      _studentClass = cls;
      _filters = loadedFilters;
      _tasks = loadedTasks;
      _weakSubjects = weak;
      _studyPlan = plan;
      _careerRecs = (profile?['career_recommendations'] as List?) ?? [];
      if (_selectedFilter >= _filters.length) _selectedFilter = 0;
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> get _filteredTasks {
    if (_selectedFilter == 0 || _selectedFilter >= _filters.length) return _tasks;
    final target = _filters[_selectedFilter];
    return _tasks.where((t) => t['subject'] == target).toList();
  }

  double get _overallProgress {
    if (_tasks.isEmpty) return 0;
    final total = _tasks.fold<double>(0.0, (sum, t) => sum + (t['progress'] as double));
    return (total / _tasks.length).clamp(0.0, 1.0);
  }

  void _openTaskActions(Map<String, dynamic> task) {
    final subject = task['subject'] as String;
    final title = task['title'] as String;
    final chapterId = (task['id'] ?? '').toString();
    final progress = task['progress'] as double;
    final isDone = progress >= 1.0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
        decoration: BoxDecoration(
          color: AppColors.paperCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: AppColors.rule)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
<<<<<<< HEAD
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.rule,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$subject • ${task['hours']}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryAction,
                        ),
                      ),
                    ),
                    if (task['isWeak'] == true) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.marigoldDeep.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Weak Priority',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.marigoldDeep,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textDark),
                ),
                const SizedBox(height: 4),
                Text(
                  task['subtitle'] as String,
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
                ),
                const SizedBox(height: 18),

                // Smart Study Tools Grid
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _actionPill(
                      icon: Icons.style_rounded,
                      label: 'Flashcards',
                      color: AppColors.deepLavender,
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          FadeSlidePageRoute(page: FlashcardsScreen(initialSubject: subject, initialChapter: title)),
                        );
                      },
                    ),
                    _actionPill(
                      icon: Icons.picture_as_pdf_rounded,
                      label: 'Cheat Sheet PDF',
                      color: AppColors.marigoldDeep,
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          FadeSlidePageRoute(page: CheatSheetScreen(initialSubject: subject, initialChapter: title)),
                        );
                      },
                    ),
                    _actionPill(
                      icon: Icons.bolt_rounded,
                      label: 'Take Quiz',
                      color: AppColors.lavender,
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          FadeSlidePageRoute(page: QuizScreen(initialSubject: subject, initialChapter: title)),
                        );
                      },
                    ),
                    _actionPill(
                      icon: Icons.timer_rounded,
                      label: 'Focus 25m',
                      color: Colors.teal,
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          FadeSlidePageRoute(page: PomodoroScreen(initialSubject: subject, initialTopic: title)),
                        );
                      },
                    ),
                    _actionPill(
                      icon: Icons.auto_awesome_rounded,
                      label: 'Ask AI Buddy',
                      color: AppColors.primaryAction,
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          FadeSlidePageRoute(page: AiChatScreen(studentClass: _studentClass)),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDone ? AppColors.textMuted : Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final nextProg = isDone ? 0.25 : 1.0;
                      setState(() => task['progress'] = nextProg);
                      Navigator.pop(ctx);
                      if (chapterId.isNotEmpty) {
                        await LearningApiService.updateChapterProgress(
                          chapterId: chapterId,
                          subject: subject,
                          chapterTitle: title,
                          progressPercent: nextProg * 100,
                          isWeak: task['isWeak'] == true,
                        );
                      }
                    },
                    icon: Icon(isDone ? Icons.replay_rounded : Icons.check_circle_rounded),
                    label: Text(isDone ? 'Reopen Chapter' : 'Mark Chapter Completed'),
=======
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${task['subject']} • ${task['hours']}',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              task['title'] as String,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              task['subtitle'] as String,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 18),
            LavenderButton(
              label: isDone
                  ? tr(context, 'reset_progress')
                  : tr(context, 'mark_progress'),
              showArrow: false,
              height: 48,
              onTap: () {
                setState(() {
                  task['progress'] =
                      isDone ? 0.0 : (progress + 0.25).clamp(0.0, 1.0);
                });
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryText,
                  side: BorderSide(color: AppColors.borderHighlight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    FadeSlidePageRoute(
                      page: AiChatScreen(
                        studentClass: widget.studentClass,
                        studentName: widget.studentName,
                        initialPrompt:
                            'Explain ${task['title']} (${task['subject']}) in simple step-by-step points.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                label: Text(
                  tr(context, 'ask_about_topic'),
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionPill({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Text(label, style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

<<<<<<< HEAD
=======
  Widget _buildCareerTile(String title, String desc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderHighlight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            desc,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final dailyRoutine = ((_studyPlan['daily_routine'] as List?) ?? []).whereType<Map>().toList();

    return Scaffold(
      backgroundColor: AppColors.paper,
<<<<<<< HEAD
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
=======
      body: SafeArea(
        top: canPop,
        bottom: canPop,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
          children: [
            // Header
            FadeSlideIn(
              index: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Study Material • Class $_studentClass',
                          style: GoogleFonts.poppins(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        Text(
                          _weakSubjects.isNotEmpty
                              ? 'Priority focus: ${_weakSubjects.join(', ')}'
                              : 'Personalized NCERT roadmap & quick tools',
                          style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Career Roadmaps',
                    style: IconButton.styleFrom(backgroundColor: AppColors.lavenderTint),
                    icon: Icon(Icons.explore_rounded, color: AppColors.primaryAction),
                    onPressed: () {
                      Navigator.of(context).push(FadeSlidePageRoute(page: const CareerRoadmapScreen()));
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Progress Summary Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.deepLavender, AppColors.lavender]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Syllabus Completion',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white)),
                      Text('${(_overallProgress * 100).round()}%',
                          style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.creamPeach)),
                    ],
                  ),
<<<<<<< HEAD
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _overallProgress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(6),
                    backgroundColor: Colors.white.withOpacity(0.22),
                    color: AppColors.creamPeach,
                  ),
                  if (_careerRecs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(FadeSlidePageRoute(page: const CareerRoadmapScreen())),
=======
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, 'todays_schedule'),
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_tasks.length} ${tr(context, 'chapters_queued')}',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr(context, 'tap_to_log'),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    AnimatedProgressRing(
                      progress: _overallProgress,
                      size: 64,
                      strokeWidth: 6.5,
                      progressColor: AppColors.primaryAction,
                      trackColor: AppColors.paperCard,
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
                      child: Text(
                        '★ ${_careerRecs.length} Career Pathways matched to your marks → Explore',
                        style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withOpacity(0.95)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

<<<<<<< HEAD
            // Personalized Daily Study Plan Routine (from backend profile)
            if (dailyRoutine.isNotEmpty) ...[
              Text('Your AI Daily Routine',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.textDark)),
              const SizedBox(height: 8),
              ...dailyRoutine.take(3).map(
                    (slot) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.rule),
=======
            // ── Working Subject Filter Chips ──
            FadeSlideIn(
              index: 2,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: _filters.asMap().entries.map((entry) {
                    final isSelected = _selectedFilter == entry.key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: AnimatedScalePress(
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _selectedFilter = entry.key),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryAction
                                  : AppColors.paperCard,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryAction
                                    : AppColors.borderWarm,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: AppColors.lavender
                                            .withOpacity(0.28),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              entry.key == 0
                                  ? tr(context, 'all_tasks')
                                  : entry.value,
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ── Filtered Interactive Tasks List ──
            ...visibleTasks.asMap().entries.map((entry) {
              final idx = entry.key;
              final t = entry.value;
              final subjectName = (t['subject'] as String).toLowerCase();
              final (Color accent, Color accentBg) = subjectName.contains('phys')
                  ? (AppColors.subjectPhysics, AppColors.subjectPhysicsBg)
                  : subjectName.contains('chem')
                      ? (AppColors.subjectChemistry, AppColors.subjectChemistryBg)
                      : subjectName.contains('eng')
                          ? (AppColors.subjectEnglish, AppColors.subjectEnglishBg)
                          : (AppColors.subjectMath, AppColors.subjectMathBg);
              final progress = t['progress'] as double;
              final pct = (progress * 100).round();

              return FadeSlideIn(
                index: idx + 3,
                child: AnimatedScalePress(
                  child: GestureDetector(
                    onTap: () => _openTaskActions(t),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.cardBorder, width: 1.2),
                        boxShadow: AppColors.cardShadow,
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
                      ),
                      child: Row(
                        children: [
<<<<<<< HEAD
                          Icon(Icons.schedule_rounded, size: 16, color: AppColors.primaryAction),
                          const SizedBox(width: 8),
                          Text('${slot['time'] ?? ''}: ',
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.primaryAction)),
                          Expanded(
                            child: Text((slot['activity'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark)),
=======
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: accentBg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  t['icon'] as IconData,
                                  color: accent,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          t['subject'] as String,
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: accent,
                                          ),
                                        ),
                                        if (progress >= 1.0) ...[
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 14,
                                            color: AppColors.successText,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      t['title'] as String,
                                      style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      t['subtitle'] as String,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.2,
                                        color: AppColors.textMuted,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lavenderSurface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  t['hours'] as String,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    backgroundColor: accentBg,
                                    valueColor: AlwaysStoppedAnimation(
                                      progress >= 1.0
                                          ? AppColors.lightGreen
                                          : accent,
                                    ),
                                    minHeight: 6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '$pct%',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 12),
            ],

            // Dynamic Subject Filter Pills
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final active = _selectedFilter == i;
                  return ChoiceChip(
                    label: Text(_filters[i]),
                    selected: active,
                    selectedColor: AppColors.deepLavender,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : AppColors.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _selectedFilter = i),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: AppColors.deepLavender)),
              )
            else
              ..._filteredTasks.map((task) {
                final subject = task['subject'] as String;
                final title = task['title'] as String;
                final prog = task['progress'] as double;
                final isWeak = task['isWeak'] == true;

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.paperCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isWeak ? AppColors.marigoldDeep.withOpacity(0.55) : AppColors.rule,
                      width: isWeak ? 1.4 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => _openTaskActions(task),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isWeak ? AppColors.marigoldDeep.withOpacity(0.14) : AppColors.lavenderTint,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                task['icon'] as IconData,
                                color: isWeak ? AppColors.marigoldDeep : AppColors.primaryAction,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(subject,
                                          style: GoogleFonts.inter(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isWeak ? AppColors.marigoldDeep : AppColors.lavender)),
                                      const SizedBox(width: 6),
                                      Text('• ${task['hours']}',
                                          style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                                      if (isWeak) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.marigoldDeep.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text('Priority',
                                              style: GoogleFonts.inter(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.marigoldDeep)),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(title,
                                      style: GoogleFonts.poppins(
                                          fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                                  Text(task['subtitle'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            Text('${(prog * 100).round()}%',
                                style: GoogleFonts.poppins(
                                    fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.deepLavender)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: prog,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: AppColors.lavenderSoft,
                        color: isWeak ? AppColors.marigoldDeep : AppColors.deepLavender,
                      ),
                      const SizedBox(height: 10),
                      // Quick per-chapter Flashcards / Cheat Sheet / Quiz actions
                      Row(
                        children: [
                          _miniChapterBtn(
                            label: 'Flashcards',
                            icon: Icons.style_outlined,
                            onTap: () => Navigator.of(context).push(
                              FadeSlidePageRoute(page: FlashcardsScreen(initialSubject: subject, initialChapter: title)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _miniChapterBtn(
                            label: 'Cheat Sheet',
                            icon: Icons.picture_as_pdf_outlined,
                            onTap: () => Navigator.of(context).push(
                              FadeSlidePageRoute(page: CheatSheetScreen(initialSubject: subject, initialChapter: title)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _miniChapterBtn(
                            label: 'Quiz',
                            icon: Icons.bolt_rounded,
                            onTap: () => Navigator.of(context).push(
                              FadeSlidePageRoute(page: QuizScreen(initialSubject: subject, initialChapter: title)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
<<<<<<< HEAD
    );
  }

  Widget _miniChapterBtn({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.rule),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: AppColors.deepLavender),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
      ),
=======
>>>>>>> 5b4b61ea74326f8aa49f043681c43a9b8d25fb96
    );
  }
}
