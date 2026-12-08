class Flashcard {
  final String front;
  final String back;
  final String memoryTip;
  final String difficulty;

  const Flashcard({
    required this.front,
    required this.back,
    this.memoryTip = '',
    this.difficulty = 'medium',
  });

  factory Flashcard.fromJson(Map<String, dynamic> json) {
    return Flashcard(
      front: (json['front'] ?? '').toString(),
      back: (json['back'] ?? '').toString(),
      memoryTip: (json['memory_tip'] ?? '').toString(),
      difficulty: (json['difficulty'] ?? 'medium').toString(),
    );
  }
}

class FlashcardDeck {
  final String deckId;
  final String subject;
  final String chapter;
  final String cardType;
  final List<Flashcard> cards;
  final int masteredCount;
  final int reviseCount;

  const FlashcardDeck({
    required this.deckId,
    required this.subject,
    required this.chapter,
    required this.cardType,
    required this.cards,
    this.masteredCount = 0,
    this.reviseCount = 0,
  });

  factory FlashcardDeck.fromJson(Map<String, dynamic> json) {
    final rawCards = (json['cards'] as List?) ?? [];
    return FlashcardDeck(
      deckId: (json['deck_id'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      chapter: (json['chapter'] ?? '').toString(),
      cardType: (json['card_type'] ?? 'Mixed').toString(),
      cards: rawCards
          .whereType<Map<String, dynamic>>()
          .map(Flashcard.fromJson)
          .toList(),
      masteredCount: (json['mastered_count'] as num?)?.toInt() ?? 0,
      reviseCount: (json['revise_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CheatSheetModel {
  final String id;
  final String subject;
  final String chapter;
  final int studentClass;
  final String title;
  final List<Map<String, String>> keyFormulas;
  final List<Map<String, String>> definitions;
  final List<String> highYieldPoints;
  final List<String> commonMistakes;
  final List<String> quickMnemonics;

  const CheatSheetModel({
    required this.id,
    required this.subject,
    required this.chapter,
    required this.studentClass,
    required this.title,
    required this.keyFormulas,
    required this.definitions,
    required this.highYieldPoints,
    required this.commonMistakes,
    required this.quickMnemonics,
  });

  factory CheatSheetModel.fromApi(Map<String, dynamic> json) {
    final content = (json['cheat_sheet'] as Map<String, dynamic>?) ?? json;
    List<Map<String, String>> parseMapList(dynamic raw) {
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), (v ?? '').toString())))
          .toList();
    }

    List<String> parseStrList(dynamic raw) {
      if (raw is! List) return [];
      return raw.map((e) => e.toString()).toList();
    }

    return CheatSheetModel(
      id: (json['id'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      chapter: (json['chapter'] ?? '').toString(),
      studentClass: (json['student_class'] as num?)?.toInt() ?? 10,
      title: (content['title'] ?? json['title'] ?? 'Revision Cheat Sheet').toString(),
      keyFormulas: parseMapList(content['key_formulas']),
      definitions: parseMapList(content['definitions']),
      highYieldPoints: parseStrList(content['high_yield_points']),
      commonMistakes: parseStrList(content['common_mistakes']),
      quickMnemonics: parseStrList(content['quick_mnemonics']),
    );
  }
}

class VivaScorecard {
  final double score;
  final List<String> strengths;
  final List<String> gaps;
  final String revisionTip;
  final int xpEarned;

  const VivaScorecard({
    required this.score,
    required this.strengths,
    required this.gaps,
    required this.revisionTip,
    this.xpEarned = 0,
  });

  factory VivaScorecard.fromJson(Map<String, dynamic> json) {
    return VivaScorecard(
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      strengths: ((json['strengths'] as List?) ?? []).map((e) => e.toString()).toList(),
      gaps: ((json['gaps'] as List?) ?? []).map((e) => e.toString()).toList(),
      revisionTip: (json['revision_tip'] ?? '').toString(),
      xpEarned: (json['xp_earned'] as num?)?.toInt() ?? 0,
    );
  }
}
