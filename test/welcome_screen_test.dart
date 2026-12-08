import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/presentation/welcome_screen.dart';

void main() {
  testWidgets('professional welcome screen fits a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: WelcomeScreen(
          onGetStarted: () => started = true,
          onSignIn: () {},
          onSkip: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Learn. Trade.\nGrow with TradeX.'), findsOneWidget);
    expect(find.text('Create New Account'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Create New Account'));
    expect(started, isTrue);
  });
  testWidgets('dark onboarding uses two shared filled actions', (tester) async {
    var signedIn = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: WelcomeScreen(
          onGetStarted: () {},
          onSignIn: () => signedIn = true,
          onSkip: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, 'Create New Account'),
      findsOneWidget,
    );
    final signIn = find.widgetWithText(FilledButton, 'Sign In');
    expect(signIn, findsOneWidget);
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    expect(signedIn, isTrue);
  });
}
