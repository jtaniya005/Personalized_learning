import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_buddy_app/screens/ai_chat_screen.dart';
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
  testWidgets('Pure Text Chat starts clean with Learn Buddy Mentor and zero voice/mic/play UI',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(const AiChatScreen(studentClass: 10, studentName: 'Riya')),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Mentor name is Learn Buddy Mentor
    expect(find.text('Learn Buddy Mentor'), findsOneWidget);

    // Clean fresh greeting only (quick prompt grid visible = starter state, no old history loaded)
    expect(find.textContaining("I'm Learn Buddy Mentor"), findsOneWidget);
    expect(find.text('Try asking about'), findsOneWidget);

    // Zero voice controls in pure text chat mode
    expect(find.byKey(const Key('play_audio_btn_0')), findsNothing);
    expect(find.text('Play'), findsNothing);
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
  });
}
