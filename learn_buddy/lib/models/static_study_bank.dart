import 'dart:math';

import 'flashcard_model.dart';
import 'mock_data.dart';
import 'static_curriculum.dart';
import 'static_study_geo_eco12.dart';
import 'static_study_hist_pol12.dart';
import 'static_study_maths_bio12.dart';
import 'static_study_pack.dart';
import 'static_study_physics_chem12.dart';

/// Unified 0ms Static Frontend Study Bank for Flashcards, 1-Page Cheat Sheets & AI Quiz.
/// Covers ALL 106 NCERT Class 12 chapters across Science (PCM + PCB) & Humanities
/// (Physics 14, Chemistry 10, Mathematics 13, Biology 13, History 12,
///  Political Science/Polity 15, Geography 15, Economics 14).
class StaticStudyBank {
  StaticStudyBank._();

  static final List<StaticChapterPack> allPacks = [
    ...class12PhysicsAndChemistryPacks,
    ...class12MathsAndBiologyPacks,
    ...class12HistoryAndPolityPacks,
    ...class12GeographyAndEconomicsPacks,
  ];

  static String _norm(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// Finds the exact or best chapter-matched static pack for the given subject & chapter.
  static StaticChapterPack? findPack({
    required int studentClass,
    required String subject,
    required String chapter,
  }) {
    final canonSub = StaticCurriculum.canonicalSubject(subject).toLowerCase();
    final chapNorm = _norm(chapter);
    if (chapNorm.isEmpty) return null;

    final candidates = allPacks.where((p) {
      if (p.subject.toLowerCase() != canonSub) return false;
      return studentClass == 0 || p.studentClass == studentClass;
    }).toList();

    if (candidates.isEmpty) return null;

    // 1. Exact chapter title match
    for (final p in candidates) {
      final pNorm = _norm(p.chapter);
      if (pNorm == chapNorm || pNorm.contains(chapNorm) || chapNorm.contains(pNorm)) {
        return p;
      }
    }

    // 2. Weighted keyword + significant word overlap match
    final chapTokens = chapNorm
        .split(' ')
        .where((w) => w.length >= 3 && !_stopWords.contains(w))
        .toSet();

    StaticChapterPack? best;
    int bestScore = 0;
    for (final p in candidates) {
      int score = 0;
      for (final kw in p.keywords) {
        final kwNorm = _norm(kw);
        if (kwNorm.isNotEmpty && chapNorm.contains(kwNorm)) {
          score += kwNorm.length >= 6 ? 5 : 3;
        }
      }
      final titleTokens = _norm(p.chapter)
          .split(' ')
          .where((w) => w.length >= 3 && !_stopWords.contains(w));
      for (final t in titleTokens) {
        if (chapTokens.contains(t)) {
          score += 2;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }

    return bestScore >= 3 ? best : null;
  }

  static CheatSheetModel? getCheatSheet({
    required int studentClass,
    required String subject,
    required String chapter,
  }) {
    final pack = findPack(
      studentClass: studentClass,
      subject: subject,
      chapter: chapter,
    );
    return pack?.toCheatSheet(displaySubject: subject);
  }

  static FlashcardDeck? getFlashcardDeck({
    required int studentClass,
    required String subject,
    required String chapter,
    String cardType = 'Mixed',
  }) {
    final pack = findPack(
      studentClass: studentClass,
      subject: subject,
      chapter: chapter,
    );
    return pack?.toFlashcardDeck(
      displaySubject: subject,
      cardType: cardType,
    );
  }

  static List<QuizQuestion>? getQuizQuestions({
    required int studentClass,
    required String subject,
    required String chapter,
    String difficulty = 'medium',
    int count = 5,
  }) {
    final pack = findPack(
      studentClass: studentClass,
      subject: subject,
      chapter: chapter,
    );
    if (pack == null || pack.mcqs.isEmpty) return null;
    final all = pack.toQuizQuestions(difficulty: difficulty);
    final shuffled = List<QuizQuestion>.from(all)..shuffle(Random());
    final picked = shuffled.take(count.clamp(1, shuffled.length)).toList();
    return List.generate(picked.length, (i) {
      final q = picked[i];
      return QuizQuestion(
        id: i + 1,
        question: q.question,
        options: q.options,
        correctIndex: q.correctIndex,
        explanation: q.explanation,
        difficulty: difficulty,
      );
    });
  }

  static const Set<String> _stopWords = {
    'and',
    'the',
    'for',
    'with',
    'from',
    'its',
    'into',
    'class',
    'chapter',
    'india',
    'indian',
  };
}
