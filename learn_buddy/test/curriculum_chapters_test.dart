import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:learn_buddy_app/models/curriculum_catalog.dart';
import 'package:learn_buddy_app/models/mock_data.dart';
import 'package:learn_buddy_app/models/quiz_bank.dart';
import 'package:learn_buddy_app/screens/cheat_sheet_screen.dart';
import 'package:learn_buddy_app/screens/flashcards_screen.dart';
import 'package:learn_buddy_app/screens/quiz_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';

Widget _wrap(Widget child) {
  return AppThemeScope(
    notifier: isDarkNotifier,
    child: AppLocale(
      notifier: languageNotifier,
      child: MaterialApp(home: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    isDarkNotifier.value = false;
    languageNotifier.value = 'en';
  });

  test('CurriculumCatalog provides at least 10 chapters for every Class 10 & 12 subject', () {
    for (final clsEntry in CurriculumCatalog.chaptersByClass.entries) {
      for (final subjEntry in clsEntry.value.entries) {
        expect(
          subjEntry.value.length,
          greaterThanOrEqualTo(10),
          reason: 'Class ${clsEntry.key} ${subjEntry.key} should have >= 10 chapters',
        );
      }
    }

    // Aliases and custom subjects also return >= 10 chapters
    expect(CurriculumCatalog.chaptersForSubject(10, 'Computer Applications').length, greaterThanOrEqualTo(10));
    expect(CurriculumCatalog.chaptersForSubject(12, 'Psychology').length, greaterThanOrEqualTo(10));
  });

  test('QuizBank returns chapter-matched questions for newly added chapters', () {
    final apQs = QuizBank.getQuestions(
      studentClass: 10,
      subject: 'Mathematics',
      chapter: 'Arithmetic Progressions',
      count: 5,
    );
    expect(apQs.length, 5);
    expect(
      apQs.any((q) => '${q.question} ${q.explanation}'.toLowerCase().contains('ap')),
      isTrue,
    );

    final acidQs = QuizBank.getQuestions(
      studentClass: 10,
      subject: 'Science',
      chapter: 'Acids, Bases and Salts',
      count: 5,
    );
    expect(acidQs.length, 5);
    expect(
      acidQs.any((q) => '${q.question} ${q.explanation}'.toLowerCase().contains('ph') ||
          q.question.toLowerCase().contains('litmus')),
      isTrue,
    );
  });

  testWidgets('QuizScreen, FlashcardsScreen, and CheatSheetScreen display >= 10 chapter pills',
      (WidgetTester tester) async {
    // 1. QuizScreen
    await tester.pumpWidget(_wrap(const QuizScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    // Switch subject in QuizScreen to Science -> still >= 10 chapter pills
    await tester.tap(find.text('Science'));
    await tester.pump();
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    // 2. FlashcardsScreen
    await tester.pumpWidget(_wrap(const FlashcardsScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    await tester.tap(find.text('Social Science'));
    await tester.pump();
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    // 3. CheatSheetScreen
    await tester.pumpWidget(_wrap(const CheatSheetScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    await tester.tap(find.text('Hindi'));
    await tester.pump();
    expect(find.byKey(const ValueKey('chapter_pill_9')), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  test('ProgressSummary parses class quiz rank fields cleanly', () {
    final summary = ProgressSummary.fromJson({
      'quizzes_taken': 3,
      'average_quiz_score': 86.7,
      'class_rank': 2,
      'quiz_attempters_count': 4,
      'total_class_students': 5,
    });
    expect(summary.classRank, 2);
    expect(summary.quizAttemptersCount, 4);
    expect(summary.totalClassStudents, 5);
  });
}
