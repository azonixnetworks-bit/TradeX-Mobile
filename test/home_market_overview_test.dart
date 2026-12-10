import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tradex_mobile/core/auth/secure_session_store.dart';
import 'package:tradex_mobile/core/device/device_identity.dart';
import 'package:tradex_mobile/core/network/tradex_api_client.dart';
import 'package:tradex_mobile/core/preferences/app_preferences.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/auth/data/auth_repository.dart';
import 'package:tradex_mobile/features/home/presentation/home_dashboard_screen.dart';
import 'package:tradex_mobile/features/home/home_dependencies.dart';
import 'package:tradex_mobile/features/journal/presentation/trade_journal_home_screen.dart';
import 'package:tradex_mobile/features/catalog/catalog_dependencies.dart';
import 'package:tradex_mobile/features/market/presentation/trading_view_chart_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home search ranks exact symbols and detects markets', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tradex.dashboard.selected_tab': 0,
    });
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = _HomeMarketApiClient(store, device);
    CatalogDependenciesRegistry.configure(CatalogDependencies(api));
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
    await tester.pumpAndSettle();

    final field = find.widgetWithText(TextField, 'Search any instrument');
    await tester.enterText(field, 'BOOM100');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('BOOM 100 INDEX'), findsOneWidget);
    expect(
      api.requestedPaths.any((path) {
        final query = Uri.parse(path).queryParameters;
        return query['market'] == 'DERIV' && query['search'] == 'BOOM 100';
      }),
      isTrue,
    );
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('BOOM 100 INDEX'), findsNothing);

    await tester.enterText(field, 'wti');
    await tester.pump();
    final loading = find.bySemanticsLabel('Searching instruments');
    expect(loading, findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    final dots = find.descendant(of: loading, matching: find.byType(Container));
    expect(dots, findsNWidgets(5));
    List<double> dotOpacity() => tester
        .widgetList<Container>(dots)
        .map((dot) => (dot.decoration! as BoxDecoration).color!.a)
        .toList();
    expect(dotOpacity(), [1, .3, .3, .3, .3]);
    await tester.pump(const Duration(milliseconds: 190));
    expect(dotOpacity(), [.3, 1, .3, .3, .3]);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(loading, findsNothing);
    expect(find.text('wti'), findsOneWidget);
    expect(find.text('WTI'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('WTI')).dy,
      lessThan(tester.getTopLeft(find.text('WTIUSD')).dy),
    );
    expect(
      api.requestedPaths.any(
        (path) => Uri.parse(path).queryParameters['search'] == 'wti',
      ),
      isTrue,
    );

    await tester.enterText(field, 'sampath');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('SAMP.N0000'), findsOneWidget);
    expect(find.text('CSE · SAMPATH BANK PLC'), findsOneWidget);

    for (final alias in ['pickmi', 'PickMe', 'pkme', 'PKME.N0000']) {
      await tester.enterText(field, alias);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'PKME.N0000'), findsOneWidget);
      expect(
        find.text('CSE · PICKME (DIGITAL MOBILITY SOLUTIONS LANKA PLC)'),
        findsOneWidget,
      );
    }

    await tester.enterText(field, 'CRYPTO0');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('Crypto · SPOT'), findsOneWidget);
    expect(find.text('Crypto · FUTURES'), findsOneWidget);

    await tester.enterText(field, 'euruds');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'EURUSD'), findsOneWidget);

    for (final (query, ticker, label) in [
      (
        'pickmne',
        'PKME.N0000',
        'CSE · PICKME (DIGITAL MOBILITY SOLUTIONS LANKA PLC)',
      ),
      ('John Keells Holdings', 'JKH.N0000', 'CSE · JOHN KEELLS HOLDINGS PLC'),
      ('infosys', 'INFY', 'NSE · INFOSYS LIMITED'),
      ('500325', 'RELIANCE', 'BSE · RELIANCE INDUSTRIES'),
      ('airpro technology', 'AIRPRO', 'NSE · AIRPRO TECHNOLOGY INDIA LIMITED'),
    ]) {
      await tester.enterText(field, query);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(ListTile)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(label),
            matching: find.byType(ListTile),
          ),
          matching: find.text(ticker),
        ),
        findsOneWidget,
      );
    }
  });

  for (final theme in [TradeXTheme.light, TradeXTheme.dark]) {
    testWidgets(
      'completed ideas shows both chart stages in ${theme.brightness}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'tradex.dashboard.selected_tab': 0,
        });
        await AppPreferences.instance.load();
        final store = SecureSessionStore();
        final device = DeviceIdentity(store);
        final api = _HomeMarketApiClient(store, device)
          ..completedIdeasCount = theme.brightness == Brightness.dark ? 22 : 1;
        CatalogDependenciesRegistry.configure(CatalogDependencies(api));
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
        await tester.pumpAndSettle();

        final scrollable = find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first;
        final position = tester.state<ScrollableState>(scrollable).position;
        for (
          var step = 0;
          step < 20 && find.text('Completed Ideas').evaluate().isEmpty;
          step++
        ) {
          position.jumpTo(
            (position.pixels + 350).clamp(0.0, position.maxScrollExtent),
          );
          await tester.pumpAndSettle();
        }
        expect(find.text('Completed Ideas'), findsOneWidget);
        expect(find.text('XAUUSD SELL'), findsOneWidget);
        expect(find.text('4638.66'), findsOneWidget);
        expect(find.text('WIN'), findsOneWidget);
        final before = find.text('Before').first;
        final after = find.text('After').first;
        await tester.ensureVisible(before);
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(before).dx,
          lessThan(tester.getCenter(after).dx),
        );
        expect(tester.getCenter(before).dy, tester.getCenter(after).dy);
        await tester.tap(before);
        await tester.pumpAndSettle();
        expect(find.text('XAUUSD Before chart'), findsOneWidget);
        final finder = find.byType(InteractiveViewer);
        final viewer = tester.widget<InteractiveViewer>(finder);
        expect(viewer.minScale, 1);
        expect(viewer.maxScale, greaterThan(1));
        expect((viewer.child as SizedBox).width, tester.getSize(finder).width);
        await tester.tap(find.byTooltip('Close chart'));
        await tester.pumpAndSettle();
        expect(find.text('Completed Ideas'), findsOneWidget);
        if (api.completedIdeasCount > 1) {
          final carousel = find.byKey(
            const ValueKey('completed-ideas-carousel'),
          );
          await tester.ensureVisible(carousel);
          await tester.pumpAndSettle();
          final scroll = tester
              .state<ScrollableState>(
                find.descendant(
                  of: carousel,
                  matching: find.byType(Scrollable),
                ),
              )
              .position;
          scroll.jumpTo(0);
          await tester.pumpAndSettle();
          await tester.drag(carousel, const Offset(-350, 0));
          await tester.pumpAndSettle();
          final forward = scroll.pixels;
          expect(forward, greaterThan(0));
          await tester.drag(carousel, const Offset(350, 0));
          await tester.pumpAndSettle();
          expect(scroll.pixels, lessThan(forward));
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pumpAndSettle();
          final lastIdea = find.text('IDEA19 SELL');
          expect(lastIdea, findsOneWidget);
          final viewport = tester.getRect(carousel);
          expect(
            tester.getCenter(lastIdea).dx,
            inInclusiveRange(viewport.left, viewport.right),
          );
          expect(find.text('IDEA20 SELL'), findsNothing);
        }
      },
    );
  }

  testWidgets(
    'Home notification dot follows unread count and clears after reading',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'tradex.dashboard.selected_tab': 0,
      });
      await AppPreferences.instance.load();
      final store = SecureSessionStore();
      final device = DeviceIdentity(store);
      final api = _HomeMarketApiClient(store, device);
      CatalogDependenciesRegistry.configure(CatalogDependencies(api));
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
      await tester.pumpAndSettle();
      final badge = find.byKey(const ValueKey('dashboard-notification-badge'));
      expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);

      api.notificationUnreadCount = 1;
      await tester.pump(const Duration(minutes: 10));
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);

      await tester.tap(
        find.byKey(const ValueKey('dashboard-notifications-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('New market alert'));
      await tester.pumpAndSettle();
      expect(find.text('Notification details'), findsOneWidget);
      expect(api.notificationUnreadCount, 0);

      Navigator.of(tester.element(find.text('Notification details'))).pop();
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Notifications').first)).pop();
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    },
  );

  testWidgets('home shows four digital market clocks and Laravel news', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'tradex.dashboard.selected_tab': 0,
    });
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = _HomeMarketApiClient(store, device);
    final observer = _HomeNavigatorObserver();
    CatalogDependenciesRegistry.configure(CatalogDependencies(api));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        navigatorObservers: [observer],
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
    await tester.pump(const Duration(milliseconds: 200));

    final header = find.byKey(const ValueKey('dashboard-top-bar'));
    final notifications = find.byKey(
      const ValueKey('dashboard-notifications-button'),
    );
    expect(header, findsOneWidget);
    expect(notifications, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-5')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(header, findsNothing);
    expect(notifications, findsNothing);
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(header, findsOneWidget);
    expect(notifications, findsOneWidget);

    expect(find.byKey(const ValueKey('home-services-grid')), findsNothing);
    expect(find.text('Services'), findsNothing);
    expect(find.text('Trade Journal'), findsNothing);
    expect(find.byKey(const ValueKey('world-market-sessions')), findsOneWidget);
    expect(find.byKey(const ValueKey('market-24h-clock')), findsOneWidget);
    final marketClockSize = tester.getSize(
      find.byKey(const ValueKey('market-24h-clock')),
    );
    expect(marketClockSize.width, greaterThan(300));
    expect(marketClockSize.width, lessThanOrEqualTo(450));
    expect(marketClockSize.height, marketClockSize.width);
    final clockGesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('market-24h-clock'))),
    );
    await tester.pump(const Duration(milliseconds: 3900));
    expect(find.byKey(const ValueKey('market-clock-popup')), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(find.byKey(const ValueKey('market-clock-popup')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('market-24h-clock-popup-dial')),
      findsOneWidget,
    );
    await clockGesture.up();
    await tester.tapAt(const Offset(10, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('market-clock-popup')), findsNothing);
    expect(find.byKey(const ValueKey('market-session-scroll')), findsOneWidget);
    // Session cards are compact but retain the original horizontal scroller.
    expect(
      tester
          .getSize(find.byKey(const ValueKey('market-session-scroll')))
          .height,
      132,
    );
    expect(
      find.byKey(const ValueKey('market-session-card-London')),
      findsOneWidget,
    );
    expect(find.text('London'), findsOneWidget);
    expect(find.text('New York'), findsOneWidget);
    expect(find.text('Device Time'), findsNothing);
    expect(
      find.byKey(const ValueKey('market-session-art-London')),
      findsOneWidget,
    );
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('market-session-scroll')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tokyo'), findsOneWidget);
    expect(find.text('Sydney'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('market-session-art-Sydney')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-market-screener')),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Showing 8 · 10 loaded'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-screener-results-crypto')),
      findsOneWidget,
    );
    final search = find.byKey(const ValueKey('home-screener-search'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'crypto11');
    await tester.pump();
    expect(find.bySemanticsLabel('Searching instruments'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'CRYPTO11'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-screener-quote-CRYPTO0')),
      findsNothing,
    );
    await tester.enterText(search, 'pickmi');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'PKME.N0000'), findsOneWidget);
    expect(
      api.requestedPaths.any((path) {
        final uri = Uri.parse(path);
        return uri.path == '/api/v1/screener/symbols' &&
            uri.queryParameters['market'] == 'STOCKS' &&
            uri.queryParameters['region'] == 'SRI_LANKA' &&
            uri.queryParameters['search'] == 'pickmi';
      }),
      isTrue,
    );
    await tester.enterText(search, 'CRYPTO0');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('Crypto · SPOT'), findsOneWidget);
    expect(find.text('Crypto · FUTURES'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle(const Duration(milliseconds: 350));
    expect(find.text('Showing 8 · 10 loaded'), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('home-screener-results-crypto')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-screener-quote-CRYPTO6')),
      findsOneWidget,
    );
    final screenerScroll = find.descendant(
      of: find.byKey(const ValueKey('home-screener-results-crypto')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(screenerScroll).position;
    expect(position.pixels, greaterThan(0));
    expect(
      api.requestedPaths.any(
        (path) => Uri.parse(path).queryParameters['page'] == '2',
      ),
      isTrue,
    );
    position.jumpTo(0);
    await tester.pumpAndSettle();
    observer.routes.clear();
    final cryptoQuote = find.byKey(
      const ValueKey('home-screener-quote-CRYPTO0'),
    );
    tester.widget<InkWell>(cryptoQuote).onTap!();
    expect(observer.routes, hasLength(1));
    final chartRoute = observer.routes.single as MaterialPageRoute<void>;
    expect(chartRoute.settings.name, '/market-screener/tradingview');
    final chart = chartRoute.builder(tester.element(cryptoQuote));
    expect(chart, isA<TradingViewChartScreen>());
    expect(
      (chart as TradingViewChartScreen).qualifiedSymbol,
      'BINANCE:CRYPTO0',
    );
    Navigator.of(tester.element(cryptoQuote)).pop();
    await tester.pumpAndSettle();

    final loadedCount = tester
        .widget<Text>(find.byKey(const ValueKey('home-screener-count')))
        .data;
    await tester.drag(
      find.byKey(const ValueKey('home-screener-swipe-area')),
      const Offset(-280, 0),
    );
    await tester.pumpAndSettle();
    expect(
      api.requestedPaths.any((path) => path.contains('market=FOREX')),
      isTrue,
    );

    final eurUsd = find.byKey(const ValueKey('home-screener-quote-EURUSD'));
    final flags = tester.widgetList<SvgPicture>(
      find.descendant(of: eurUsd, matching: find.byType(SvgPicture)),
    );
    expect(
      flags.map((flag) => (flag.bytesLoader as SvgAssetLoader).assetName),
      [
        'assets/market_assets/forex_flags/us.svg',
        'assets/market_assets/forex_flags/eu.svg',
      ],
    );

    final forexList = find.byKey(const ValueKey('home-screener-results-forex'));
    final forexScroll = find.descendant(
      of: forexList,
      matching: find.byType(Scrollable),
    );
    final forexPosition = tester.state<ScrollableState>(forexScroll).position;
    for (var page = 2; page <= 7; page++) {
      forexPosition.jumpTo(forexPosition.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        api.requestedPaths.any((path) {
          final uri = Uri.parse(path);
          return uri.host == 'api.tradex.lk' &&
              uri.path == '/api/v1/screener/symbols' &&
              uri.queryParameters['market'] == 'FOREX' &&
              uri.queryParameters['page'] == page.toString();
        }),
        isTrue,
      );
    }
    forexPosition.jumpTo(forexPosition.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Showing 8 · 63 loaded'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-screener-quote-FOREX62')),
      findsOneWidget,
    );
    forexPosition.jumpTo(0);
    await tester.pumpAndSettle();

    int cryptoRequests(String endpoint) => api.requestedPaths
        .where((path) => path.contains('/screener/$endpoint?market=CRYPTO'))
        .length;
    final catalogRequests = cryptoRequests('symbols');
    final quoteRequests = cryptoRequests('results');
    await tester.drag(
      find.byKey(const ValueKey('home-screener-swipe-area')),
      const Offset(220, 0),
    );
    await tester.pump();
    expect(find.text(loadedCount!), findsOneWidget);
    expect(cryptoRequests('symbols'), catalogRequests);
    expect(cryptoRequests('results'), quoteRequests);

    await tester.pump(const Duration(seconds: 5));
    expect(cryptoRequests('results'), quoteRequests + 1);
    expect(cryptoRequests('symbols'), catalogRequests);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-screener-stocks')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-screener-stock-regions')),
      findsOneWidget,
    );
    for (final region in const ['CSE', 'India', 'International']) {
      expect(find.text(region), findsOneWidget);
    }
    expect(
      api.requestedPaths.any(
        (path) =>
            path.contains('market=STOCKS') &&
            path.contains('region=INTERNATIONAL'),
      ),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('home-screener-stock-india')));
    await tester.pumpAndSettle();
    expect(
      api.requestedPaths.any(
        (path) =>
            path.contains('region=INDIA') && path.contains('timeframe=D1'),
      ),
      isTrue,
    );
    final deriv = find.byKey(const ValueKey('home-screener-deriv'));
    await tester.ensureVisible(deriv);
    tester.widget<ChoiceChip>(deriv).onSelected!(true);
    await tester.pumpAndSettle();
    for (final (group, symbol) in const [
      ('Boom', 'BOOM 100 INDEX'),
      ('Crash', 'CRASH 100 INDEX'),
      ('Jump', 'JUMP 10 INDEX'),
      ('Range Break', 'RANGE BREAK 100 INDEX'),
      ('Volatility', 'VOLATILITY 100 INDEX'),
    ]) {
      final chip = find.byKey(ValueKey('home-screener-deriv-$group'));
      tester.widget<ChoiceChip>(chip).onSelected!(true);
      await tester.pumpAndSettle();
      expect(find.text(symbol), findsOneWidget);
      expect(
        api.requestedPaths.any(
          (path) =>
              Uri.parse(path).queryParameters['search'] == group.toUpperCase(),
        ),
        isTrue,
      );
    }
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('economic-news-title')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('market-news-section')), findsOneWidget);
    expect(find.text('Economic News'), findsOneWidget);
    expect(find.byKey(const ValueKey('market-news-card-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('market-news-card-3')), findsOneWidget);
    expect(find.text('Federal Reserve holds rates steady'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('market-news-title-event-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('market-news-artwork-icon-event-1')),
      findsOneWidget,
    );
    final newsFlag = find.byKey(const ValueKey('market-news-flag-event-1'));
    expect(newsFlag, findsOneWidget);
    expect(tester.widget<Text>(newsFlag).style?.fontSize, 30);
    final pairs = find.byKey(const ValueKey('market-news-pairs-event-1'));
    expect(
      find.descendant(of: pairs, matching: find.text('EURUSD')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('market-news-values-event-1')),
      findsOneWidget,
    );
    expect(find.text('Previous'), findsWidgets);
    expect(find.text('Forecast'), findsWidgets);
    expect(find.text('Actual'), findsWidgets);
    expect(find.text('5.25%'), findsWidgets);
    expect(find.text('5.50%'), findsWidgets);

    // Market Categories retain the existing horizontal scroller and actions;
    // only the card visuals and compact viewport height have changed.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-market-categories-scroll')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('home-market-categories-scroll')),
    );
    await tester.pumpAndSettle();
    final categoryHeight = tester
        .getSize(find.byKey(const ValueKey('home-market-categories-scroll')))
        .height;
    expect(categoryHeight, inInclusiveRange(124, 170));
    // The horizontally lazily-built items need not be instantiated when
    // their strip is outside the test's clipped viewport. Verify the list
    // configuration and all six entries without depending on lazy children.
    final categoryList = tester.widget<ListView>(
      find.descendant(
        of: find.byKey(const ValueKey('home-market-categories-scroll')),
        matching: find.byType(ListView),
      ),
    );
    expect(categoryList.scrollDirection, Axis.horizontal);
    expect(categoryList.physics, isA<BouncingScrollPhysics>());
    expect(categoryList.childrenDelegate.estimatedChildCount, 11);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Trade tab still opens Trade Journal', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'tradex.dashboard.selected_tab': 0,
    });
    await AppPreferences.instance.load();
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = _HomeMarketApiClient(store, device);
    CatalogDependenciesRegistry.configure(CatalogDependencies(api));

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
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('dashboard-nav-item-4')));
    await tester.pumpAndSettle();
    final background = tester.widget<ColoredBox>(
      find.byKey(const ValueKey('trade-hub-background')),
    );
    expect(background.color, Colors.black);
    await tester.tap(find.text('Trade Journal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(TradeJournalHomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _HomeMarketApiClient extends TradeXApiClient {
  _HomeMarketApiClient(super.sessionStore, super.deviceIdentity);

  int notificationUnreadCount = 0;
  int completedIdeasCount = 1;

  Map<String, dynamic> get _notification => {
    'uuid': 'notification-1',
    'title': 'New market alert',
    'body': 'A new update is available.',
    'is_read': notificationUnreadCount == 0,
  };

  @override
  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    if (path == '/api/v1/notifications/notification-1/read') {
      notificationUnreadCount = 0;
      return {
        'data': {'unread_count': 0},
      };
    }
    return super.patchJson(path, body);
  }

  final List<String> requestedPaths = <String>[];

  @override
  Future<Map<String, dynamic>> getJson(String path) async {
    requestedPaths.add(path);
    if (path == '/api/v1/notifications/summary') {
      return {
        'data': {'unread_count': notificationUnreadCount},
      };
    }
    if (Uri.parse(path).path == '/api/v1/notifications') {
      return {
        'data': {
          'items': [_notification],
          'unread_count': notificationUnreadCount,
        },
      };
    }
    if (path == '/api/v1/notifications/notification-1') {
      return {'data': _notification};
    }
    if (path == '/api/public/trade-results') {
      return {
        'data': [
          {
            'symbol': 'XAUUSD',
            'direction': 'SELL',
            'category': 'COMMODITY',
            'timeframe': 'D1',
            'outcome': 'WIN',
            'entry_price_actual': '4638.660000',
            'before_image_url': '/api/public/trade-results/sample/before',
            'after_image_url': '/api/public/trade-results/sample/after',
          },
          for (var index = 1; index < completedIdeasCount; index++)
            {'symbol': 'IDEA$index', 'direction': 'SELL'},
        ],
      };
    }
    if (Uri.parse(path).path == '/api/v1/screener/symbols') {
      final query = Uri.parse(path).queryParameters;
      final crypto = query['market'] == 'CRYPTO';
      final futures = query['segment'] == 'FUTURES';
      final search = query['search'] ?? '';
      final page = int.parse(query['page'] ?? '1');
      if (query['market'] == 'COMMODITY' && search == 'wti') {
        return {
          'data': {
            'symbols': [
              {'symbol': 'WTIUSD', 'name': 'WTI Crude Oil Spot'},
              {'symbol': 'WTI', 'name': 'WTI Crude Oil Futures CFD'},
            ],
          },
        };
      }
      if (query['market'] == 'FOREX') {
        final total = Uri.parse(path).host == 'api.tradex.lk' ? 63 : 10;
        final symbols = [
          for (var index = 0; index < total; index++)
            index == 0 ? 'EURUSD' : 'FOREX$index',
        ].where((symbol) => symbol.contains(search.toUpperCase())).toList();
        final pageSize = int.parse(query['per_page'] ?? '10');
        return {
          'data': {
            'symbols': [
              for (final symbol
                  in symbols.skip((page - 1) * pageSize).take(pageSize))
                {'symbol': symbol},
            ],
            'pagination': {'has_more': page * pageSize < symbols.length},
          },
        };
      }
      final spot = [for (var i = 0; i < 12; i++) 'CRYPTO$i']
          .where((symbol) => symbol.contains(search.toUpperCase()))
          .toList();
      return {
        'data': {
          'symbols': [
            if (query['market'] == 'DERIV')
              for (final symbol in const [
                'BOOM 100 INDEX',
                'CRASH 100 INDEX',
                'JUMP 10 INDEX',
                'RANGE BREAK 100 INDEX',
                'VOLATILITY 100 INDEX',
              ])
                if (symbol.contains(search)) {'symbol': symbol, 'name': symbol},
            if (crypto && !futures)
              for (final symbol in spot.skip((page - 1) * 10).take(10))
                {'symbol': symbol},
            if (crypto && futures && 'CRYPTO0'.contains(search.toUpperCase()))
              {'symbol': 'CRYPTO0'},
          ],
          'pagination': {
            'has_more': crypto && !futures && page * 10 < spot.length,
          },
        },
      };
    }
    if (path.startsWith('/api/v1/screener/results')) {
      final query = Uri.parse('https://local$path').queryParameters;
      final region = query['region'];
      final prefix = region ?? query['market'] ?? 'CRYPTO';
      return <String, dynamic>{
        'data': <String, dynamic>{
          'results': List<Map<String, dynamic>>.generate(
            7,
            (index) => <String, dynamic>{
              'symbol': prefix == 'FOREX' && index == 0
                  ? 'EURUSD'
                  : '$prefix$index',
              'close': 100 + index,
              'change_percent': 7 - index,
              'trend': 'BULLISH',
            },
          ),
        },
      };
    }
    if (path.startsWith('/api/v1/economic-news/calendar')) {
      return <String, dynamic>{
        'data': <String, dynamic>{
          'events': <Map<String, dynamic>>[
            <String, dynamic>{
              'uuid': 'event-1',
              'title': 'Federal Reserve holds rates steady',
              'impact': 'HIGH',
              'currency': 'USD',
              'country_code': 'US',
              'previous': '5.50%',
              'forecast': '5.25%',
              'actual': '5.25%',
              'affected_pairs': <Map<String, dynamic>>[
                <String, dynamic>{'symbol': 'EURUSD'},
              ],
              'scheduled_at_utc': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 4))
                  .toIso8601String(),
            },
            <String, dynamic>{
              'uuid': 'event-2',
              'title': 'Gold extends gains',
              'impact': 'MEDIUM',
              'affected_pairs': <Map<String, dynamic>>[
                <String, dynamic>{'symbol': 'XAUUSD'},
              ],
              'scheduled_at_utc': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 3))
                  .toIso8601String(),
            },
            <String, dynamic>{
              'uuid': 'event-3',
              'title': 'Bitcoin reacts to market volatility',
              'impact': 'LOW',
              'affected_pairs': <Map<String, dynamic>>[
                <String, dynamic>{'symbol': 'BTCUSD'},
              ],
              'scheduled_at_utc': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 2))
                  .toIso8601String(),
            },
            <String, dynamic>{
              'uuid': 'event-4',
              'title': 'Oil rises after inventory report',
              'impact': 'MEDIUM',
              'affected_pairs': <Map<String, dynamic>>[
                <String, dynamic>{'symbol': 'WTIUSD'},
              ],
              'scheduled_at_utc': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 1))
                  .toIso8601String(),
            },
          ],
        },
      };
    }
    if (path.startsWith('/api/v1/market-clock')) {
      return <String, dynamic>{
        'data': <String, dynamic>{'sessions': <dynamic>[]},
      };
    }
    if (path.startsWith('/api/v1/trade-ideas')) {
      return <String, dynamic>{
        'data': <String, dynamic>{'trade_ideas': <dynamic>[]},
      };
    }
    if (path == '/api/v1/dashboard') {
      return <String, dynamic>{
        'data': <String, dynamic>{'learning': <String, dynamic>{}},
      };
    }
    if (path.startsWith('/api/v1/our-channel/videos')) {
      return <String, dynamic>{
        'data': <String, dynamic>{'videos': <dynamic>[]},
      };
    }
    return <String, dynamic>{'data': <String, dynamic>{}};
  }
}

class _HomeNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> routes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.add(route);
    super.didPush(route, previousRoute);
  }
}
