import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/features/auth/presentation/mobile_signup_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/mobile_password_setup_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/widgets/otp_verification_screen.dart';

void main() {
  testWidgets('mobile signup validates empty input and submits E164 number', (
    tester,
  ) async {
    MobileSignupSelection? submitted;

    await tester.pumpWidget(
      MaterialApp(
        home: MobileSignupScreen(
          onBack: () {},
          onContinue: (selection) async => submitted = selection,
        ),
      ),
    );

    expect(find.text('Create Account with Mobile Number'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Mobile number is required.'), findsOneWidget);
    expect(submitted, isNull);

    await tester.enterText(
      find.byKey(const Key('signup_mobile_number')),
      '0760430114',
    );
    await tester.enterText(
      find.byKey(const Key('mobile_signup_password')),
      'StrongPass123!',
    );
    await tester.enterText(
      find.byKey(const Key('mobile_signup_password_confirmation')),
      'StrongPass123!',
    );
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(submitted?.countryCode, 'LK');
    expect(submitted?.phone, '+94760430114');
    expect(submitted?.password, 'StrongPass123!');
    expect(submitted?.passwordConfirmation, 'StrongPass123!');
  });

  testWidgets('mobile OTP supports OS autofill and explicit paste', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MobileOtpVerificationScreen(
          subtitle: 'Enter the code.',
          channelLabel: 'Code sent.',
          onVerify: (_) async {},
          onResend: () async {},
          onBack: () {},
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
    expect(find.text('Paste code'), findsOneWidget);
    expect(find.text('Verify Code'), findsOneWidget);
  });

  testWidgets(
    'verified mobile user must create and confirm a strong password',
    (tester) async {
      String? password;
      await tester.pumpWidget(
        MaterialApp(
          home: MobilePasswordSetupScreen(
            onBack: () {},
            onContinue: (value, confirmation) async => password = value,
          ),
        ),
      );

      expect(find.text('Create Your Password'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('mobile_signup_password')),
        'StrongPass123!',
      );
      await tester.enterText(
        find.byKey(const Key('mobile_signup_password_confirmation')),
        'StrongPass123!',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(password, 'StrongPass123!');
    },
  );
}
