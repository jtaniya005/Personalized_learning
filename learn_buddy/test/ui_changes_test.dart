import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_buddy_app/screens/ai_chat_screen.dart';
import 'package:learn_buddy_app/screens/home_screen.dart';
import 'package:learn_buddy_app/screens/settings_screen.dart';
import 'package:learn_buddy_app/state/app_settings.dart';
import 'package:learn_buddy_app/widgets/three_d_icons.dart';

Widget _wrapWithApp(Widget child) {
  return AppThemeScope(
    notifier: isDarkNotifier,
    child: AppLocale(
      notifier: languageNotifier,
      child: MaterialApp(home: child),
    ),
  );
}

void main() {
  testWidgets('HomeScreen shows 3D Robot FAB without Ask Buddy text and without Careers tile',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithApp(const HomeScreen(studentClass: 10, studentName: 'Amit Singh')),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(AnimatedRobot3DFab), findsOneWidget);
    expect(find.text('Ask Buddy'), findsNothing);
    expect(find.text('Careers'), findsNothing);
    expect(find.text('Pomodoro'), findsOneWidget);
    expect(find.text('AI Quiz'), findsOneWidget);
  });

  testWidgets('SettingsScreen edit sheet allows editing name, class, and marks',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithApp(
        const SettingsScreen(
          studentClass: 10,
          studentName: 'Amit Singh',
          avatarIndex: 0,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Class 10'), findsOneWidget);
    expect(find.text('Class 12'), findsOneWidget);
    expect(find.text('Subjects & Marks'), findsOneWidget);
    expect(find.text('Add Subject'), findsOneWidget);
  });

  testWidgets('AiChatScreen shows Chat History and New Chat icons',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithApp(const AiChatScreen(studentClass: 10, studentName: 'Amit')),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    expect(find.byIcon(Icons.add_comment_rounded), findsOneWidget);
    expect(find.byTooltip('Chat History'), findsOneWidget);
    expect(find.byTooltip('New Chat'), findsOneWidget);
  });
}
