import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tradex_mobile/core/auth/auth_session.dart';
import 'package:tradex_mobile/core/auth/secure_session_store.dart';
import 'package:tradex_mobile/core/device/device_identity.dart';
import 'package:tradex_mobile/core/network/tradex_api_client.dart';
import 'package:tradex_mobile/core/preferences/app_preferences.dart';
import 'package:tradex_mobile/core/profile/pending_financial_form_store.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/data/auth_repository.dart';
import 'package:tradex_mobile/features/home/presentation/home_dashboard_screen.dart';
import 'package:tradex_mobile/features/home/home_dependencies.dart';
import 'package:tradex_mobile/features/profile/presentation/withdrawal_method_screen.dart';
import 'package:tradex_mobile/features/profile/profile_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final theme in <ThemeData>[TradeXTheme.light, TradeXTheme.dark]) {
    testWidgets(
      'dashboard navigation has no outline in ${theme.brightness.name} mode',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await AppPreferences.instance.load();
        final store = SecureSessionStore();
        final device = DeviceIdentity(store);
        final api = TradeXApiClient(store, device);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: HomeDashboardScreen(
              onLogout: () async {},
              onForgetDevice: () async {},
              onLogoutAll: () async {},
              dependencies: HomeDependencies(
                api,
                AuthRepository(api, store, device),
              ),
            ),
          ),
        );

        final surface = tester.widget<Container>(
          find.byKey(const ValueKey('dashboard-nav-surface')),
        );
        final decoration = surface.decoration! as BoxDecoration;
        expect(decoration.border, isNull);
        expect(
          find.byKey(const ValueKey('dashboard-nav-selected-0')),
          findsOneWidget,
        );
        final selectedCircle = find.byKey(
          const ValueKey('dashboard-nav-selected-0'),
        );
        final surfaceFinder = find.byKey(
          const ValueKey('dashboard-nav-surface'),
        );
        final circleSize = tester.getSize(selectedCircle);
        final floatedHeight =
            tester.getTopLeft(surfaceFinder).dy -
            tester.getTopLeft(selectedCircle).dy;
        expect(circleSize, const Size.square(54));
        expect(floatedHeight / circleSize.height, closeTo(.6, .02));
        final nav = find.byKey(const ValueKey('dashboard-nav-root'));
        expect(
          find.descendant(of: nav, matching: find.text('Home')),
          findsOneWidget,
        );
        for (final label in const [
          'Learn',
          'Trade Ideas',
          'Affiliate',
          'Profile',
        ]) {
          expect(
            find.descendant(of: nav, matching: find.text(label)),
            findsNothing,
          );
        }
      },
    );
  }

  testWidgets('rapid tab changes paint only the selected dashboard screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = TradeXApiClient(store, device);
    ProfileDependenciesRegistry.configure(ProfileDependencies(api));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
          ),
        ),
      ),
    );

    expect(find.byKey(const PageStorageKey('home-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('profile-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-5')));
    await tester.pump();
    expect(find.byKey(const PageStorageKey('home-tab')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('profile-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('home-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-4')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('trade-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('profile-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('affiliate-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('profile-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('ideas-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('affiliate-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('home-tab')), findsOneWidget);
    expect(find.byKey(const PageStorageKey('ideas-tab')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-6')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const PageStorageKey('market-tab')), findsOneWidget);
    expect(find.text('Market Screener'), findsOneWidget);
    expect(AppPreferences.instance.dashboardTab, 6);
  });

  testWidgets('horizontal swipes move to next and previous dashboard tabs', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tradex.learn_language_selected': true,
    });
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = TradeXApiClient(store, device);

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
          ),
        ),
      ),
    );

    // Start outside horizontally scrollable home carousels so this gesture
    // represents the dashboard-level page swipe.
    await tester.drag(
      find.byKey(const ValueKey('dashboard-swipe-next')),
      const Offset(-220, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const PageStorageKey('market-tab')), findsOneWidget);
    final marketLabel = find.byKey(const ValueKey('dashboard-nav-label-6'));
    final marketCircle = find.byKey(const ValueKey('dashboard-nav-selected-6'));
    expect(marketLabel, findsOneWidget);
    expect(
      tester.getCenter(marketCircle).dx,
      closeTo(
        tester.getCenter(find.byKey(const ValueKey('dashboard-nav-item-6'))).dx,
        1,
      ),
    );
    final gap =
        tester.getTopLeft(marketLabel).dy -
        tester.getBottomLeft(marketCircle).dy;
    expect(gap, inInclusiveRange(0, 12));
    final visualOrder = [0, 6, 1, 2, 3, 4, 5];
    final centers = [
      for (final index in visualOrder)
        tester.getCenter(find.byKey(ValueKey('dashboard-nav-item-$index'))).dx,
    ];
    expect(centers, orderedEquals([...centers]..sort()));
    expect(find.byKey(const ValueKey('dashboard-nav-label-0')), findsNothing);

    final pageView = find.byKey(const ValueKey('main-menu-page-view'));
    final leftEdge = tester.getTopLeft(pageView).dx;
    final learnPage = find.byKey(const PageStorageKey('learn-tab'));
    final marketPage = find.byKey(const PageStorageKey('market-tab'));
    await tester.drag(
      find.byKey(const ValueKey('dashboard-swipe-next')),
      const Offset(-220, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getTopLeft(learnPage).dx, greaterThan(leftEdge));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.drag(
      find.byKey(const ValueKey('dashboard-swipe-previous')),
      const Offset(220, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getTopLeft(marketPage).dx, lessThan(leftEdge));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.drag(
      find.byKey(const ValueKey('dashboard-swipe-previous')),
      const Offset(220, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const PageStorageKey('home-tab')), findsOneWidget);
    expect(find.byKey(const ValueKey('dashboard-nav-label-0')), findsOneWidget);
  });

  testWidgets('nested back pops route and root back backgrounds Android task', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tradex.dashboard.selected_tab': 3,
    });
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = TradeXApiClient(store, device);
    final calls = <MethodCall>[];
    const channel = MethodChannel(
      'com.azonixnetworks.tradex_mobile/app_lifecycle',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
          ),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('dashboard-nav-selected-3')),
      findsOneWidget,
    );

    Navigator.of(tester.element(find.byType(HomeDashboardScreen))).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Nested route')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final nestedNavigator = Navigator.of(
      tester.element(find.text('Nested route')),
    );
    expect(nestedNavigator.canPop(), isTrue);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Nested route'), findsNothing);
    expect(calls, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(calls.map((call) => call.method), contains('moveTaskToBack'));
    expect(AppPreferences.instance.dashboardTab, 3);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('restores a pending bank verification route after recreation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final now = DateTime.now();
    await store.writeSession(
      AuthSession(
        accessToken: 'access',
        refreshToken: 'refresh',
        accessExpiresAt: now.add(const Duration(hours: 1)),
        refreshExpiresAt: now.add(const Duration(days: 1)),
        sessionUuid: 'route-restoration-session',
        user: const {'id': 7},
      ),
    );
    await PendingFinancialFormStore().writeWithdrawal(
      PendingFinancialFormDraft(
        method: 'localBank',
        accountHolder: 'Test Customer',
        bankName: 'Bank of Ceylon',
        bankBranch: 'Gampaha Branch',
        accountNumber: '1234567890',
        accountNumberConfirmation: '1234567890',
        awaitingTotp: true,
        updatedAt: now,
      ),
    );
    final device = DeviceIdentity(store);
    final api = TradeXApiClient(store, device);
    ProfileDependenciesRegistry.configure(ProfileDependencies(api));

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(WithdrawalMethodScreen), findsOneWidget);
    expect(
      find.byKey(
        const ValueKey('dashboard-nav-selected-4'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });
}
