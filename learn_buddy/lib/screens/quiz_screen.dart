import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../services/learning_api_service.dart';
import '../models/mock_data.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/math_text.dart';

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
  String? _errorMsg;
  bool _quizStarted = false;
  bool _quizFinished = false;
  bool _showConfetti = false;

  List<QuizQuestion> _questions = [];
  int _currentIndex = 0;
  int? _selectedOption;
  bool _answeredCurrent = false;
  final List<Map<String, dynamic>> _submittedAnswers = [];
  Map<String, dynamic>? _resultSummary;

  Timer? _timer;
  int _secondsRemaining = 300; // 5 minutes

  @override
  void initState() {
    super.initState();
    _loadStudentCurriculum();
  }

  Future<void> _loadStudentCurriculum() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
    if (!mounted) return;
    final subs = List<String>.from(data.subjects);
    if (widget.initialSubject != null &&
        widget.initialSubject!.trim().isNotEmpty &&
        !subs.contains(widget.initialSubject!.trim())) {
      subs.insert(0, widget.initialSubject!.trim());
    }
    setState(() {
      _subjects = subs;
      _chaptersBySubject = data.chaptersBySubject;
      _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
          ? widget.initialSubject!.trim()
          : _subjects.first;
      final chaps = _chaptersBySubject[_subject] ?? [];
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

  Future<void> _startQuiz() async {
    final chap = _chapterController.text.trim();
    if (chap.isEmpty) {
      setState(() => _errorMsg = 'Please enter or tap a chapter first.');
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

    final qs = await LearningApiService.generateQuiz(
      subject: _subject,
      chapter: _chapter,
      numQuestions: 5,
      difficulty: _difficulty,
    );

    if (!mounted) return;
    setState(() {
      _questions = qs;
      _isLoading = false;
      _quizStarted = qs.isNotEmpty;
      _secondsRemaining = qs.length * 60;
      if (qs.isEmpty) {
        _errorMsg = 'Could not connect to backend server to generate quiz. Ensure backend (port 8000) is running and retry.';
      }
    });

    if (qs.isNotEmpty) {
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
    );

    final localCorrect = _submittedAnswers
        .where((a) => a['selected_index'] == a['correct_index'])
        .length;
    final localTotal = _questions.length;
    final localPct = localTotal > 0 ? (localCorrect / localTotal * 100.0) : 0.0;

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _quizFinished = true;
      _resultSummary = res ??
          {
            'correct_answers': localCorrect,
            'total_questions': localTotal,
            'score_percent': double.parse(localPct.toStringAsFixed(1)),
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
                    ? Colors.red.withOpacity(0.14)
                    : AppColors.lavenderSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer_outlined,
                      size: 16,
                      color: _secondsRemaining < 45 ? Colors.red : AppColors.deepLavender),
                  const SizedBox(width: 4),
                  Text(
                    _formatTimer(_secondsRemaining),
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _secondsRemaining < 45 ? Colors.red : AppColors.deepLavender,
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
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.deepLavender),
                  SizedBox(height: 14),
                  Text('Generating board-pattern MCQs...'),
                ],
              ),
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
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.deepLavender, AppColors.lavender],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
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
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text('Select Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _subjects.map((s) {
            final selected = s == _subject;
            return ChoiceChip(
              label: Text(s),
              selected: selected,
              selectedColor: AppColors.deepLavender,
              checkmarkColor: Colors.white,
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppColors.textDark,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) {
                final chaps = _chaptersBySubject[s] ?? [];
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
        Text('Chapter / Topic', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: _chapterController,
          decoration: InputDecoration(
            hintText: 'e.g., Ohm\'s Law, Electrostatics, Calculus...',
            filled: true,
            fillColor: AppColors.paperCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        if ((_chaptersBySubject[_subject] ?? []).isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: (_chaptersBySubject[_subject] ?? []).map((c) {
              return ActionChip(
                label: Text(c, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textDark)),
                backgroundColor: AppColors.lavenderTint,
                onPressed: () => setState(() {
                  _chapter = c;
                  _chapterController.text = c;
                  _errorMsg = null;
                }),
              );
            }).toList(),
          ),
        ],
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
                    backgroundColor: active ? AppColors.deepLavender : AppColors.paperCard,
                    foregroundColor: active ? Colors.white : AppColors.textDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
              backgroundColor: AppColors.deepLavender,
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
            Chip(
              label: Text(q.difficulty.toUpperCase(), style: const TextStyle(fontSize: 11)),
              backgroundColor: AppColors.lavenderSoft,
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: progress,
          minHeight: 7,
          borderRadius: BorderRadius.circular(6),
          color: AppColors.deepLavender,
          backgroundColor: AppColors.lavenderSoft,
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.rule),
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
          Color border = AppColors.rule;
          if (_answeredCurrent) {
            if (i == q.correctIndex) {
              bg = Colors.green.withOpacity(0.14);
              border = Colors.green;
            } else if (i == _selectedOption) {
              bg = Colors.red.withOpacity(0.12);
              border = Colors.red;
            }
          }
          return GestureDetector(
            onTap: () => _selectOption(i),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border, width: 1.4),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: border == AppColors.rule ? AppColors.lavenderSoft : border,
                    child: Text(
                      String.fromCharCode(65 + i),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: border == AppColors.rule ? AppColors.deepLavender : Colors.white,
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
          );
        }),
        if (_answeredCurrent) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lavenderSoft.withOpacity(0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb_outline_rounded, color: AppColors.deepLavender),
                const SizedBox(width: 10),
                Expanded(
                  child: MathText(
                    q.explanation,
                    style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark),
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
                backgroundColor: AppColors.deepLavender,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
        child: Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: AppColors.paperCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.rule),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                score >= 60 ? Icons.emoji_events_rounded : Icons.refresh_rounded,
                size: 64,
                color: score >= 60 ? AppColors.creamPeach : AppColors.marigoldDeep,
              ),
              const SizedBox(height: 12),
              Text(
                '${score.toStringAsFixed(0)}%',
                style: GoogleFonts.poppins(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: AppColors.deepLavender,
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
                style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textDark),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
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
                        backgroundColor: AppColors.deepLavender,
                        foregroundColor: Colors.white,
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
