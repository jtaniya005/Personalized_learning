import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';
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
    this.studentName = 'Student',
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
  late int _studentClass = widget.studentClass;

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
                      color: AppColors.primaryText,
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
                      color: AppColors.lavenderLight,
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
                      color: AppColors.subjectEnglish,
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
                      color: AppColors.primaryText,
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

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final dailyRoutine =
        (((_studyPlan['daily_schedule'] ?? _studyPlan['daily_routine']) as List?) ?? [])
            .whereType<Map>()
            .toList();

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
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
            FadeSlideIn(
              index: 1,
              child: LavenderHeroBanner(
                padding: const EdgeInsets.all(18),
                borderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Syllabus Completion',
                          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                        Text(
                          '${(_overallProgress * 100).round()}%',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w800,
                            fontSize: 19,
                            color: AppColors.creamPeach,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _overallProgress,
                        minHeight: 8,
                        backgroundColor: Colors.white.withOpacity(0.22),
                        color: AppColors.creamPeach,
                      ),
                    ),
                    if (_careerRecs.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          FadeSlidePageRoute(page: const CareerRoadmapScreen()),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              ThreeDIconBadge.compass(size: 24),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${_careerRecs.length} Career Pathways matched to your marks · Explore',
                                  style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withOpacity(0.95)),
                                ),
                              ),
                              const Icon(Icons.arrow_forward_rounded, size: 15, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Personalized Daily Study Plan Routine (from backend profile)
            if (dailyRoutine.isNotEmpty) ...[
              Text(
                'Your AI Daily Routine',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.textDark),
              ),
              const SizedBox(height: 8),
              ...dailyRoutine.take(3).map(
                    (slot) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.paperCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.cardBorder),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.lavenderTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.schedule_rounded, size: 13, color: AppColors.primaryText),
                                const SizedBox(width: 4),
                                Text(
                                  '${slot['time'] ?? ''}',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              (slot['activity'] ?? '').toString(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark),
                            ),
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
                  return LavenderChoiceChip(
                    label: _filters[i],
                    selected: _selectedFilter == i,
                    onTap: () => setState(() => _selectedFilter = i),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const ShimmerListSkeleton(includeHero: false, itemCount: 3, itemHeight: 118)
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
                      color: isWeak ? AppColors.marigoldDeep.withOpacity(0.55) : AppColors.cardBorder,
                      width: isWeak ? 1.4 : 1.1,
                    ),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openTaskActions(task),
                        child: Row(
                          children: [
                            ThreeDIconBadge(
                              icon: task['icon'] as IconData,
                              baseColor: isWeak ? AppColors.marigoldDeep : AppColors.primaryAction,
                              size: 44,
                              iconSize: 21,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          subject,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isWeak ? AppColors.marigoldDeep : AppColors.primaryText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '• ${task['hours']}',
                                        style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                                      ),
                                      if (isWeak) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.marigoldDeep.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Priority',
                                            style: GoogleFonts.inter(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.marigoldDeep,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    title,
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                  Text(
                                    task['subtitle'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.lavenderTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${(prog * 100).round()}%',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: prog,
                          minHeight: 6,
                          backgroundColor: AppColors.lavenderTint,
                          color: isWeak ? AppColors.marigoldDeep : AppColors.primaryAction,
                        ),
                      ),
                      const SizedBox(height: 12),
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
    );
  }

  Widget _miniChapterBtn({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: AnimatedScalePress(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.lavenderSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 14, color: AppColors.primaryText),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
