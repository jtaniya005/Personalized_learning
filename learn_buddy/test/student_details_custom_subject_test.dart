import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_buddy_app/screens/student_details_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';

Widget _wrapScreen(Widget child) {
  return AppThemeScope(
    notifier: isDarkNotifier,
    child: AppLocale(
      notifier: languageNotifier,
      child: MaterialApp(home: child),
    ),
  );
}

void main() {
  testWidgets('User can add and remove custom State Board subjects',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapScreen(const StudentDetailsScreen()),
    );
    await tester.pumpAndSettle();

    // Select State Board and verify helper hint appears
    await tester.ensureVisible(find.text('State Board'));
    await tester.tap(find.text('State Board'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Have an additional State Board subject? Tap "+ Add Subject" to include it.',
      ),
      findsOneWidget,
    );

    // Initially 5 default Class 10 subjects selected
    expect(find.text('5 selected'), findsOneWidget);

    // Tap "+ Add Subject" chip to expand custom input
    final addChip = find.byKey(const Key('add_subject_chip'));
    await tester.ensureVisible(addChip);
    await tester.tap(addChip);
    await tester.pumpAndSettle();

    final input = find.byKey(const Key('custom_subject_input'));
    final confirmBtn = find.byKey(const Key('confirm_add_subject_btn'));
    expect(input, findsOneWidget);
    expect(confirmBtn, findsOneWidget);

    // Add a custom State Board subject: Marathi
    await tester.enterText(input, 'Marathi');
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(find.text('Marathi'), findsOneWidget);
    expect(find.text('6 selected'), findsOneWidget);

    // Adding the same subject again shows duplicate error instead of duplicating
    await tester.enterText(input, 'marathi');
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(find.text('"Marathi" is already in your subjects.'), findsOneWidget);
    expect(find.text('6 selected'), findsOneWidget);

    // Quick-add an additional subject suggestion: Sanskrit
    final sanskritQuickChip = find.text('+ Sanskrit');
    await tester.ensureVisible(sanskritQuickChip);
    await tester.tap(sanskritQuickChip);
    await tester.pumpAndSettle();

    expect(find.text('Sanskrit'), findsOneWidget);
    expect(find.text('7 selected'), findsOneWidget);

    // Remove custom subject Marathi via its InputChip delete icon
    final marathiChip = find.ancestor(
      of: find.text('Marathi'),
      matching: find.byType(InputChip),
    );
    expect(marathiChip, findsOneWidget);
    final deleteIcon = find.descendant(
      of: marathiChip,
      matching: find.byIcon(Icons.close_rounded),
    );
    await tester.ensureVisible(deleteIcon);
    await tester.tap(deleteIcon);
    await tester.pumpAndSettle();

    expect(find.text('Marathi'), findsNothing);
    expect(find.text('6 selected'), findsOneWidget);
  });

  testWidgets('Existing custom subjects from initialUser are displayed as chips',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapScreen(
        const StudentDetailsScreen(
          initialUser: {
            'name': 'Riya',
            'student_class': 10,
            'board': 'State Board',
            'previous_class_percentage': 86.5,
            'subjects': ['Mathematics', 'Science', 'Gujarati', 'Drawing'],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4 selected'), findsOneWidget);
    expect(find.text('Gujarati'), findsOneWidget);
    expect(find.text('Drawing'), findsOneWidget);

    final pctField = tester.widget<TextField>(
      find.byKey(const Key('previous_percentage_input')),
    );
    expect(pctField.controller?.text, '86.5');
    expect(find.text('Previous Class (9th) Percentage %'), findsOneWidget);

    // Switching to Class 12 updates label to Previous Class (11th)
    await tester.ensureVisible(find.text('Class 12th'));
    await tester.tap(find.text('Class 12th'));
    await tester.pumpAndSettle();
    expect(find.text('Previous Class (11th) Percentage %'), findsOneWidget);
  });
}
