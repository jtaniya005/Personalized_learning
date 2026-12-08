import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../models/flashcard_model.dart';
import '../services/learning_api_service.dart';

class FlashcardsScreen extends StatefulWidget {
  final String initialSubject;
  final String initialChapter;

  const FlashcardsScreen({
    super.key,
    this.initialSubject = 'Physics',
    this.initialChapter = 'Electric Charges & Fields',
  });

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> with SingleTickerProviderStateMixin {
  late String _subject = widget.initialSubject;
  late String _chapter = widget.initialChapter;
  String _cardType = 'Mixed';

  final TextEditingController _chapterController = TextEditingController();
  final List<String> _subjects = [
    'Mathematics', 'Physics', 'Chemistry', 'Biology', 'Science',
    'Social Science', 'English', 'Accountancy', 'Economics',
  ];
  final List<String> _cardTypes = ['Mixed', 'Formulas', 'Definitions', 'Reactions'];

  bool _isLoading = false;
  FlashcardDeck? _deck;
  List<Flashcard> _activeQueue = [];
  final List<Flashcard> _reviseQueue = [];
  int _mastered = 0;
  bool _isFlipped = false;

  late final AnimationController _flipController;

  @override
  void initState() {
    super.initState();
    _chapterController.text = _chapter;
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    _chapterController.dispose();
    super.dispose();
  }

  Future<void> _generateDeck({bool forceRefresh = false}) async {
    final chap = _chapterController.text.trim();
    if (chap.isEmpty) return;
    setState(() {
      _chapter = chap;
      _isLoading = true;
      _isFlipped = false;
      _flipController.reset();
    });

    final deck = await LearningApiService.generateFlashcards(
      subject: _subject,
      chapter: _chapter,
      cardType: _cardType,
      count: 10,
      forceRefresh: forceRefresh,
    );

    if (!mounted) return;
    setState(() {
      _deck = deck;
      _activeQueue = List<Flashcard>.from(deck?.cards ?? []);
      _reviseQueue.clear();
      _mastered = 0;
      _isLoading = false;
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
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        title: Text(
          'Swipe Flashcards',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.textDark),
        ),
        actions: [
          if (_deck != null)
            IconButton(
              tooltip: 'Regenerate Deck',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _generateDeck(forceRefresh: true),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.deepLavender),
                  SizedBox(height: 12),
                  Text('Crafting smart revision flashcards...'),
                ],
              ),
            )
          : _deck == null
              ? _buildPickerView()
              : _activeQueue.isEmpty
                  ? _buildCompletionView()
                  : _buildCardDeckView(),
    );
  }

  Widget _buildPickerView() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [AppColors.deepLavender, AppColors.lavender]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '5-Minute Swipe Revision',
                style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap to flip, swipe right if you "Got it", swipe left to "Revise again".',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Subject', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _subjects.map((s) {
            final sel = s == _subject;
            return ChoiceChip(
              label: Text(s),
              selected: sel,
              selectedColor: AppColors.deepLavender,
              labelStyle: TextStyle(color: sel ? Colors.white : AppColors.textDark, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() => _subject = s),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text('Chapter / Topic', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        TextField(
          controller: _chapterController,
          decoration: InputDecoration(
            hintText: 'e.g., Chemical Reactions, Trigonometry, Aldehydes...',
            filled: true,
            fillColor: AppColors.paperCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),
        Text('Card Focus', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _cardTypes.map((t) {
            final sel = t == _cardType;
            return ChoiceChip(
              label: Text(t),
              selected: sel,
              selectedColor: AppColors.marigoldDeep,
              labelStyle: TextStyle(color: sel ? Colors.white : AppColors.textDark, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() => _cardType = t),
            );
          }).toList(),
        ),
        const SizedBox(height: 26),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.deepLavender,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _generateDeck,
            icon: const Icon(Icons.style_rounded),
            label: Text('Generate Flashcards', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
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
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.green),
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
            color: Colors.green,
            backgroundColor: AppColors.lavenderSoft,
          ),
          const SizedBox(height: 18),
          Expanded(
            child: Dismissible(
              key: ValueKey('${card.front}_${_activeQueue.length}'),
              direction: DismissDirection.horizontal,
              onDismissed: (dir) => _handleSwipe(gotIt: dir == DismissDirection.startToEnd),
              background: _swipeBg(Colors.green, Icons.check_circle_rounded, 'GOT IT!', Alignment.centerLeft),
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
                    backgroundColor: Colors.green,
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
        color: isBack ? AppColors.deepLavender : AppColors.paperCard,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: isBack ? AppColors.lavender : AppColors.rule, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isBack ? Colors.white.withOpacity(0.18) : AppColors.lavenderSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isBack ? 'ANSWER & FORMULA' : 'QUESTION / PROMPT  •  ${card.difficulty.toUpperCase()}',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isBack ? AppColors.creamPeach : AppColors.deepLavender,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            isBack ? card.back : card.front,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: isBack ? 18 : 21,
              fontWeight: FontWeight.w700,
              color: isBack ? Colors.white : AppColors.textDark,
              height: 1.4,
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
                    child: Text(
                      card.memoryTip,
                      style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withOpacity(0.95)),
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
              const Icon(Icons.auto_awesome_rounded, size: 60, color: AppColors.deepLavender),
              const SizedBox(height: 12),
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
