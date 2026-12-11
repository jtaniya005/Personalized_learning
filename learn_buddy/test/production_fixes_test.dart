import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:learn_buddy_app/models/quiz_bank.dart';
import 'package:learn_buddy_app/models/static_curriculum.dart';
import 'package:learn_buddy_app/models/static_study_bank.dart';
import 'package:learn_buddy_app/screens/auth_choice_screen.dart';
import 'package:learn_buddy_app/screens/games/brain_break_menu.dart';
import 'package:learn_buddy_app/screens/home_screen.dart';
import 'package:learn_buddy_app/screens/progress_screen.dart';
import 'package:learn_buddy_app/screens/student_details_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';
import 'package:learn_buddy_app/widgets/shimmer_loader.dart';
import 'package:learn_buddy_app/widgets/student_avatar.dart';
import 'package:learn_buddy_app/widgets/three_d_icons.dart';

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
    examTargetDateNotifier.value = '';
    isDarkNotifier.value = false;
    languageNotifier.value = 'en';
  });

  test('QuizBank strictly matches Class + Subject + Chapter without mixing chapters', () {
    // Class 10 Science -> Light chapter must NOT contain Electricity/Biology questions
    final lightQs = QuizBank.getQuestions(
      studentClass: 10,
      subject: 'Science',
      chapter: 'Light — Reflection & Refraction',
      count: 5,
    );
    expect(lightQs.length, 5);
    for (final q in lightQs) {
      final text = '${q.question} ${q.explanation}'.toLowerCase();
      expect(text.contains('kidney') || text.contains('ohm'), false,
          reason: 'Light chapter should never mix Electricity/Biology: ${q.question}');
    }

    // Class 10 Maths -> Real Numbers must only have Real Numbers/HCF/LCM/irrational questions
    final realNumQs = QuizBank.getQuestions(
      studentClass: 10,
      subject: 'Mathematics',
      chapter: 'Real Numbers',
      count: 5,
    );
    expect(realNumQs.length, 5);
    for (final q in realNumQs) {
      final text = '${q.question} ${q.explanation}'.toLowerCase();
      expect(RegExp(r'\bsin\b|\bmedian\b|\btrigonometr').hasMatch(text), false,
          reason: 'Real Numbers chapter should not mix Trigonometry/Statistics: ${q.question}');
    }

    // Class 12 Physics -> Dual Nature & Semiconductors
    final semiQs = QuizBank.getQuestions(
      studentClass: 12,
      subject: 'Physics',
      chapter: 'Dual Nature, Atoms & Semiconductors',
      count: 5,
    );
    expect(semiQs.length, 5);

    // Custom State Board fallback
    final customQs = QuizBank.getQuestions(
      studentClass: 10,
      subject: 'Marathi',
      chapter: 'Vyakaran',
      count: 5,
    );
    expect(customQs.length, 5);
  });

  testWidgets('AuthChoiceScreen shows ONLY Google social login (no Apple/Microsoft)',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const AuthChoiceScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('google_signin_btn')), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byIcon(Icons.apple), findsNothing);
  });

  testWidgets('StudentDetailsScreen avatar picker renders all 8 avatars in Wrap without clipping',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const StudentDetailsScreen()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(StudentAvatar), findsNWidgets(8));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Robot3DMascot adapts cleanly to both Light Mode and Dark Mode',
      (WidgetTester tester) async {
    isDarkNotifier.value = false;
    await tester.pumpWidget(_wrap(const Scaffold(body: Center(child: Robot3DMascot(size: 72)))));
    await tester.pump();
    expect(tester.takeException(), isNull);

    isDarkNotifier.value = true;
    await tester.pumpWidget(_wrap(const Scaffold(body: Center(child: Robot3DMascot(size: 72)))));
    await tester.pump();
    expect(tester.takeException(), isNull);
    isDarkNotifier.value = false;
  });

  testWidgets('HomeScreen removes Learn tab (keeps Home, Progress, Profile)',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const HomeScreen(studentClass: 10, studentName: 'Taniya')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Learn'), findsNothing);
  });

  testWidgets('ProgressScreen displays Chapters checklist tab & attempted Quiz Marks',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'local_recent_quiz_attempts_v1': jsonEncode([
        {
          'id': 'q1',
          'subject': 'Science',
          'chapter': 'Light — Reflection & Refraction',
          'correct': 4,
          'total': 5,
          'score_percent': 80.0,
          'completed_at': DateTime.now().toIso8601String(),
        }
      ]),
    });

    await tester.pumpWidget(_wrap(const ProgressScreen(initialTab: 2)));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Chapters'), findsOneWidget);
    expect(find.text('Quiz Marks'), findsOneWidget);
    expect(find.text('Marks: 4 / 5'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets('ShimmerListSkeleton renders at compact height 74 without overflow',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(20),
            child: ShimmerListSkeleton(includeHero: true, itemCount: 3, itemHeight: 74),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('BrainBreakMenu renders all 4 detailed production games',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const BrainBreakMenu()));
    await tester.pumpAndSettle();

    expect(find.text('Quick Math Sprint'), findsOneWidget);
    expect(find.text('Formula & GK Blitz'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();

    expect(find.text('Memory Match'), findsOneWidget);
    expect(find.text('Tic-Tac-Toe vs Learn Buddy Mentor'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Marksheet upload screen displays clean English instructions even if locale is hi',
      (WidgetTester tester) async {
    languageNotifier.value = 'hi';
    await tester.pumpWidget(
      _wrap(const StudentDetailsScreen(startAtMarksheet: true)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Upload Your Marksheet'), findsOneWidget);
    expect(find.textContaining('verify your student name'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Choose File'), findsOneWidget);
    languageNotifier.value = 'en';
  });

  test('All 106 Class 12 PCM/PCB & Humanities chapters have static Flashcards, Cheat Sheets & Quizzes', () {
    const expectedCounts = <String, int>{
      'Physics': 14,
      'Chemistry': 10,
      'Mathematics': 13,
      'Biology': 13,
      'History': 12,
      'Political Science': 15,
      'Geography': 15,
      'Economics': 14,
    };

    int totalChapters = 0;
    for (final entry in expectedCounts.entries) {
      final chapters = StaticCurriculum.getChapters(12, entry.key);
      expect(chapters.length, entry.value, reason: '${entry.key} chapter count mismatch');
      totalChapters += chapters.length;

      for (final ch in chapters) {
        final sheet = StaticStudyBank.getCheatSheet(
          studentClass: 12,
          subject: entry.key,
          chapter: ch,
        );
        expect(sheet, isNotNull, reason: 'Missing Cheat Sheet for ${entry.key} -> $ch');
        expect(sheet!.keyFormulas.length, greaterThanOrEqualTo(3));
        expect(sheet.definitions.length, greaterThanOrEqualTo(2));
        expect(sheet.highYieldPoints.length, greaterThanOrEqualTo(3));

        final deck = StaticStudyBank.getFlashcardDeck(
          studentClass: 12,
          subject: entry.key,
          chapter: ch,
        );
        expect(deck, isNotNull, reason: 'Missing Flashcard Deck for ${entry.key} -> $ch');
        expect(deck!.cards.length, greaterThanOrEqualTo(6));

        final quiz = QuizBank.getQuestions(
          studentClass: 12,
          subject: entry.key,
          chapter: ch,
          count: 5,
        );
        expect(quiz.length, 5, reason: 'Missing 5 MCQs for ${entry.key} -> $ch');
      }
    }

    expect(totalChapters, 106);

    // Verify "Polity" alias resolves seamlessly to all 15 Political Science chapters
    final polityChaps = StaticCurriculum.getChapters(12, 'Polity');
    expect(polityChaps.length, 15);
    final politySheet = StaticStudyBank.getCheatSheet(
      studentClass: 12,
      subject: 'Polity',
      chapter: 'The Crisis of Democratic Order',
    );
    expect(politySheet, isNotNull);
    expect(
      politySheet!.keyFormulas.map((f) => '${f['name']} ${f['formula']}').join(' '),
      contains('352'),
    );
  });
}
