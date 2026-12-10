import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/curriculum_catalog.dart';
import '../models/flashcard_model.dart';
<<<<<<< HEAD
import '../models/static_curriculum.dart';
import '../models/static_study_bank.dart';
=======
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import '../services/pdf_export_service.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/math_text.dart';
import '../widgets/shimmer_loader.dart';

class CheatSheetScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialChapter;

  const CheatSheetScreen({
    super.key,
    this.initialSubject,
    this.initialChapter,
  });

  @override
  State<CheatSheetScreen> createState() => _CheatSheetScreenState();
}

class _CheatSheetScreenState extends State<CheatSheetScreen> {
  String _subject = 'Science';
  final TextEditingController _chapterController = TextEditingController();
  List<String> _subjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  Map<String, List<String>> _chaptersBySubject = {};

  bool _isLoading = false;
  bool _isExporting = false;
  bool _showAllClass12Subjects = false;
  String? _errorMsg;
  CheatSheetModel? _sheet;
  List<CheatSheetModel> _savedSheets = [];

<<<<<<< HEAD
  static const List<String> _allCoreClass12Subjects = [
    'Physics',
    'Chemistry',
    'Mathematics',
    'Biology',
    'History',
    'Political Science',
    'Geography',
    'Economics',
  ];

=======
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
  int get _studentClass =>
      (AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10;

  List<String> _chaptersFor(String subject) {
<<<<<<< HEAD
    final effectiveClass = _showAllClass12Subjects ? 12 : _studentClass;
    final canon = StaticCurriculum.canonicalSubject(subject);
    if (effectiveClass == 12 && StaticCurriculum.class12Chapters.containsKey(canon)) {
      return StaticCurriculum.class12Chapters[canon]!;
    }
    if (_chaptersBySubject.containsKey(subject) && _chaptersBySubject[subject]!.isNotEmpty) {
      return _chaptersBySubject[subject]!;
    }
    return StaticCurriculum.getChapters(effectiveClass, subject);
=======
    return CurriculumCatalog.ensureMinimumChapters(
      _studentClass,
      subject,
      _chaptersBySubject[subject] ?? const [],
      minCount: 10,
    );
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
  }

  @override
  void initState() {
    super.initState();
    _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
        ? widget.initialSubject!.trim()
        : _subjects.first;
    final initialChaps = _chaptersFor(_subject);
    _chapterController.text = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
        ? widget.initialChapter!.trim()
        : initialChaps.first;
    _initCurriculumAndSaved();
  }

  Future<void> _initCurriculumAndSaved() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
    final saved = await LearningApiService.getSavedCheatSheets();
    if (!mounted) return;
    final subs = List<String>.from(data.subjects);
    final map = Map<String, List<String>>.from(data.chaptersBySubject);
    if (widget.initialSubject != null &&
        widget.initialSubject!.trim().isNotEmpty &&
        !subs.contains(widget.initialSubject!.trim())) {
      final initSub = widget.initialSubject!.trim();
      subs.insert(0, initSub);
      map[initSub] = CurriculumCatalog.ensureMinimumChapters(
        _studentClass,
        initSub,
        map[initSub] ?? const [],
        minCount: 10,
      );
    }
    setState(() {
      _subjects = subs;
      _chaptersBySubject = map;
      _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
          ? widget.initialSubject!.trim()
          : _subjects.first;
      final chaps = _chaptersFor(_subject);
      _chapterController.text = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
          ? widget.initialChapter!.trim()
          : (chaps.isNotEmpty ? chaps.first : '$_subject Core Revision');
      _savedSheets = saved;
    });
  }

  @override
  void dispose() {
    _chapterController.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final list = await LearningApiService.getSavedCheatSheets();
    if (mounted) setState(() => _savedSheets = list);
  }

  Future<void> _generate({bool forceRefresh = false}) async {
    final chap = _chapterController.text.trim();
    if (chap.isEmpty) {
      setState(() => _errorMsg = 'Please enter or tap a chapter first.');
      return;
    }

    // Instant 0ms static frontend Cheat Sheet for all 106 NCERT Class 12 Science & Humanities chapters
    if (!forceRefresh) {
      final effectiveClass = _showAllClass12Subjects ? 12 : _studentClass;
      final staticSheet = StaticStudyBank.getCheatSheet(
        studentClass: effectiveClass,
        subject: _subject,
        chapter: chap,
      );
      if (staticSheet != null) {
        setState(() {
          _sheet = staticSheet;
          _isLoading = false;
          _errorMsg = null;
        });
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    final res = await LearningApiService.generateCheatSheet(
      subject: _subject,
      chapter: chap,
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;
    final resolved = res ??
        StaticStudyBank.getCheatSheet(
          studentClass: 0,
          subject: _subject,
          chapter: chap,
        );
    setState(() {
      _sheet = resolved;
      _isLoading = false;
      if (resolved == null) {
        _errorMsg = 'Could not reach backend server to build Cheat Sheet. Ensure backend (port 8000) is running and retry.';
      }
    });
    if (res != null) _loadSaved();
  }

  Future<void> _saveOffline() async {
    if (_sheet == null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'offline_cheat_${_sheet!.subject}_${_sheet!.chapter}';
    await prefs.setString(
      key,
      jsonEncode({
        'title': _sheet!.title,
        'subject': _sheet!.subject,
        'chapter': _sheet!.chapter,
        'key_formulas': _sheet!.keyFormulas,
        'definitions': _sheet!.definitions,
        'high_yield_points': _sheet!.highYieldPoints,
        'common_mistakes': _sheet!.commonMistakes,
        'quick_mnemonics': _sheet!.quickMnemonics,
      }),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cheat Sheet bookmarked for offline revision!')),
      );
    }
  }

  Future<void> _exportPdf() async {
    if (_sheet == null) return;
    setState(() => _isExporting = true);
    try {
      await PdfExportService.exportCheatSheetPdf(_sheet!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF Export error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          '1-Tap Chapter Cheat Sheet',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        actions: [
          if (_sheet != null) ...[
            IconButton(
              tooltip: 'Save Offline',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: _saveOffline,
            ),
            IconButton(
              tooltip: 'Download / Share PDF',
              icon: _isExporting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf_rounded, color: AppColors.marigoldDeep),
              onPressed: _isExporting ? null : _exportPdf,
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: ShimmerListSkeleton(includeHero: true, itemCount: 3, itemHeight: 110),
            )
          : _sheet == null
              ? _buildGeneratorForm()
              : _buildCheatSheetView(_sheet!),
    );
  }

  Widget _buildGeneratorForm() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        LavenderHeroBanner(
          padding: const EdgeInsets.all(20),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Exam-Ready 1-Page Formula & Revision PDF',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Key formulas, NCERT definitions, board-important points & common mistakes — exportable as A4 PDF.',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.92), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                setState(() {
                  _showAllClass12Subjects = !_showAllClass12Subjects;
                  if (_showAllClass12Subjects && !_allCoreClass12Subjects.contains(_subject)) {
                    _subject = _allCoreClass12Subjects.first;
                    final next = _chaptersFor(_subject);
                    if (next.isNotEmpty) {
                      _chapterController.text = next.first;
                    }
                  }
                });
              },
              icon: Icon(
                _showAllClass12Subjects ? Icons.check_circle_rounded : Icons.library_books_rounded,
                size: 15,
                color: AppColors.primaryText,
              ),
              label: Text(
                _showAllClass12Subjects ? 'Showing 12th All' : '12th PCM/PCB & Arts',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (_showAllClass12Subjects
                  ? {
                      ..._subjects,
                      ..._allCoreClass12Subjects,
                    }.toList()
                  : _subjects)
              .map((s) {
            return LavenderChoiceChip(
              label: s,
              selected: s == _subject,
              onTap: () {
                final chaps = _chaptersFor(s);
                setState(() {
                  _subject = s;
                  _errorMsg = null;
                  _chapterController.text =
                      chaps.isNotEmpty ? chaps.first : '$s Core Revision';
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
<<<<<<< HEAD
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Chapter Name', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Text(
                '${_chaptersFor(_subject).length} Chapters',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _chapterController,
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark),
          decoration: InputDecoration(
            hintText: 'e.g., Electric Charges and Fields, Solutions, Framing the Constitution...',
            filled: true,
            fillColor: AppColors.paperCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        if (_chaptersFor(_subject).isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _chaptersFor(_subject).map((c) {
              final isPicked = _chapterController.text.trim().toLowerCase() == c.toLowerCase();
              return ActionChip(
                label: Text(
                  c,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: isPicked ? FontWeight.w700 : FontWeight.w500,
                    color: isPicked ? AppColors.primaryText : AppColors.textDark,
                  ),
                ),
                backgroundColor: isPicked ? AppColors.lavenderTint : AppColors.paperCard,
                side: BorderSide(color: isPicked ? AppColors.borderHighlight : AppColors.cardBorder),
                onPressed: () => setState(() {
                  _chapterController.text = c;
                  _errorMsg = null;
                }),
              );
            }).toList(),
          ),
        ],
=======
        ChapterPickerSection(
          title: 'Chapter Name',
          controller: _chapterController,
          hintText: 'e.g., Electrostatics, Trigonometry, Coordination Compounds...',
          chapters: _chaptersFor(_subject),
          onChapterSelected: (c) => setState(() {
            _chapterController.text = c;
            _errorMsg = null;
          }),
        ),
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
        if (_errorMsg != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_errorMsg!, style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.errorText)),
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _generate,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text('Generate 1-Page Cheat Sheet',
                style: GoogleFonts.poppins(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
        ),
        if (_savedSheets.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text('Previously Saved Sheets',
              style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
          const SizedBox(height: 10),
          ..._savedSheets.map(
            (s) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.paperCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardBorder),
                boxShadow: AppColors.cardShadow,
              ),
              child: ListTile(
                leading: Icon(Icons.description_rounded, color: AppColors.primaryText),
                title: Text(s.title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark)),
                subtitle: Text('${s.subject} • ${s.chapter}', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                trailing: Icon(Icons.arrow_forward_ios_rounded, size: 15, color: AppColors.textSubtle),
                onTap: () => setState(() => _sheet = s),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCheatSheetView(CheatSheetModel sheet) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        LavenderHeroBanner(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Class ${sheet.studentClass} • ${sheet.subject}',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.creamPeach)),
              const SizedBox(height: 4),
              Text(sheet.title,
                  style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.creamPeach,
                        foregroundColor: const Color(0xFF2D2342),
                      ),
                      onPressed: _isExporting ? null : _exportPdf,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Download / Share PDF'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.15)),
                    color: Colors.white,
                    icon: const Icon(Icons.edit_note_rounded),
                    tooltip: 'Change Chapter',
                    onPressed: () => setState(() => _sheet = null),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (sheet.keyFormulas.isNotEmpty)
          _sectionCard(
            title: 'Key Formulas',
            icon: Icons.functions_rounded,
            accent: AppColors.primaryText,
            child: Column(
              children: sheet.keyFormulas
                  .map(
                    (f) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f['name'] ?? '',
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.primaryText)),
                          const SizedBox(height: 4),
                          MathText(
                            f['formula'] ?? '',
                            formulaMode: true,
                            mathFontSize: 16,
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 15, color: AppColors.textDark),
                          ),
                          if ((f['note'] ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            MathText(
                              f['note']!,
                              style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        if (sheet.definitions.isNotEmpty)
          _sectionCard(
            title: 'Important Definitions',
            icon: Icons.menu_book_rounded,
            accent: AppColors.lavenderLight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: sheet.definitions
                  .map(
                    (d) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: RichText(
                        text: TextSpan(
                          style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark),
                          children: [
                            TextSpan(text: '• ${d['term'] ?? ''}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: d['meaning'] ?? ''),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        if (sheet.highYieldPoints.isNotEmpty)
          _sectionCard(
            title: 'Board-Important High-Yield Points',
            icon: Icons.star_rounded,
            accent: AppColors.successText,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: sheet.highYieldPoints
                  .map((p) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('✓  $p', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                      ))
                  .toList(),
            ),
          ),
        if (sheet.commonMistakes.isNotEmpty)
          _sectionCard(
            title: 'Common Exam Mistakes to Avoid',
            icon: Icons.warning_amber_rounded,
            accent: AppColors.marigoldDeep,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: sheet.commonMistakes
                  .map((m) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('!  $m', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                      ))
                  .toList(),
            ),
          ),
        if (sheet.quickMnemonics.isNotEmpty)
          _sectionCard(
            title: 'Memory Tricks & Mnemonics',
            icon: Icons.lightbulb_rounded,
            accent: AppColors.primaryText,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: sheet.quickMnemonics
                  .map((m) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('★  $m', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark)),
                      ))
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Color accent,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15, color: accent))),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
