import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import '../models/curriculum_catalog.dart';
import '../models/mock_data.dart';
import '../models/quiz_bank.dart';
import '../models/static_curriculum.dart';
import '../widgets/animated_scale_press.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/math_text.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';

class QuizScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialChapter;

  const QuizScreen({
    super.key,
    this.initialSubject,
    this.initialChapter,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  String _subject = 'Science';
  String _chapter = '';
  String _difficulty = 'medium';

  final TextEditingController _chapterController = TextEditingController();
  List<String> _subjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  Map<String, List<String>> _chaptersBySubject = {};

  bool _isLoading = false;
  bool _showAllClass12Subjects = false;
  String? _errorMsg;
  bool _quizStarted = false;
  bool _quizFinished = false;
  bool _showConfetti = false;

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

  int get _studentClass =>
      (AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10;

  List<String> _chaptersFor(String subject) {
    final effectiveClass = _showAllClass12Subjects ? 12 : _studentClass;
    final canon = StaticCurriculum.canonicalSubject(subject);
    if (effectiveClass == 12 && StaticCurriculum.class12Chapters.containsKey(canon)) {
      return StaticCurriculum.class12Chapters[canon]!;
    }
    if (_chaptersBySubject.containsKey(subject) && _chaptersBySubject[subject]!.isNotEmpty) {
      return _chaptersBySubject[subject]!;
    }
    return StaticCurriculum.getChapters(effectiveClass, subject);
  }

  List<QuizQuestion> _questions = [];
  int _currentIndex = 0;
  int? _selectedOption;
  bool _answeredCurrent = false;
  final List<Map<String, dynamic>> _submittedAnswers = [];
  Map<String, dynamic>? _resultSummary;

  Timer? _timer;
  int _secondsRemaining = 300; // 5 minutes

  int get _studentClass =>
      (AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10;

  List<String> _chaptersFor(String subject) {
    return CurriculumCatalog.ensureMinimumChapters(
      _studentClass,
      subject,
      _chaptersBySubject[subject] ?? const [],
      minCount: 10,
    );
  }

  @override
  void initState() {
    super.initState();
    _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
        ? widget.initialSubject!.trim()
        : _subjects.first;
    final initialChaps = _chaptersFor(_subject);
    _chapter = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
        ? widget.initialChapter!.trim()
        : initialChaps.first;
    _chapterController.text = _chapter;
    _loadStudentCurriculum();
  }

  Future<void> _loadStudentCurriculum() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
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
      _chapter = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
          ? widget.initialChapter!.trim()
          : (chaps.isNotEmpty ? chaps.first : '$_subject Board Practice');
      _chapterController.text = _chapter;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _chapterController.dispose();
    super.dispose();
  }

  Future<void> _startQuiz({bool useAiGenerator = false}) async {
    final chap = _chapterController.text.trim().isNotEmpty
        ? _chapterController.text.trim()
        : '$_subject Board Practice';
    _chapterController.text = chap;

    final studentClass = _showAllClass12Subjects
        ? 12
        : ((AuthService.currentUser?['student_class'] as num?)?.toInt() ?? 10);

    if (!useAiGenerator) {
      // Instant 0ms load strictly matched to Class + Subject + Chapter/Topic
      final qs = QuizBank.getQuestions(
        studentClass: studentClass,
        subject: _subject,
        chapter: chap,
        difficulty: _difficulty,
        count: 5,
      );
      setState(() {
        _chapter = chap;
        _isLoading = false;
        _errorMsg = null;
        _questions = qs;
        _quizStarted = qs.isNotEmpty;
        _quizFinished = false;
        _showConfetti = false;
        _submittedAnswers.clear();
        _currentIndex = 0;
        _selectedOption = null;
        _answeredCurrent = false;
        _secondsRemaining = qs.length * 60;
      });
      _startCountdownTimer();
      return;
    }

    setState(() {
      _chapter = chap;
      _isLoading = true;
      _errorMsg = null;
      _quizStarted = false;
      _quizFinished = false;
      _showConfetti = false;
      _submittedAnswers.clear();
      _currentIndex = 0;
      _selectedOption = null;
      _answeredCurrent = false;
    });

    var qs = await LearningApiService.generateQuiz(
      subject: _subject,
      chapter: _chapter,
      numQuestions: 5,
      difficulty: _difficulty,
    );

    if (qs.isEmpty) {
      qs = QuizBank.getQuestions(
        studentClass: studentClass,
        subject: _subject,
        chapter: chap,
        difficulty: _difficulty,
        count: 5,
      );
    }

    if (!mounted) return;
    setState(() {
      _questions = qs;
      _isLoading = false;
      _quizStarted = qs.isNotEmpty;
      _secondsRemaining = qs.length * 60;
    });

    if (qs.isNotEmpty) {
      _startCountdownTimer();
    }
  }

  void _startCountdownTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsRemaining <= 1) {
        t.cancel();
        _finishQuiz();
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  void _selectOption(int idx) {
    if (_answeredCurrent) return;
    final q = _questions[_currentIndex];
    setState(() {
      _selectedOption = idx;
      _answeredCurrent = true;
      _submittedAnswers.add({
        'question': q.question,
        'selected_index': idx,
        'correct_index': q.correctIndex,
      });
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _answeredCurrent = false;
      });
    } else {
      _finishQuiz();
    }
  }

  Future<void> _finishQuiz() async {
    _timer?.cancel();
    setState(() => _isLoading = true);

    final res = await LearningApiService.submitQuiz(
      subject: _subject,
      chapter: _chapter,
      answers: _submittedAnswers,
      totalQuestions: _questions.length,
    );

    final localCorrect = _submittedAnswers
        .where((a) => a['selected_index'] == a['correct_index'])
        .length;
    final localTotal = _questions.length;
    final localPct = localTotal > 0 ? (localCorrect / localTotal * 100.0) : 0.0;
    final scoreRounded = double.parse(localPct.toStringAsFixed(1));

    // Persist attempt locally so Progress screen ALWAYS shows latest quiz marks even offline
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('local_recent_quiz_attempts_v1');
      final list = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      list.insert(0, {
        'id': 'local_${DateTime.now().millisecondsSinceEpoch}',
        'subject': _subject,
        'chapter': _chapter,
        'correct': localCorrect,
        'total': localTotal,
        'score_percent': (res?['score_percent'] as num?)?.toDouble() ?? scoreRounded,
        'completed_at': DateTime.now().toIso8601String(),
      });
      if (list.length > 25) list.removeRange(25, list.length);
      await prefs.setString('local_recent_quiz_attempts_v1', jsonEncode(list));
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _quizFinished = true;
      _resultSummary = res ??
          {
            'correct_answers': localCorrect,
            'total_questions': localTotal,
            'score_percent': scoreRounded,
            'xp_earned': localCorrect * 15,
            'needs_revision': localPct < 60,
          };
      _showConfetti = ((_resultSummary!['score_percent'] as num?)?.toDouble() ?? 0) >= 60;
    });
  }

  String _formatTimer(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          'AI Chapter Quiz',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        actions: [
          if (_quizStarted && !_quizFinished)
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _secondsRemaining < 45
                    ? AppColors.errorBg
                    : AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _secondsRemaining < 45
                      ? AppColors.errorText.withOpacity(0.4)
                      : AppColors.cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: _secondsRemaining < 45 ? AppColors.errorText : AppColors.primaryText,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatTimer(_secondsRemaining),
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _secondsRemaining < 45 ? AppColors.errorText : AppColors.primaryText,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: ShimmerListSkeleton(includeHero: true, itemCount: 3, itemHeight: 74),
            )
          else if (_quizFinished)
            _buildResultView()
          else if (_quizStarted)
            _buildQuestionView()
          else
            _buildSetupView(),
          if (_showConfetti)
            Positioned.fill(
              child: IgnorePointer(child: ConfettiOverlay(isPlaying: _showConfetti)),
            ),
        ],
      ),
    );
  }

  Widget _buildSetupView() {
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
                'Board-Pattern MCQ Practice',
                style: GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Test any Class 10/12 chapter with instant explanations, timed focus & XP rewards.',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.92), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Select Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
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
                      _chapter = next.first;
                      _chapterController.text = _chapter;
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
                  if (chaps.isNotEmpty) {
                    _chapter = chaps.first;
                    _chapterController.text = _chapter;
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
<<<<<<< HEAD
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Chapter / Topic', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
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
                  _chapter = c;
                  _chapterController.text = c;
                  _errorMsg = null;
                }),
              );
            }).toList(),
          ),
        ],
=======
        ChapterPickerSection(
          title: 'Chapter / Topic',
          controller: _chapterController,
          hintText: 'e.g., Ohm\'s Law, Electrostatics, Calculus...',
          chapters: _chaptersFor(_subject),
          onChapterSelected: (c) => setState(() {
            _chapter = c;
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
        const SizedBox(height: 18),
        Text('Difficulty', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Row(
          children: ['easy', 'medium', 'hard'].map((d) {
            final active = _difficulty == d;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: active ? AppColors.primaryAction : AppColors.paperCard,
                    foregroundColor: active ? Colors.white : AppColors.textDark,
                    elevation: 0,
                    side: BorderSide(color: active ? AppColors.primaryAction : AppColors.cardBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => setState(() => _difficulty = d),
                  child: Text(d.toUpperCase()),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 28),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _startQuiz,
            icon: const Icon(Icons.bolt_rounded),
            label: Text('Start Timed Quiz', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionView() {
    final q = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Question ${_currentIndex + 1} of ${_questions.length}',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textMuted),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Text(
                q.difficulty.toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            color: AppColors.primaryAction,
            backgroundColor: AppColors.lavenderTint,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: AppColors.cardShadow,
          ),
          child: MathText(
            q.question,
            style: GoogleFonts.poppins(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(q.options.length, (i) {
          Color bg = AppColors.paperCard;
          Color border = AppColors.cardBorder;
          bool hasResultState = false;
          if (_answeredCurrent) {
            if (i == q.correctIndex) {
              bg = AppColors.successBg;
              border = AppColors.successText;
              hasResultState = true;
            } else if (i == _selectedOption) {
              bg = AppColors.errorBg;
              border = AppColors.errorText;
              hasResultState = true;
            }
          }
          return AnimatedScalePress(
            child: GestureDetector(
              onTap: () => _selectOption(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border, width: hasResultState ? 1.6 : 1.2),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: hasResultState ? border : AppColors.lavenderTint,
                      child: Text(
                        String.fromCharCode(65 + i),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: hasResultState ? Colors.white : AppColors.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MathText(
                        q.options[i],
                        style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textDark),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        if (_answeredCurrent) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lavenderTint,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: AppColors.primaryText),
                const SizedBox(width: 10),
                Expanded(
                  child: MathText(
                    q.explanation,
                    style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAction,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _nextQuestion,
              child: Text(
                _currentIndex == _questions.length - 1 ? 'See Results' : 'Next Question →',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultView() {
    final score = (_resultSummary?['score_percent'] as num?)?.toDouble() ?? 0.0;
    final correct = (_resultSummary?['correct_answers'] as num?)?.toInt() ?? 0;
    final total = (_resultSummary?['total_questions'] as num?)?.toInt() ?? _questions.length;
    final xp = (_resultSummary?['xp_earned'] as num?)?.toInt() ?? 0;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LavenderCard(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              score >= 60
                  ? ThreeDIconBadge.trophy(size: 62)
                  : const ThreeDIconBadge(
                      icon: Icons.refresh_rounded,
                      baseColor: AppColors.marigoldDeep,
                      size: 62,
                      isCircle: true,
                    ),
              const SizedBox(height: 14),
              Text(
                '${score.toStringAsFixed(0)}%',
                style: GoogleFonts.poppins(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText,
                ),
              ),
              Text(
                '$correct / $total Correct  •  +$xp XP Earned',
                style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Text(
                score >= 80
                    ? 'Outstanding mastery on $_chapter!'
                    : score >= 60
                        ? 'Good job! Review the explanations to hit 95%+.'
                        : 'Chapter flagged for revision — try Flashcards or Cheat Sheet next!',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark, height: 1.4),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textDark,
                        side: BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => setState(() {
                        _quizFinished = false;
                        _quizStarted = false;
                      }),
                      child: const Text('New Topic'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryAction,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _startQuiz,
                      child: const Text('Retry Quiz'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
