import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_buddy_app/screens/student_details_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Subjects update on class change', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    languageNotifier.value = 'en';

    await tester.pumpWidget(
      AppThemeScope(
        notifier: isDarkNotifier,
        child: AppLocale(
          notifier: languageNotifier,
          child: const MaterialApp(home: StudentDetailsScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Verify Class 10 subjects are present by default
    expect(find.text('Mathematics'), findsWidgets);

    // Switch to Class 12
    await tester.ensureVisible(find.text('Class 12th'));
    await tester.tap(find.text('Class 12th'));
    await tester.pump(const Duration(milliseconds: 200));

    // Tap Science (PCB) stream
    await tester.ensureVisible(find.text('Science (PCB)'));
    await tester.tap(find.text('Science (PCB)'));
    await tester.pump(const Duration(milliseconds: 200));

    // Verify PCB subjects appear
    expect(find.text('Physics'), findsWidgets);
    expect(find.text('Biology'), findsWidgets);
  });
}
