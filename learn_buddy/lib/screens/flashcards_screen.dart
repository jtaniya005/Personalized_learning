import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../models/curriculum_catalog.dart';
import '../models/flashcard_model.dart';
import '../models/static_curriculum.dart';
import '../models/static_study_bank.dart';
import '../services/auth_service.dart';
import '../services/learning_api_service.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/math_text.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/three_d_icons.dart';

class FlashcardsScreen extends StatefulWidget {
  final String? initialSubject;
  final String? initialChapter;

  const FlashcardsScreen({
    super.key,
    this.initialSubject,
    this.initialChapter,
  });

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen>
    with SingleTickerProviderStateMixin {
  String _subject = 'Science';
  String _chapter = '';
  String _cardType = 'Mixed';

  final TextEditingController _chapterController = TextEditingController();
  List<String> _subjects = ['Mathematics', 'Science', 'Social Science', 'English', 'Hindi'];
  final Map<String, List<String>> _chaptersBySubject = {};
  final List<String> _cardTypes = ['Mixed', 'Formulas', 'Definitions', 'Reactions'];

  bool _isLoading = false;
  bool _showAllClass12Subjects = false;
  String? _errorMsg;
  FlashcardDeck? _deck;
  List<FlashcardDeck> _savedDecks = [];
  List<Flashcard> _activeQueue = [];
  final List<Flashcard> _reviseQueue = [];
  int _mastered = 0;
  bool _isFlipped = false;

  late final AnimationController _flipController;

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

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
        ? widget.initialSubject!.trim()
        : _subjects.first;
    final initialSuggested = _suggestedChaptersFor(_subject);
    _chapter = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
        ? widget.initialChapter!.trim()
        : initialSuggested.first;
    _chapterController.text = _chapter;
    _initSubjectsAndDecks();
  }

  Future<void> _initSubjectsAndDecks() async {
    final data = await LearningApiService.loadStudentSubjectsAndChapters();
    final loadedSubs = List<String>.from(data.subjects);
<<<<<<< HEAD
    _chaptersBySubject
      ..clear()
      ..addAll(data.chaptersBySubject);
=======
    final loadedMap = Map<String, List<String>>.from(data.chaptersBySubject);
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56

    if (widget.initialSubject != null &&
        widget.initialSubject!.trim().isNotEmpty &&
        !loadedSubs.contains(widget.initialSubject!.trim())) {
      final initSub = widget.initialSubject!.trim();
      loadedSubs.insert(0, initSub);
      loadedMap[initSub] = CurriculumCatalog.ensureMinimumChapters(
        _studentClass,
        initSub,
        loadedMap[initSub] ?? const [],
        minCount: 10,
      );
    }

    final decks = await LearningApiService.getSavedFlashcardDecks();

    if (!mounted) return;
    setState(() {
      _subjects = loadedSubs;
      _chaptersBySubject
        ..clear()
        ..addAll(loadedMap);
      _subject = (widget.initialSubject != null && widget.initialSubject!.trim().isNotEmpty)
          ? widget.initialSubject!.trim()
          : _subjects.first;
      final suggested = _suggestedChaptersFor(_subject);
      _chapter = (widget.initialChapter != null && widget.initialChapter!.trim().isNotEmpty)
          ? widget.initialChapter!.trim()
          : (suggested.isNotEmpty ? suggested.first : '$_subject Core Revision');
      _chapterController.text = _chapter;
      _savedDecks = decks;
    });
  }

  List<String> _suggestedChaptersFor(String subject) {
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
    final existing = _chaptersBySubject[subject] ?? const [];
    return CurriculumCatalog.ensureMinimumChapters(
      _studentClass,
      subject,
      existing,
      minCount: 10,
    );
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
  }

  @override
  void dispose() {
    _flipController.dispose();
    _chapterController.dispose();
    super.dispose();
  }

  Future<void> _generateDeck({bool forceRefresh = false}) async {
    final chap = _chapterController.text.trim();
    if (chap.isEmpty) {
      setState(() => _errorMsg = 'Please enter or select a Chapter / Topic first.');
      return;
    }

    // Instant 0ms static frontend deck for all 106 NCERT Class 12 Science & Humanities chapters
    if (!forceRefresh) {
      final effectiveClass = _showAllClass12Subjects ? 12 : _studentClass;
      final staticDeck = StaticStudyBank.getFlashcardDeck(
        studentClass: effectiveClass,
        subject: _subject,
        chapter: chap,
        cardType: _cardType,
      );
      if (staticDeck != null && staticDeck.cards.isNotEmpty) {
        setState(() {
          _chapter = chap;
          _deck = staticDeck;
          _activeQueue = List<Flashcard>.from(staticDeck.cards);
          _reviseQueue.clear();
          _mastered = 0;
          _isFlipped = false;
          _flipController.reset();
          _isLoading = false;
          _errorMsg = null;
        });
        return;
      }
    }

    setState(() {
      _chapter = chap;
      _isLoading = true;
      _errorMsg = null;
      _isFlipped = false;
      _flipController.reset();
    });

    final deck = await LearningApiService.generateFlashcards(
      subject: _subject,
      chapter: _chapter,
      cardType: _cardType,
      count: 8,
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;

    if (deck == null || deck.cards.isEmpty) {
      final fallbackStatic = StaticStudyBank.getFlashcardDeck(
        studentClass: 0,
        subject: _subject,
        chapter: chap,
        cardType: _cardType,
      );
      if (fallbackStatic != null && fallbackStatic.cards.isNotEmpty) {
        setState(() {
          _deck = fallbackStatic;
          _activeQueue = List<Flashcard>.from(fallbackStatic.cards);
          _reviseQueue.clear();
          _mastered = 0;
          _isLoading = false;
          _errorMsg = null;
        });
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMsg =
            'Could not reach backend server to generate AI flashcards. Please ensure the backend (port 8000) is running and tap Retry.';
      });
      return;
    }

    setState(() {
      _deck = deck;
      _activeQueue = List<Flashcard>.from(deck.cards);
      _reviseQueue.clear();
      _mastered = 0;
      _isLoading = false;
    });
  }

  void _openSavedDeck(FlashcardDeck deck) {
    setState(() {
      _deck = deck;
      _subject = deck.subject;
      _chapter = deck.chapter;
      _activeQueue = List<Flashcard>.from(deck.cards);
      _reviseQueue.clear();
      _mastered = 0;
      _isFlipped = false;
      _flipController.reset();
    });
  }

  void _toggleFlip() {
    setState(() => _isFlipped = !_isFlipped);
    if (_isFlipped) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  void _handleSwipe({required bool gotIt}) {
    if (_activeQueue.isEmpty) return;
    final current = _activeQueue.removeAt(0);
    setState(() {
      if (gotIt) {
        _mastered++;
      } else {
        _reviseQueue.add(current);
      }
      _isFlipped = false;
      _flipController.reset();
    });

    if (_deck != null && _deck!.deckId.isNotEmpty) {
      LearningApiService.saveFlashcardProgress(
        deckId: _deck!.deckId,
        masteredCount: _mastered,
        reviseCount: _reviseQueue.length,
      );
    }
  }

  void _reviseWeakCards() {
    if (_reviseQueue.isEmpty) return;
    setState(() {
      _activeQueue = List<Flashcard>.from(_reviseQueue);
      _reviseQueue.clear();
      _isFlipped = false;
      _flipController.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    AppThemeScope.of(context);
    AppLocale.of(context);

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          _deck == null ? 'Swipe Flashcards' : '${_deck!.subject} Flashcards',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        actions: [
          if (_deck != null) ...[
            IconButton(
              tooltip: 'Change Chapter',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => setState(() => _deck = null),
            ),
            IconButton(
              tooltip: 'Regenerate Deck',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _generateDeck(forceRefresh: true),
            ),
          ],
        ],
      ),
      body: _isLoading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: ShimmerListSkeleton(includeHero: true, itemCount: 2, itemHeight: 130),
            )
          : _deck == null
              ? _buildPickerView()
              : _activeQueue.isEmpty
                  ? _buildCompletionView()
                  : _buildCardDeckView(),
    );
  }

  Widget _buildPickerView() {
    final suggestedChapters = _suggestedChaptersFor(_subject);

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
                '5-Minute Swipe Revision',
                style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Pick your subject & chapter below, tap a card to flip, swipe right if you "Got it", swipe left to "Revise again".',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.92), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Your Subjects',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark)),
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
                    final next = _suggestedChaptersFor(_subject);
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
<<<<<<< HEAD
          children: (_showAllClass12Subjects
                  ? {
                      ..._subjects,
                      ..._allCoreClass12Subjects,
                    }.toList()
                  : _subjects)
              .map((s) {
            final sel = s == _subject;
            return ChoiceChip(
              label: Text(s),
              selected: sel,
              selectedColor: AppColors.primaryAction,
              checkmarkColor: Colors.white,
              backgroundColor: AppColors.paperCard,
              side: BorderSide(color: sel ? AppColors.primaryAction : AppColors.rule),
              labelStyle: GoogleFonts.poppins(
                fontSize: 13,
                color: sel ? Colors.white : AppColors.textDark,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) {
=======
          children: _subjects.map((s) {
            return LavenderChoiceChip(
              label: s,
              selected: s == _subject,
              onTap: () {
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
                final nextChaps = _suggestedChaptersFor(s);
                setState(() {
                  _subject = s;
                  _errorMsg = null;
                  if (nextChaps.isNotEmpty) {
                    _chapter = nextChaps.first;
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
            Text('Chapter / Topic',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Text(
                '${suggestedChapters.length} Chapters',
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
=======
        ChapterPickerSection(
          title: 'Chapter / Topic',
>>>>>>> 02dc99d1289fcafa3ef9bf095ddc0d6a56528c56
          controller: _chapterController,
          hintText: 'Type or tap any chapter below...',
          chapters: suggestedChapters,
          onChapterSelected: (c) {
            setState(() {
              _chapter = c;
              _chapterController.text = c;
              _errorMsg = null;
            });
          },
        ),
        const SizedBox(height: 18),

        Text('Card Focus',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _cardTypes.map((t) {
            return LavenderChoiceChip(
              label: t,
              selected: t == _cardType,
              selectedColor: AppColors.marigoldDeep,
              onTap: () => setState(() => _cardType = t),
            );
          }).toList(),
        ),

        if (_errorMsg != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, color: AppColors.errorText, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorMsg!,
                    style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.errorText),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryAction,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _generateDeck,
            icon: const Icon(Icons.style_rounded),
            label: Text('Generate Flashcards',
                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),

        if (_savedDecks.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text('Your Saved Decks',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.textDark)),
          const SizedBox(height: 8),
          ..._savedDecks.take(5).map(
                (d) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.paperCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.rule),
                  ),
                  child: ListTile(
                    leading: Icon(Icons.style_rounded, color: AppColors.primaryText),
                    title: Text(d.chapter,
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.textDark)),
                    subtitle: Text('${d.subject} • ${d.cards.length} cards • ${d.masteredCount} mastered',
                        style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                    trailing: const Icon(Icons.play_arrow_rounded),
                    onTap: () => _openSavedDeck(d),
                  ),
                ),
              ),
        ],
      ],
    );
  }

  Widget _buildCardDeckView() {
    final card = _activeQueue.first;
    final total = _deck!.cards.length;
    final doneRatio = total > 0 ? (_mastered / total).clamp(0.0, 1.0) : 0.0;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Mastered: $_mastered / $total',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.successText),
              ),
              Text(
                'Revise Again: ${_reviseQueue.length}',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.marigoldDeep),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: doneRatio,
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
            color: AppColors.successText,
            backgroundColor: AppColors.lavenderTint,
          ),
          const SizedBox(height: 18),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_activeQueue.length > 2)
                  Transform.translate(
                    offset: const Offset(0, 14),
                    child: Transform.scale(
                      scale: 0.92,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.lavenderSurface,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                      ),
                    ),
                  ),
                if (_activeQueue.length > 1)
                  Transform.translate(
                    offset: const Offset(0, 7),
                    child: Transform.scale(
                      scale: 0.96,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.paperCard,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                      ),
                    ),
                  ),
                Dismissible(
                  key: ValueKey('${card.front}_${_activeQueue.length}'),
                  direction: DismissDirection.horizontal,
                  onDismissed: (dir) => _handleSwipe(gotIt: dir == DismissDirection.startToEnd),
                  background: _swipeBg(AppColors.successText, Icons.check_circle_rounded, 'GOT IT!', Alignment.centerLeft),
                  secondaryBackground: _swipeBg(AppColors.marigoldDeep, Icons.replay_rounded, 'REVISE AGAIN', Alignment.centerRight),
                  child: GestureDetector(
                    onTap: _toggleFlip,
                    child: AnimatedBuilder(
                      animation: _flipController,
                      builder: (context, _) {
                        final angle = _flipController.value * pi;
                        final showingBack = angle > pi / 2;
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..rotateY(angle),
                          child: showingBack
                              ? Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()..rotateY(pi),
                                  child: _cardFace(card, isBack: true),
                                )
                              : _cardFace(card, isBack: false),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Tap card to flip  •  Swipe left or right',
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.marigoldDeep,
                    side: const BorderSide(color: AppColors.marigoldDeep),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _handleSwipe(gotIt: false),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Revise Again'),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lightGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _handleSwipe(gotIt: true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Got It!'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _swipeBg(Color color, IconData icon, String label, Alignment align) {
    return Container(
      alignment: align,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 8),
          Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _cardFace(Flashcard card, {required bool isBack}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: isBack ? null : AppColors.paperCard,
        gradient: isBack ? AppColors.primaryGradient : null,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isBack ? AppColors.lavenderLight.withOpacity(0.5) : AppColors.cardBorder,
          width: 1.5,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isBack ? Colors.white.withOpacity(0.18) : AppColors.lavenderTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isBack ? 'ANSWER & FORMULA' : 'QUESTION / PROMPT  •  ${card.difficulty.toUpperCase()}',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isBack ? AppColors.creamPeach : AppColors.primaryText,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Flexible(
            child: SingleChildScrollView(
              child: MathText(
                isBack ? card.back : card.front,
                formulaMode: isBack,
                textAlign: TextAlign.center,
                mathFontSize: isBack ? 19 : 18,
                style: GoogleFonts.poppins(
                  fontSize: isBack ? 18 : 20,
                  fontWeight: FontWeight.w700,
                  color: isBack ? Colors.white : AppColors.textDark,
                  height: 1.45,
                ),
              ),
            ),
          ),
          if (isBack && card.memoryTip.isNotEmpty) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tips_and_updates_rounded, color: AppColors.creamPeach, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MathText(
                      card.memoryTip,
                      style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.95), height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompletionView() {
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
              ThreeDIconBadge.sparkle(size: 58),
              const SizedBox(height: 14),
              Text(
                'Deck Round Complete!',
                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Mastered: $_mastered  •  Needs Revision: ${_reviseQueue.length}',
                style: GoogleFonts.inter(fontSize: 14, color: AppColors.textMuted),
              ),
              const SizedBox(height: 22),
              if (_reviseQueue.isNotEmpty)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.marigoldDeep,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _reviseWeakCards,
                    icon: const Icon(Icons.replay_rounded),
                    label: Text('Revise ${_reviseQueue.length} Weak Cards'),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => setState(() => _deck = null),
                  child: const Text('Pick Another Chapter'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
