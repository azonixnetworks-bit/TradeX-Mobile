import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/domain/entities/registration_session.dart';
import 'package:tradex_mobile/features/auth/domain/repositories/auth_repositories.dart';
import 'package:tradex_mobile/features/auth/domain/repositories/pending_registration_repository.dart';
import 'package:tradex_mobile/features/auth/domain/services/quick_unlock_service.dart';
import 'package:tradex_mobile/features/auth/presentation/auth_flow_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/registration_details_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/registration_pending_dashboard_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/widgets/auth_form_components.dart';

void main() {
  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('valid referral shows green confirmation after debounce', (
    tester,
  ) async {
    usePhone(tester);
    var validations = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: RegistrationDetailsScreen(
          onBack: () {},
          onContinue: ({
            required countryCode,
            required phone,
            required referralCode,
          }) async {},
          onCheckReferralCode: (code) async {
            validations++;
            return code == 'VALID2026';
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(2), 'valid2026');
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(validations, 1);
    expect(find.text('Valid referral code'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('referral field is optional and empty is not validated', (
    tester,
  ) async {
    usePhone(tester);
    var validations = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: RegistrationDetailsScreen(
          onBack: () {},
          onContinue: ({
            required countryCode,
            required phone,
            required referralCode,
          }) async {},
          onCheckReferralCode: (_) async {
            validations++;
            return false;
          },
        ),
      ),
    );

    expect(find.text('Referral Code (Optional)'), findsOneWidget);
    expect(find.text('Referral code is required.'), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    expect(validations, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Continue accepts empty referral without calling validation API',
    (tester) async {
      usePhone(tester);
      String? submittedReferral;
      var validationCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: TradeXTheme.light,
          home: RegistrationDetailsScreen(
            onBack: () {},
            onContinue:
                ({
                  required countryCode,
                  required phone,
                  required referralCode,
                }) async {
                  submittedReferral = referralCode;
                },
            onCheckReferralCode: (_) async {
              validationCalls++;
              return false;
            },
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField).at(1), '771234567');
      for (var index = 0; index < 3; index++) {
        final checkbox = find.byType(CheckboxListTile).at(index);
        await tester.ensureVisible(checkbox);
        await tester.tap(checkbox);
        await tester.pump();
      }
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(submittedReferral, '');
      expect(validationCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('invalid referral is shown and cannot be treated as valid', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: RegistrationDetailsScreen(
          onBack: () {},
          onContinue:
              ({
                required countryCode,
                required phone,
                required referralCode,
              }) async {
                fail('Invalid referral should not continue registration.');
              },
          onCheckReferralCode: (_) async => false,
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(2), 'INVALID2026');
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(
      find.text('Referral code is invalid or unavailable.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending dashboard shows verification dialog and keeps Later option',
    (tester) async {
      usePhone(tester);
      var verified = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: TradeXTheme.light,
          home: RegistrationPendingDashboardScreen(
            email: 'pending@example.test',
            onVerifyNow: () => verified = true,
            onExit: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Complete Your Verification'), findsOneWidget);
      await tester.tap(find.text('Complete Later'));
      await tester.pumpAndSettle();
      expect(find.text('TradeX Dashboard'), findsOneWidget);
      expect(verified, false);
      // Let framework report the full render diagnostic if the dialog overflows.
    },
  );

  testWidgets('selected learning language reaches registration start', (
    tester,
  ) async {
    usePhone(tester);
    final registration = _LanguageCaptureRegistrationRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: AuthFlowScreen(
          authRepository: _UnauthenticatedRepository(),
          registrationRepository: registration,
          passwordRecoveryRepository: _UnusedRecoveryRepository(),
          quickUnlockService: _UnusedQuickUnlockService(),
          pendingRegistrationRepository: _MemoryPendingRegistrationRepository(),
          onAuthenticated: () {},
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.tap(find.text('Get Started'));
    await tester.pump();

    final accountFields = find.byType(TextFormField);
    await tester.enterText(accountFields.at(0), 'Tamil Trader');
    await tester.enterText(accountFields.at(1), 'tamil@example.test');
    await tester.enterText(accountFields.at(2), 'Strong#Pass1');
    await tester.enterText(accountFields.at(3), 'Strong#Pass1');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Choose Your Language'), findsOneWidget);
    await tester.tap(find.text('Tamil'));
    final languageContinue = find.byWidgetPredicate(
      (widget) => widget is TradeXGoldButton && widget.label == 'Continue',
    );
    await tester.ensureVisible(languageContinue);
    tester.widget<TradeXGoldButton>(languageContinue).onPressed();
    await tester.pumpAndSettle();

    expect(find.text('Registration Details'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '771234567');
    for (var index = 0; index < 3; index++) {
      final checkbox = find.byType(CheckboxListTile).at(index);
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(registration.languageCode, 'ta');
    expect(find.text('Complete Your Verification'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _LanguageCaptureRegistrationRepository
    implements
        RegistrationRepositoryContract,
        RegistrationReferralValidatorContract {
  String? languageCode;

  @override
  Future<RegistrationSession> start({
    required String name,
    required String email,
    required String whatsappNumber,
    required String password,
    required String passwordConfirmation,
    required String countryCode,
    required String languageCode,
    required String referralCode,
  }) async {
    this.languageCode = languageCode;
    return RegistrationSession(
      id: 'registration-id',
      token: 'registration-token',
      expiresAt: DateTime.now().add(const Duration(minutes: 30)),
    );
  }

  @override
  Future<bool> validateReferralCode(String referralCode) async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnauthenticatedRepository implements AuthRepositoryContract {
  @override
  Future<bool> hasCompletedFirstLogin() async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedRecoveryRepository implements PasswordRecoveryRepositoryContract {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedQuickUnlockService implements QuickUnlockService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryPendingRegistrationRepository
    implements PendingRegistrationRepository {
  PendingRegistrationSnapshot? value;

  @override
  Future<void> save({
    required RegistrationSession session,
    required String name,
    required String email,
    required String phone,
  }) async {
    value = PendingRegistrationSnapshot(
      session: session,
      name: name,
      email: email,
      phone: phone,
    );
  }

  @override
  Future<PendingRegistrationSnapshot?> read() async => value;

  @override
  Future<void> clear() async => value = null;
}
