import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_buddy_app/screens/auth_choice_screen.dart';
import 'package:learn_buddy_app/screens/register_screen.dart';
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
  testWidgets('RegisterScreen validates email and shows Send Verification OTP button',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const RegisterScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('send_register_otp_btn')), findsOneWidget);
    expect(find.text('Send Verification OTP'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('register_name_input')), 'Taniya');
    await tester.enterText(find.byKey(const Key('register_email_input')), 'invalid-email');
    await tester.enterText(find.byKey(const Key('register_password_input')), 'secret123');
    await tester.enterText(find.byKey(const Key('register_confirm_password_input')), 'secret123');

    await tester.ensureVisible(find.byKey(const Key('send_register_otp_btn')));
    await tester.tap(find.byKey(const Key('send_register_otp_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a valid email address.'), findsOneWidget);
  });

  testWidgets('AuthChoiceScreen Sign Up tab requires Email OTP verification',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const AuthChoiceScreen()));
    await tester.pumpAndSettle();

    // Switch to Sign Up tab
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auth_send_otp_btn')), findsOneWidget);
    expect(find.text('Send Verification OTP'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('auth_name_input')), 'Taniya');
    await tester.enterText(find.byKey(const Key('auth_email_input')), 'bad-email');
    await tester.enterText(find.byKey(const Key('auth_password_input')), 'secret123');
    await tester.enterText(
      find.byKey(const Key('auth_confirm_password_input')),
      'secret123',
    );

    await tester.ensureVisible(find.byKey(const Key('auth_send_otp_btn')));
    await tester.tap(find.byKey(const Key('auth_send_otp_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a valid email address.'), findsOneWidget);
  });
}
