import 'flashcard_model.dart';
import 'mock_data.dart';

class StaticMcq {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const StaticMcq(this.question, this.options, this.correctIndex, this.explanation);
}

class StaticChapterPack {
  final int studentClass;
  final String subject; // Canonical subject name e.g. 'Physics', 'Political Science'
  final String chapter;
  final List<String> keywords;
  final List<String> formulas; // "Title: Formula / Key Law / Key Date"
  final List<Map<String, String>> definitions; // [{'term': ..., 'definition': ...}]
  final List<String> highYieldPoints;
  final List<String> commonMistakes;
  final List<String> mnemonics;
  final List<StaticMcq> mcqs;

  const StaticChapterPack({
    required this.studentClass,
    required this.subject,
    required this.chapter,
    required this.keywords,
    required this.formulas,
    required this.definitions,
    required this.highYieldPoints,
    required this.commonMistakes,
    required this.mnemonics,
    required this.mcqs,
  });

  CheatSheetModel toCheatSheet({String? displaySubject}) {
    final subj = (displaySubject != null && displaySubject.trim().isNotEmpty)
        ? displaySubject.trim()
        : subject;

    final parsedFormulas = formulas.asMap().entries.map((entry) {
      final raw = entry.value.trim();
      final colonIdx = raw.indexOf(':');
      if (colonIdx > 1 && colonIdx < 56) {
        return {
          'name': raw.substring(0, colonIdx).trim(),
          'formula': raw.substring(colonIdx + 1).trim(),
          'note': '',
        };
      }
      return {
        'name': 'Key Formula / Fact ${entry.key + 1}',
        'formula': raw,
        'note': '',
      };
    }).toList();

    final parsedDefs = definitions
        .map((d) => {
              'term': d['term'] ?? '',
              'meaning': d['meaning'] ?? d['definition'] ?? '',
            })
        .where((d) => d['term']!.isNotEmpty && d['meaning']!.isNotEmpty)
        .toList();

    return CheatSheetModel(
      id: 'static_${studentClass}_${subject.toLowerCase().replaceAll(' ', '_')}_${chapter.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
      subject: subj,
      chapter: chapter,
      studentClass: studentClass,
      title: '$chapter — Class $studentClass Revision Cheat Sheet',
      keyFormulas: parsedFormulas,
      definitions: parsedDefs,
      highYieldPoints: List<String>.from(highYieldPoints),
      commonMistakes: List<String>.from(commonMistakes),
      quickMnemonics: List<String>.from(mnemonics),
    );
  }

  FlashcardDeck toFlashcardDeck({
    String? displaySubject,
    String cardType = 'Mixed',
  }) {
    final subj = (displaySubject != null && displaySubject.trim().isNotEmpty)
        ? displaySubject.trim()
        : subject;
    final mode = cardType.trim().toLowerCase();
    final cards = <Flashcard>[];

    void addFormulaCards() {
      for (int i = 0; i < formulas.length; i++) {
        final f = formulas[i];
        final colonIdx = f.indexOf(':');
        final hasTitle = colonIdx > 2 && colonIdx < 56;
        final front = hasTitle
            ? 'State the key formula / law for: ${f.substring(0, colonIdx).trim()} ($chapter)'
            : 'Key Formula / Fact #${i + 1} in $chapter';
        final back = hasTitle ? f.substring(colonIdx + 1).trim() : f;
        cards.add(Flashcard(
          front: front,
          back: back,
          memoryTip: mnemonics.isNotEmpty
              ? mnemonics.first
              : 'Class $studentClass $subj Board Essential',
          difficulty: 'medium',
        ));
      }
    }

    void addDefinitionCards() {
      for (final d in definitions) {
        final term = d['term'] ?? '';
        final def = d['meaning'] ?? d['definition'] ?? '';
        if (term.isEmpty || def.isEmpty) continue;
        cards.add(Flashcard(
          front: 'Define "$term" ($chapter)',
          back: def,
          memoryTip: 'Write crisp NCERT keywords for full board marks.',
          difficulty: 'easy',
        ));
      }
    }

    void addHighYieldAndMcqCards() {
      for (final pt in highYieldPoints.take(3)) {
        final colonIdx = pt.indexOf(':');
        final front = (colonIdx > 3 && colonIdx < 54)
            ? 'Board High-Yield: Explain ${pt.substring(0, colonIdx).trim()}'
            : 'Board Exam Must-Know Point in $chapter';
        cards.add(Flashcard(
          front: front,
          back: pt,
          memoryTip: 'Frequently asked in CBSE / State Board exams.',
          difficulty: 'medium',
        ));
      }
      for (final m in mcqs.take(2)) {
        final ans = (m.correctIndex >= 0 && m.correctIndex < m.options.length)
            ? m.options[m.correctIndex]
            : '';
        cards.add(Flashcard(
          front: m.question,
          back: 'Answer: $ans\n\n${m.explanation}',
          memoryTip: 'Quick Board MCQ concept check',
          difficulty: 'hard',
        ));
      }
    }

    if (mode.contains('formula')) {
      addFormulaCards();
      addDefinitionCards();
    } else if (mode.contains('defin')) {
      addDefinitionCards();
      addHighYieldAndMcqCards();
    } else if (mode.contains('react')) {
      addFormulaCards();
      addHighYieldAndMcqCards();
      addDefinitionCards();
    } else {
      addDefinitionCards();
      addFormulaCards();
      addHighYieldAndMcqCards();
    }

    if (commonMistakes.isNotEmpty) {
      cards.add(Flashcard(
        front: 'Common Board Exam Mistake to Avoid in $chapter',
        back: commonMistakes.join('\n• '),
        memoryTip: mnemonics.isNotEmpty
            ? 'Memory Aid: ${mnemonics.first}'
            : 'Double-check units, signs & NCERT keywords!',
        difficulty: 'hard',
      ));
    }

    return FlashcardDeck(
      deckId: 'static_deck_${studentClass}_${subject.toLowerCase().replaceAll(' ', '_')}_${chapter.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
      subject: subj,
      chapter: chapter,
      cardType: cardType,
      cards: cards.take(8).toList(),
    );
  }

  List<QuizQuestion> toQuizQuestions({String difficulty = 'medium'}) {
    return List<QuizQuestion>.generate(mcqs.length, (i) {
      final m = mcqs[i];
      return QuizQuestion(
        id: i + 1,
        question: m.question,
        options: m.options,
        correctIndex: m.correctIndex,
        explanation: m.explanation,
        difficulty: difficulty,
      );
    });
  }
}
