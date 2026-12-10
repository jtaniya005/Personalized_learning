import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:learn_buddy_app/models/quiz_bank.dart';
import 'package:learn_buddy_app/screens/games/brain_break_menu.dart';
import 'package:learn_buddy_app/screens/student_details_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';
import 'package:learn_buddy_app/widgets/shimmer_loader.dart';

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
  });

  test('QuizBank returns instant questions for all Class 10, Class 12 & custom subjects', () {
    const class10Subjects = [
      'Mathematics',
      'Science',
      'Social Science',
      'English',
      'Hindi',
      'Computer Applications',
      'Information Technology',
    ];
    for (final s in class10Subjects) {
      final qs = QuizBank.getQuestions(studentClass: 10, subject: s, count: 5);
      expect(qs.length, 5, reason: 'Class 10 $s should have 5 questions');
      for (final q in qs) {
        expect(q.options.length, 4);
        expect(q.correctIndex, inInclusiveRange(0, 3));
        expect(q.explanation.isNotEmpty, true);
      }
    }

    const class12Subjects = [
      'Mathematics',
      'Physics',
      'Chemistry',
      'Biology',
      'English',
      'Computer Science',
      'Accountancy',
      'Business Studies',
      'Economics',
      'History',
      'Political Science',
      'Geography',
    ];
    for (final s in class12Subjects) {
      final qs = QuizBank.getQuestions(studentClass: 12, subject: s, count: 5);
      expect(qs.length, 5, reason: 'Class 12 $s should have 5 questions');
    }

    // Custom state board subject fallback
    final customQs = QuizBank.getQuestions(studentClass: 10, subject: 'Marathi', count: 5);
    expect(customQs.length, 5);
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
    expect(find.text('Tic-Tac-Toe vs midnight_skipper'), findsOneWidget);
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
}
