import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/domain/user_facing_exception.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/domain/entities/registration_session.dart';
import 'package:tradex_mobile/features/auth/domain/repositories/auth_repositories.dart';
import 'package:tradex_mobile/features/auth/domain/repositories/pending_registration_repository.dart';
import 'package:tradex_mobile/features/auth/domain/services/quick_unlock_service.dart';
import 'package:tradex_mobile/features/auth/presentation/auth_flow_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/registration_details_screen.dart';
import 'package:tradex_mobile/features/auth/presentation/registration_pending_dashboard_screen.dart';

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
        final checkbox = find.descendant(
          of: find.byType(CheckboxListTile).at(index),
          matching: find.byType(Checkbox),
        );
        await tester.ensureVisible(checkbox);
        await tester.pump();
        await tester.tap(checkbox);
        await tester.pump();
      }
      await tester.ensureVisible(find.text('Continue'));
      await tester.pump();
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

  testWidgets('new TradeX screen exposes the simplified signup methods', (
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
    await tester.tap(find.text('Create New Account'));
    await tester.pumpAndSettle();

    expect(find.text('Sign Up with Google'), findsOneWidget);
    expect(find.text('Sign Up with Email'), findsOneWidget);
    expect(find.text('Sign Up with Mobile Number'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fresh email signup can retry a failed OTP request', (
    tester,
  ) async {
    usePhone(tester);
    final auth = _RetryEmailSignupRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: AuthFlowScreen(
          authRepository: auth,
          registrationRepository: _LanguageCaptureRegistrationRepository(),
          passwordRecoveryRepository: _UnusedRecoveryRepository(),
          quickUnlockService: _UnusedQuickUnlockService(),
          pendingRegistrationRepository: _MemoryPendingRegistrationRepository(),
          onAuthenticated: () {},
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.tap(find.text('Create New Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Up with Email'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New User');
    await tester.enterText(fields.at(1), 'new-user@example.test');
    await tester.enterText(fields.at(2), 'SamplePass1!');
    await tester.enterText(fields.at(3), 'SamplePass1!');
    final submit = find.text('Create Account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(
      find.text('Email verification code could not be delivered.'),
      findsOneWidget,
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(auth.attempts, 2);
    expect(find.text('Verify Your Email'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registered user reopens directly on Welcome back', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: AuthFlowScreen(
          authRepository: _UnauthenticatedRepository(completed: true),
          registrationRepository: _LanguageCaptureRegistrationRepository(),
          passwordRecoveryRepository: _UnusedRecoveryRepository(),
          quickUnlockService: _UnusedQuickUnlockService(),
          pendingRegistrationRepository: _MemoryPendingRegistrationRepository(),
          onAuthenticated: () {},
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Create New Account'), findsNothing);
    final remember = tester.widget<SwitchListTile>(
      find.byKey(const ValueKey('welcome-remember-device')),
    );
    expect(remember.value, isFalse);
    expect(remember.onChanged, isNull);
  });

  testWidgets('returning PIN user gets a passcode popup automatically', (
    tester,
  ) async {
    usePhone(tester);
    var unlocks = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: AuthFlowScreen(
          authRepository: _UnauthenticatedRepository(),
          registrationRepository: _LanguageCaptureRegistrationRepository(),
          passwordRecoveryRepository: _UnusedRecoveryRepository(),
          quickUnlockService: _UnusedQuickUnlockService(),
          pendingRegistrationRepository: _MemoryPendingRegistrationRepository(),
          quickUnlockConfig: const QuickUnlockConfig(
            method: 'PIN',
            email: '',
            credentialId: 'test-credential',
            pinSalt: 'test-salt',
            pinHash: 'test-hash',
          ),
          onQuickUnlock: () async {
            unlocks++;
          },
          onAuthenticated: () {},
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final popup = find.byType(AlertDialog);
    expect(
      find.descendant(of: popup, matching: find.byType(TextField)),
      findsOneWidget,
    );
    expect(unlocks, 0);
    await tester.tap(find.text('Sign in another way'));
    await tester.pumpAndSettle();
    expect(popup, findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
    final remember = find.byKey(const ValueKey('welcome-remember-device'));
    expect(tester.widget<SwitchListTile>(remember).value, isTrue);
    await tester.tap(remember);
    await tester.pumpAndSettle();
    expect(find.text('Enter passcode'), findsNothing);
    await tester.tap(remember);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter passcode'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(popup, findsOneWidget);
    expect(unlocks, 0);
  });

  testWidgets('returning fingerprint user is prompted once without a tap', (
    tester,
  ) async {
    usePhone(tester);
    final quickUnlock = _CancelledFingerprintService();
    var unlocks = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: AuthFlowScreen(
          authRepository: _UnauthenticatedRepository(),
          registrationRepository: _LanguageCaptureRegistrationRepository(),
          passwordRecoveryRepository: _UnusedRecoveryRepository(),
          quickUnlockService: quickUnlock,
          pendingRegistrationRepository: _MemoryPendingRegistrationRepository(),
          quickUnlockConfig: const QuickUnlockConfig(
            method: 'BIOMETRIC',
            email: '',
            credentialId: 'test-credential',
          ),
          onQuickUnlock: () async {
            unlocks++;
          },
          onAuthenticated: () {},
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(quickUnlock.prompts, 1);
    expect(unlocks, 0);
    expect(find.text('Continue with Mobile'), findsOneWidget);
    await tester.tap(find.text('Use fingerprint'));
    await tester.pumpAndSettle();
    expect(quickUnlock.prompts, 2);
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
  _UnauthenticatedRepository({this.completed = false});

  final bool completed;

  @override
  Future<bool> hasCompletedFirstLogin() async => completed;

  @override
  Future<SavedMobileLogin?> readSavedMobileLogin() async => null;

  @override
  Future<void> saveMobileLogin(SavedMobileLogin value) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RetryEmailSignupRepository extends _UnauthenticatedRepository
    implements SimplifiedEmailAuthContract {
  int attempts = 0;

  @override
  Future<EmailAuthChallenge> startEmailAuth({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    if (++attempts == 1) {
      throw const UserFacingFailure(
        message: 'Email verification code could not be delivered.',
        statusCode: 503,
      );
    }
    return EmailAuthChallenge(
      id: 'test-challenge',
      token: 'test-token',
      email: email,
    );
  }
}

class _UnusedRecoveryRepository implements PasswordRecoveryRepositoryContract {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedQuickUnlockService implements QuickUnlockService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CancelledFingerprintService extends _UnusedQuickUnlockService {
  int prompts = 0;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return false;
  }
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
