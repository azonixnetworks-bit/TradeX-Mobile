import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/domain/user_facing_exception.dart';
import 'package:tradex_mobile/features/auth/domain/repositories/auth_repositories.dart';
import 'package:tradex_mobile/features/auth/domain/services/quick_unlock_service.dart';
import 'package:tradex_mobile/features/auth/presentation/staged_login_screen.dart';

void main() {
  testWidgets('registered mobile is masked until the user edits it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? submittedPhone;
    await tester.pumpWidget(
      MaterialApp(
        home: StagedLoginScreen(
          initialMobileLogin: const SavedMobileLogin(
            phone: '+94711133050',
            countryCode: 'LK',
            countryName: 'Sri Lanka',
            dialCode: '94',
          ),
          onBack: () {},
          onForgotPassword: () {},
          onCreateAccount: () {},
          onAuthenticated: () {},
          onLogin: ({
            required email,
            required password,
            totpCode,
            recoveryCode,
            quickUnlockMethod,
            quickUnlockPin,
          }) async {},
          onGoogleLogin: ({required idToken, required totpCode}) async {},
          onPhoneLogin: ({required phone, required password}) async {
            submittedPhone = phone;
            return true;
          },
          onConfigureQuickUnlock: ({
            required biometricEnabled,
            required passcodeEnabled,
            required totpCode,
            pin,
          }) async {},
          quickUnlockService: _UnusedQuickUnlockService(),
        ),
      ),
    );

    await tester.tap(find.text('Continue with Mobile'));
    await tester.pumpAndSettle();
    expect(find.text('71***50'), findsOneWidget);

    await tester.tap(find.byKey(const Key('login_mobile')));
    await tester.pump();
    expect(find.text('711133050'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login_password')),
      'StrongPass123!',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(submittedPhone, '+94711133050');
  });

  testWidgets(
    'returning user can choose mobile and submit number with password',
    (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? submittedPhone;
      String? submittedPassword;
      var authenticated = false;
      await tester.pumpWidget(
        MaterialApp(
          home: StagedLoginScreen(
            onBack: () {},
            onForgotPassword: () {},
            onCreateAccount: () {},
            onAuthenticated: () => authenticated = true,
            onLogin: ({
              required email,
              required password,
              totpCode,
              recoveryCode,
              quickUnlockMethod,
              quickUnlockPin,
            }) async {},
            onGoogleLogin: ({required idToken, required totpCode}) async {},
            onPhoneLogin: ({required phone, required password}) async {
              submittedPhone = phone;
              submittedPassword = password;
              return true;
            },
            onConfigureQuickUnlock: ({
              required biometricEnabled,
              required passcodeEnabled,
              required totpCode,
              pin,
            }) async {},
            quickUnlockService: _UnusedQuickUnlockService(),
          ),
        ),
      );

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Email'), findsOneWidget);
      expect(find.text('Continue with Mobile'), findsOneWidget);

      await tester.tap(find.text('Continue with Mobile'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_country')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('login_mobile')),
        '0771234567',
      );
      await tester.enterText(
        find.byKey(const Key('login_password')),
        'StrongPass123!',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(submittedPhone, '+94771234567');
      expect(submittedPassword, 'StrongPass123!');
      expect(authenticated, isTrue);
    },
  );

  testWidgets(
    'mobile login displays API errors instead of appearing inactive',
    (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: StagedLoginScreen(
            onBack: () {},
            onForgotPassword: () {},
            onCreateAccount: () {},
            onAuthenticated: () {},
            onLogin: ({
              required email,
              required password,
              totpCode,
              recoveryCode,
              quickUnlockMethod,
              quickUnlockPin,
            }) async {},
            onGoogleLogin: ({required idToken, required totpCode}) async {},
            onPhoneLogin: ({required phone, required password}) async {
              throw const UserFacingFailure(
                message: 'The mobile number or password is incorrect.',
              );
            },
            onConfigureQuickUnlock: ({
              required biometricEnabled,
              required passcodeEnabled,
              required totpCode,
              pin,
            }) async {},
            quickUnlockService: _UnusedQuickUnlockService(),
          ),
        ),
      );

      await tester.tap(find.text('Continue with Mobile'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_mobile')),
        '0771234567',
      );
      await tester.enterText(
        find.byKey(const Key('login_password')),
        'WrongPass!',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(
        find.text('The mobile number or password is incorrect.'),
        findsOneWidget,
      );
    },
  );
}

class _UnusedQuickUnlockService implements QuickUnlockService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
