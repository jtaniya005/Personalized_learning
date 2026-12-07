import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import 'ai_chat_screen.dart';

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
  List<dynamic> _careerRecs = [];

  final List<String> _filters = const [
    'All Tasks',
    'Mathematics',
    'Physics',
    'Chemistry',
    'English',
  ];

  final List<Map<String, dynamic>> _tasks = [
    {
      'subject': 'Mathematics',
      'title': 'Vector & 3D Geometry',
      'subtitle': 'Practice 20 questions • Topic: Scalar & Vector Product',
      'hours': '2h',
      'icon': Icons.calculate_outlined,
      'usePrimary': true,
      'progress': 0.65,
    },
    {
      'subject': 'Physics',
      'title': 'Electric Charges & Fields',
      'subtitle': 'Revise Gauss\'s Law & Electric Dipole derivations',
      'hours': '1.5h',
      'icon': Icons.science_outlined,
      'usePrimary': false,
      'progress': 0.25,
    },
    {
      'subject': 'Chemistry',
      'title': 'Coordination Compounds',
      'subtitle': 'Complete notes & IUPAC nomenclature practice',
      'hours': '2h',
      'icon': Icons.biotech_outlined,
      'usePrimary': false,
      'progress': 0.10,
    },
    {
      'subject': 'English',
      'title': 'Reading Comprehension',
      'subtitle': 'Practice 2 unseen passages with answer reasoning',
      'hours': '1h',
      'icon': Icons.menu_book_rounded,
      'usePrimary': true,
      'progress': 0.45,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await AuthService.getProfile();
    if (profile != null && mounted) {
      setState(() {
        _careerRecs = (profile['career_recommendations'] as List?) ?? [];
      });
    }
  }

  List<Map<String, dynamic>> get _filteredTasks {
    if (_selectedFilter == 0) return _tasks;
    final target = _filters[_selectedFilter];
    return _tasks.where((t) => t['subject'] == target).toList();
  }

  double get _overallProgress {
    if (_tasks.isEmpty) return 0;
    final total = _tasks.fold<double>(
      0.0,
      (sum, t) => sum + (t['progress'] as double),
    );
    return (total / _tasks.length).clamp(0.0, 1.0);
  }

  void _openTaskActions(Map<String, dynamic> task) {
    final progress = task['progress'] as double;
    final isDone = progress >= 1.0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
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
                  ),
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

  void _showCareerModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.82,
        ),
        child: Container(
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
                        color: AppColors.dotInactive,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          tr(context, 'career_pathways'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: AppColors.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  Text(
                    'Personalized based on your academic strengths & subject accuracy:',
                    style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  if (_careerRecs.isNotEmpty)
                    ..._careerRecs.take(3).map(
                          (c) => _buildCareerTile(
                            (c['title'] ?? c.toString()).toString(),
                            (c['description'] ?? 'Matched to your current learning profile.')
                                .toString(),
                          ),
                        )
                  else ...[
                    _buildCareerTile(
                      'Engineering & Computer Science (B.Tech / AI)',
                      'Top match for Mathematics strength (95%). Recommended: JEE prep & problem solving.',
                    ),
                    _buildCareerTile(
                      'Data Science & Statistics (B.Sc / BS)',
                      'High analytical aptitude match. Pathways: Data Analytics, Actuarial Science, ML.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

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

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    final visibleTasks = _filteredTasks;
    final overallPct = (_overallProgress * 100).round();
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        top: canPop,
        bottom: canPop,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            // ── Top Bar ──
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
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.textDark,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 2),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(context, 'study_tasks_title'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                tr(context, 'study_tasks_sub'),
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
                  ),
                  const SizedBox(width: 8),
                  AnimatedScalePress(
                    child: GestureDetector(
                      onTap: _showCareerModal,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lavenderTint,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderHighlight),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.explore_outlined,
                              color: AppColors.primaryText,
                              size: 16,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              tr(context, 'careers'),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryText,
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
            const SizedBox(height: 18),

            // ── Clean Lavender Today's Study Plan Summary ──
            FadeSlideIn(
              index: 1,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.lavenderSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppColors.borderHighlight,
                    width: 1.2,
                  ),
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
                      child: Text(
                        '$overallPct%',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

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
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
