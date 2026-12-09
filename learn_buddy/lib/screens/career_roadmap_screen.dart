import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../services/learning_api_service.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/empty_state.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';

class CareerRoadmapScreen extends StatefulWidget {
  const CareerRoadmapScreen({super.key});

  @override
  State<CareerRoadmapScreen> createState() => _CareerRoadmapScreenState();
}

class _CareerRoadmapScreenState extends State<CareerRoadmapScreen> {
  List<Map<String, dynamic>> _careers = [];
  bool _isLoading = true;
  String _selectedStream = 'All';
  final List<String> _streams = ['All', 'Science (PCM)', 'Science (PCB)', 'Commerce', 'Humanities'];

  @override
  void initState() {
    super.initState();
    _loadCareers();
  }

  Future<void> _loadCareers({String? stream}) async {
    setState(() => _isLoading = true);
    final items = await LearningApiService.getCareers(
      stream: (stream == null || stream == 'All') ? null : stream,
    );
    if (!mounted) return;
    setState(() {
      _careers = items;
      _isLoading = false;
    });
  }

  void _openAptitudeQuiz() {
    final interestPool = ['Coding & AI', 'Mathematics', 'Biology & Medicine', 'Finance & Business', 'Law & Debate', 'Defence & Leadership'];
    final selected = <String>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Career Aptitude Matcher',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textDark),
              ),
              const SizedBox(height: 6),
              Text(
                'Pick 2-3 areas you genuinely enjoy:',
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: interestPool.map((item) {
                  final active = selected.contains(item);
                  return FilterChip(
                    label: Text(item),
                    selected: active,
                    selectedColor: AppColors.lavenderSoft,
                    checkmarkColor: AppColors.deepLavender,
                    onSelected: (v) {
                      setSheetState(() {
                        if (v) {
                          selected.add(item);
                        } else {
                          selected.remove(item);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.deepLavender,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: selected.isEmpty
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          setState(() => _isLoading = true);
                          final recs = await LearningApiService.submitCareerQuiz(
                            interests: selected.toList(),
                          );
                          if (!mounted) return;
                          setState(() {
                            if (recs.isNotEmpty) _careers = recs;
                            _isLoading = false;
                          });
                        },
                  child: const Text('Find My Top Career Paths'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRoadmapDetail(Map<String, dynamic> career) {
    final roadmap = ((career['roadmap'] as List?) ?? []).whereType<Map>().toList();
    final exams = ((career['exams'] as List?) ?? []).whereType<Map>().toList();
    final colleges = ((career['colleges'] as List?) ?? []).map((e) => e.toString()).toList();
    final skills = ((career['skills'] as List?) ?? []).map((e) => e.toString()).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.82,
        maxChildSize: 0.94,
        minChildSize: 0.5,
        builder: (_, scrollCtrl) => Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.rule, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                (career['title'] ?? '').toString(),
                style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.textDark),
              ),
              const SizedBox(height: 4),
              Text(
                '${career['stream'] ?? ''}  •  ${career['avg_salary'] ?? ''}',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.lavender),
              ),
              const SizedBox(height: 18),

              // Visual Timeline: Stream -> Exams -> Colleges -> Skills
              Text('Step-by-Step Career Roadmap',
                  style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primaryText)),
              const SizedBox(height: 10),
              ...List.generate(roadmap.length, (idx) {
                final step = roadmap[idx];
                final isLast = idx == roadmap.length - 1;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.only(top: 14),
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.paperCard, width: 2),
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: AppColors.borderHighlight,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.paperCard,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.cardBorder),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (step['stage'] ?? '').toString(),
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.primaryText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (step['detail'] ?? '').toString(),
                                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textDark, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              if (exams.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Key Entrance Exams',
                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primaryText)),
                const SizedBox(height: 8),
                ...exams.map(
                  (e) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.assignment_turned_in_rounded, color: AppColors.marigoldDeep),
                    title: Text((e['name'] ?? '').toString(),
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark)),
                    subtitle: Text('${e['level'] ?? ''} • ${e['when'] ?? ''}',
                        style: GoogleFonts.inter(color: AppColors.textMuted)),
                  ),
                ),
              ],

              if (colleges.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Top Indian Colleges',
                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primaryText)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: colleges
                      .map((c) => Chip(
                            label: Text(c, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textDark)),
                            backgroundColor: AppColors.lavenderTint,
                            side: BorderSide(color: AppColors.cardBorder),
                          ))
                      .toList(),
                ),
              ],

              if (skills.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Core Skills to Build',
                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primaryText)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: skills
                      .map((s) => Chip(
                            label: Text(s, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textDark)),
                            backgroundColor: AppColors.warmCreamSurface,
                            side: BorderSide(color: AppColors.cardBorder),
                          ))
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text('Career Roadmaps', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark)),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryText),
            onPressed: _openAptitudeQuiz,
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Aptitude Quiz'),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _streams.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final s = _streams[i];
                final active = s == _selectedStream;
                return LavenderChoiceChip(
                  label: s,
                  selected: active,
                  onTap: () {
                    setState(() => _selectedStream = s);
                    _loadCareers(stream: s);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: ShimmerListSkeleton(includeHero: false, itemCount: 4, itemHeight: 112),
                  )
                : _careers.isEmpty
                    ? EmptyState(
                        icon: Icons.explore_off_rounded,
                        title: 'Could Not Load Roadmaps',
                        message: 'Ensure the backend server is reachable and try refreshing your career pathways.',
                        buttonText: 'Retry',
                        onAction: () => _loadCareers(stream: _selectedStream),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _careers.length,
                        itemBuilder: (ctx, i) {
                          final c = _careers[i];
                          final matchPct = c['match_percent'];
                          return FadeSlideIn(
                            index: i.clamp(0, 6),
                            child: AnimatedScalePress(
                              child: GestureDetector(
                                onTap: () => _openRoadmapDetail(c),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.all(18),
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
                                        children: [
                                          ThreeDIconBadge.compass(size: 38),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              (c['title'] ?? '').toString(),
                                              style: GoogleFonts.poppins(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textDark,
                                              ),
                                            ),
                                          ),
                                          if (matchPct != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.successBg,
                                                borderRadius: BorderRadius.circular(14),
                                              ),
                                              child: Text(
                                                '$matchPct% Match',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.successText,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        (c['tagline'] ?? '').toString(),
                                        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted, height: 1.4),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${c['stream'] ?? ''} • ${c['avg_salary'] ?? ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lavenderLight,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            'View Timeline →',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryText,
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
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
