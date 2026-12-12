import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tradex_mobile/core/theme/tradex_design_system.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tradex_mobile/core/auth/secure_session_store.dart';
import 'package:tradex_mobile/core/device/device_identity.dart';
import 'package:tradex_mobile/core/network/tradex_api_client.dart';
import 'package:tradex_mobile/core/theme/tradex_theme.dart';
import 'package:tradex_mobile/features/market/data/binance_live_ticker_service.dart';
import 'package:tradex_mobile/features/market/data/crypto_market_repository.dart';
import 'package:tradex_mobile/features/market/presentation/crypto_market_screen.dart';
import 'package:tradex_mobile/features/market/presentation/crypto_market_cubit.dart';
import 'package:tradex_mobile/features/market/presentation/trading_view_chart_screen.dart';
import 'package:tradex_mobile/features/market/market_dependencies.dart';
import 'package:tradex_mobile/features/home/data/trade_ideas_repository.dart';
import 'package:tradex_mobile/features/trade_ideas/trade_ideas_dependencies.dart';

MarketDependencies _dependencies(TradeXApiClient api) => MarketDependencies(
  api,
  tradeIdeasRepository: TradeIdeasRepository(
    api,
    TradeIdeasDependencies(api).repository,
  ),
);

Finder _marketVerticalScroll() => find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    )
    .first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('summary cards open the matching paginated mover instruments', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(425, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      moverPages: [
        [_CryptoApiClient.asset(symbol: 'UPUSDT', changePercent: 4)],
        [
          _CryptoApiClient.asset(symbol: 'DOWNUSDT', changePercent: -3),
          _CryptoApiClient.asset(symbol: 'FLATUSDT', changePercent: 0),
        ],
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: CryptoMarketScreen(
          dependencies: _dependencies(api),
          enableDirectBubbleStream: false,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const ValueKey('crypto-market-gainers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('24h Gainers'), findsOneWidget);
    expect(find.text('UPUSDT'), findsOneWidget);
    expect(find.text('DOWNUSDT'), findsNothing);
    expect(find.text('FLATUSDT'), findsNothing);
    expect(api.lastBubbleRequestPath, contains('page=2'));
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('crypto-market-losers')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('24h Losers'), findsOneWidget);
    expect(find.text('DOWNUSDT'), findsOneWidget);
    expect(find.text('UPUSDT'), findsNothing);
    expect(find.text('FLATUSDT'), findsNothing);
    expect(api.lastBubbleRequestPath, contains('bubble_mode=LOSERS'));
  });

  for (final theme in [TradeXTheme.light, TradeXTheme.dark]) {
    testWidgets('market tabs and Deriv groups work in ${theme.brightness}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final store = SecureSessionStore();
      final api = _CryptoApiClient(store, DeviceIdentity(store));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: CryptoMarketScreen(
            dependencies: _dependencies(api),
            enableDirectBubbleStream: false,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final markets = find.byKey(const ValueKey('market-screener-categories'));
      final crypto = find.byKey(const ValueKey('market-screener-crypto'));
      final indices = find.byKey(const ValueKey('market-screener-indices'));
      expect(tester.getTopLeft(crypto).dy, tester.getTopLeft(indices).dy);
      await tester.drag(markets, const Offset(-250, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final forex = find.byKey(const ValueKey('market-screener-forex'));
      await tester.ensureVisible(forex);
      await tester.tap(forex);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('market-screener-search')),
        'USDZAR',
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 350));
      final card = find.byKey(const ValueKey('market-screener-quote-USDZAR'));
      final flags = tester.widgetList<SvgPicture>(
        find.descendant(of: card, matching: find.byType(SvgPicture)),
      );
      expect(
        flags.map((flag) => (flag.bytesLoader as SvgAssetLoader).assetName),
        [
          'assets/market_assets/forex_flags/za.svg',
          'assets/market_assets/forex_flags/us.svg',
        ],
      );
      final decoration =
          tester.widget<Container>(card).decoration! as BoxDecoration;
      expect(
        (decoration.border! as Border).top.color,
        tester.element(card).palette.border,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('market-screener-deriv')));
      await tester.pumpAndSettle();
      for (final (label, symbol) in [
        ('Boom', 'BOOM500'),
        ('Crash', 'CRASH500'),
        ('Jump', 'JD50'),
        ('Range Break', 'RDBULL'),
        ('Volatility', 'R_75'),
      ]) {
        final chip = find.byKey(
          ValueKey('market-screener-deriv-${label.toLowerCase()}'),
        );
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(find.text(symbol), findsOneWidget);
      }
    });
  }

  testWidgets('non-crypto search queries the catalog in the selected market', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.light,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final search = find.byKey(const ValueKey('market-screener-search'));
    for (final (market, region) in [
      ('FOREX', null),
      ('STOCKS', 'SRI_LANKA'),
      ('STOCKS', 'INDIA'),
      ('STOCKS', 'INTERNATIONAL'),
      ('DERIV', null),
      ('COMMODITY', null),
      ('INDICES', null),
    ]) {
      final tab = find.byKey(
        ValueKey('market-screener-${market.toLowerCase()}'),
      );
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      if (region != null) {
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('market-screener-stock-${region.toLowerCase()}')),
        );
      }
      await tester.pumpAndSettle();
      await tester.enterText(search, 'remote pair');
      await tester.pumpAndSettle(const Duration(milliseconds: 350));
      expect(find.text('$market-MATCH'), findsOneWidget);
      expect(api.instrumentQueries.last['search'], 'remote pair');
      expect(api.instrumentQueries.last['market'], market);
      expect(api.instrumentQueries.last['region'], region);
      await tester.tap(find.byTooltip('Clear instrument search'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('market-screener-deriv')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('market-screener-deriv-boom')));
    await tester.pumpAndSettle();
    await tester.enterText(search, '500');
    await tester.pumpAndSettle(const Duration(milliseconds: 350));
    expect(find.text('CRASH500'), findsNothing);
    expect(find.text('BOOM500'), findsOneWidget);
    expect(api.instrumentQueries.last['page'], '2');
    await tester.enterText(search, 'no results');
    await tester.pumpAndSettle(const Duration(milliseconds: 350));
    expect(find.text('No matching instruments.'), findsOneWidget);
  });

  testWidgets('crypto market initializes without async setState error', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(
          dependencies: _dependencies(api),
          enableDirectBubbleStream: false,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Crypto Market'), findsOneWidget);
    expect(find.text('24h Volume').hitTestable(), findsOneWidget);
    expect(find.text('BTCUSDT').hitTestable(), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Top Gainers Bubble Screener'),
      150,
      scrollable: _marketVerticalScroll(),
    );
    expect(find.text('BTCUSDT').hitTestable(), findsNothing);
    await tester.scrollUntilVisible(
      find.text('All Crypto Coins'),
      150,
      scrollable: _marketVerticalScroll(),
    );

    expect(find.text('All Crypto Coins'), findsOneWidget);
    expect(find.text('Search BTC, ETH, SOL...'), findsOneWidget);
    expect(find.text('Spot'), findsOneWidget);
    expect(find.text('Futures'), findsOneWidget);
    expect(find.text('BTCUSDT'), findsWidgets);
    expect(find.text(r'$68000.00'), findsOneWidget);
    expect(find.text('+2.40%'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Open BTCUSDT Spot chart',
      ),
      findsOneWidget,
    );
    tester.state<ScrollableState>(_marketVerticalScroll()).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Open map'),
      200,
      scrollable: _marketVerticalScroll(),
    );
    await tester.tap(find.text('Open map'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Live Gainers Map'), findsOneWidget);
    expect(find.text('Gainers'), findsWidgets);
    expect(find.text('Losers'), findsWidgets);
    await tester.tap(find.text('Losers').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Live Losers Map'), findsOneWidget);
    expect(api.lastBubbleRequestPath, contains('bubble_mode=LOSERS'));
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(api.bubbleRequestCount, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('crypto market keeps usable catalog when bubbles API is absent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      failBubbles: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final limited = find.text('Limited market data · server update required');
    await tester.scrollUntilVisible(
      limited,
      180,
      scrollable: _marketVerticalScroll(),
    );
    expect(limited, findsOneWidget);
    expect(
      find.text('Live crypto market is temporarily unavailable.'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('crypto loads the next catalog page on vertical scroll', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      pagedCatalog: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('EXTRAUSDT'), findsNothing);
    final scrollable = find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('EXTRAUSDT'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('EXTRAUSDT'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('International Stocks keeps its catalog when quotes fail', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store))
      ..failStockQuotes = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('market-screener-stocks')));
    await tester.pumpAndSettle();
    expect(find.text('AAPL'), findsOneWidget);
    expect(find.text('NVDA'), findsOneWidget);
    expect(find.text('Catalog'), findsOneWidget);
    expect(find.text('Stocks live data is unavailable.'), findsNothing);
    expect(api.instrumentQueries.last['region'], 'INTERNATIONAL');
    expect(api.stockQuoteAttempts, 1);
  });

  testWidgets('Forex scroll appends catalog pages and deduplicates live rows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));
    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('market-screener-forex')));
    await tester.pumpAndSettle();
    expect(api.forexCatalogPages, isEmpty);
    final list = find.byKey(const ValueKey('market-screener-list-forex'));
    final scrollable = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('EXTRA-FX'),
      180,
      scrollable: scrollable,
    );
    expect(api.forexCatalogPages, containsAllInOrder([1, 2]));
    expect(find.text('EXTRA-FX'), findsOneWidget);
    expect(find.text('123.4500'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('market-screener-quote-FX62')),
      350,
      maxScrolls: 70,
      scrollable: scrollable,
    );
    expect(api.forexCatalogPages, [1, 2, 3, 4, 5, 6, 7]);
    expect(find.text('Load more instruments'), findsNothing);
  });

  testWidgets('crypto market starts with five swipeable crypto signals', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.scrollUntilVisible(
      find.text('Crypto Trade Ideas'),
      180,
      scrollable: _marketVerticalScroll(),
    );
    expect(find.text('Crypto Trade Ideas'), findsOneWidget);
    expect(find.text('RECENT SIGNAL'), findsOneWidget);
    expect(find.text('1 / 5'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('crypto-trade-idea-crypto-idea-1')),
      findsOneWidget,
    );
    expect(find.text('Open TradingView chart'), findsOneWidget);

    final carousel = find.byKey(const ValueKey('crypto-trade-ideas-carousel'));
    expect(tester.getSize(carousel).height, 184);
    await tester.ensureVisible(carousel);
    await tester.pump();
    await tester.fling(carousel, const Offset(-500, 0), 1200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('PREVIOUS 2 / 5'), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('crypto-trade-idea-crypto-idea-2')),
      findsOneWidget,
    );
    expect(api.cryptoTradeIdeasRequestCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('coin watchlist persists and opens on its own screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.scrollUntilVisible(
      find.text('All Crypto Coins'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pump();
    final addStar = find.byTooltip('Add BTCUSDT to watchlist').first;
    await tester.ensureVisible(addStar);
    await tester.tap(addStar);
    await tester.pump();

    expect(find.byTooltip('Remove BTCUSDT from watchlist'), findsWidgets);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('crypto_watchlist_symbols_v1'),
      contains('SPOT:BTCUSDT'),
    );

    await tester.tap(find.byTooltip('Open watchlist'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('My Watchlist'), findsOneWidget);
    expect(find.text('1 saved coin'), findsOneWidget);
    expect(find.text('BTCUSDT'), findsWidgets);
    expect(find.text('BULLISH'), findsWidgets);

    await tester.tap(find.byTooltip('Remove BTCUSDT from watchlist').last);
    await tester.pump();
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    expect(preferences.getStringList('crypto_watchlist_symbols_v1'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  test('bubble repository ranks live assets and fills after gainers', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      bubbleAssets: [
        _CryptoApiClient.asset(
          symbol: 'BTCUSDT',
          changePercent: 1,
          quoteVolume: 3000000,
        ),
        _CryptoApiClient.asset(
          symbol: 'ETHUSDT',
          changePercent: 8,
          quoteVolume: 2000000,
        ),
        _CryptoApiClient.asset(
          symbol: 'XRPUSDT',
          changePercent: 4,
          quoteVolume: 1000000,
        ),
        _CryptoApiClient.asset(
          symbol: 'BNBUSDT',
          changePercent: -5,
          quoteVolume: 4000000,
        ),
      ],
    );

    final market = await CryptoMarketRepository(api).load(segment: 'SPOT');

    expect(market.bubbleAssets.map((asset) => asset.symbol), [
      'ETHUSDT',
      'XRPUSDT',
      'BTCUSDT',
      'BNBUSDT',
    ]);
  });

  test('bubble repository limits the ranked bubble field to fifty', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      bubbleAssets: List.generate(
        60,
        (index) => _CryptoApiClient.asset(
          symbol: 'COIN${index.toString().padLeft(2, '0')}USDT',
          changePercent: 60 - index.toDouble(),
          quoteVolume: 1000000 - index.toDouble(),
        ),
      ),
    );

    final market = await CryptoMarketRepository(api).load(segment: 'SPOT');

    expect(market.bubbleAssets, hasLength(50));
    expect(market.bubbleAssets.first.symbol, 'COIN00USDT');
    expect(market.bubbleAssets.last.symbol, 'COIN49USDT');
    expect(api.lastBubbleRequestPath, contains('per_page=50'));
  });

  test('bubble repository requests and ranks live losers', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final losers = [
      _CryptoApiClient.asset(symbol: 'BTCUSDT', changePercent: 1),
      _CryptoApiClient.asset(symbol: 'ETHUSDT', changePercent: -8),
      _CryptoApiClient.asset(symbol: 'XRPUSDT', changePercent: -4),
      _CryptoApiClient.asset(symbol: 'BNBUSDT', changePercent: 3),
    ];
    final api = _CryptoApiClient(
      store,
      DeviceIdentity(store),
      loserBubbleAssets: losers,
    );

    final update = await CryptoMarketRepository(api)
        .loadBubbleUpdate(segment: 'SPOT', mode: CryptoBubbleMode.losers);

    expect(update.assets.map((asset) => asset.symbol), [
      'ETHUSDT',
      'XRPUSDT',
      'BTCUSDT',
      'BNBUSDT',
    ]);
    expect(api.lastBubbleRequestPath, contains('bubble_mode=LOSERS'));
  });

  testWidgets('coin search shows both markets and dot P selects futures', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));

    await tester.pumpWidget(
      MaterialApp(
        theme: TradeXTheme.dark,
        home: CryptoMarketScreen(dependencies: _dependencies(api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.scrollUntilVisible(
      find.byType(TextField),
      180,
      scrollable: _marketVerticalScroll(),
    );
    await tester.enterText(find.byType(TextField), 'BTC');
    await tester.pump();
    expect(
      find.byKey(const ValueKey('crypto-search-suggestions')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('crypto-search-suggestion-SPOT:BTCUSDT')),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('SPOT'), findsWidgets);
    expect(find.text('FUTURES'), findsWidgets);
    expect(
      find.byKey(const ValueKey('crypto-search-suggestion-FUTURES:BTCUSDT')),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'BTCUSDT.P');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('FUTURES'), findsWidgets);
    expect(find.text('SPOT'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('TradingView ticker selects Spot and Futures correctly', () {
    expect(tradingViewTicker('BTCUSDT', 'SPOT'), 'BINANCE:BTCUSDT');
    expect(tradingViewTicker('BTCUSDT', 'FUTURES'), 'BINANCE:BTCUSDT.P');
  });

  test('Binance mini ticker parser returns live bubble values', () {
    final updates = parseBinanceMiniTickerPayload(
      jsonEncode([
        {'s': 'BTCUSDT', 'c': '105', 'o': '100', 'q': '1250000'},
        {'s': 'ETHBTC', 'c': '0.04', 'o': '0.03', 'q': '100'},
      ]),
    );

    expect(updates.keys, ['BTCUSDT']);
    expect(updates['BTCUSDT']?.price, 105);
    expect(updates['BTCUSDT']?.changePercent, 5);
    expect(updates['BTCUSDT']?.quoteVolume, 1250000);
  });

  test('bubble map applies Binance ticks over the Laravel snapshot', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final service = _FakeBinanceLiveTickerService();
    final cubit = CryptoBubbleMapCubit(
      CryptoMarketRepository(_CryptoApiClient(store, DeviceIdentity(store))),
      segment: 'SPOT',
      initialGainers: [CryptoAsset.fromJson(_CryptoApiClient.asset())],
      liveTickerService: service,
    );

    await cubit.setLivePricesEnabled(true);
    service.add(
      const BinanceLiveTicker(
        symbol: 'BTCUSDT',
        price: 71234.5,
        changePercent: 4.25,
        quoteVolume: 9900000,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.assets.first.price, 71234.5);
    expect(cubit.state.assets.first.changePercent, 4.25);
    expect(cubit.state.assets.first.quoteVolume, 9900000);
    await cubit.close();
    await service.close();
  });

  test('catalog metadata is enriched with live ticker price and change', () {
    const catalog = CryptoAsset(
      symbol: 'BTCUSDT',
      name: 'Bitcoin / Tether',
      baseCurrency: 'BTC',
      logoUrl: '',
      price: 0,
      changePercent: 0,
      quoteVolume: 0,
    );
    const ticker = CryptoAsset(
      symbol: 'BTCUSDT',
      name: 'BTC / USDT',
      baseCurrency: 'BTC',
      logoUrl: '',
      price: 70123.45,
      changePercent: 2.75,
      quoteVolume: 9000000,
    );

    final enriched = catalog.mergeMarket(ticker);

    expect(enriched.price, 70123.45);
    expect(enriched.changePercent, 2.75);
    expect(enriched.quoteVolume, 9000000);
  });

  test('live refresh updates prices for coins already on screen', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final api = _CryptoApiClient(store, DeviceIdentity(store));
    final cubit = CryptoMarketCubit(CryptoMarketRepository(api));

    await cubit.initialize();
    expect(cubit.state.snapshot?.assets.first.price, 68000);

    api.liveBubblePrice = 69125.5;
    await cubit.refreshBubbles();

    expect(cubit.state.snapshot?.assets.first.price, 69125.5);
    await cubit.close();
  });

  test('right-to-left paging appends the next coin batch', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecureSessionStore();
    final cubit = CryptoMarketCubit(
      CryptoMarketRepository(
        _CryptoApiClient(store, DeviceIdentity(store), pagedCatalog: true),
      ),
    );

    await cubit.initialize();
    expect(cubit.state.snapshot?.assets, hasLength(10));
    expect(cubit.state.snapshot?.pagination.hasMore, isTrue);

    await cubit.nextPage();
    expect(cubit.state.snapshot?.assets, hasLength(11));
    expect(cubit.state.snapshot?.assets.last.symbol, 'EXTRAUSDT');
    await cubit.close();
  });
}

class _FakeBinanceLiveTickerService extends BinanceLiveTickerService {
  final _controller =
      StreamController<Map<String, BinanceLiveTicker>>.broadcast();

  @override
  Stream<Map<String, BinanceLiveTicker>> watch(String segment) =>
      _controller.stream;

  void add(BinanceLiveTicker ticker) {
    _controller.add({ticker.symbol: ticker});
  }

  Future<void> close() => _controller.close();
}

class _CryptoApiClient extends TradeXApiClient {
  _CryptoApiClient(
    super.sessionStore,
    super.deviceIdentity, {
    this.failBubbles = false,
    this.bubbleAssets,
    this.loserBubbleAssets,
    this.moverPages,
    this.pagedCatalog = false,
  });

  final bool failBubbles;
  final List<Map<String, dynamic>>? bubbleAssets;
  final List<Map<String, dynamic>>? loserBubbleAssets;
  final List<List<Map<String, dynamic>>>? moverPages;
  final forexCatalogPages = <int>[];
  bool failStockQuotes = false;
  int stockQuoteAttempts = 0;
  final instrumentQueries = <Map<String, String>>[];
  final bool pagedCatalog;
  var bubbleRequestCount = 0;
  String? lastBubbleRequestPath;
  var cryptoTradeIdeasRequestCount = 0;
  double liveBubblePrice = 68000;

  @override
  Future<String?> currentAccountStorageKey() async => null;

  @override
  Future<Map<String, dynamic>> getJson(String path) async {
    if (path.startsWith('/api/v1/trade-ideas?')) {
      final category = Uri.parse(path).queryParameters['category'] ?? 'CRYPTO';
      if (category != 'CRYPTO') {
        return {
          'data': {
            'trade_ideas': [
              {
                'uuid': 'crypto-idea-1',
                'category': category,
                'symbol': '$category-SIGNAL',
              },
              {
                'uuid': 'crypto-idea-2',
                'category': 'CRYPTO',
                'symbol': 'CRYPTO-SIGNAL',
              },
            ],
          },
        };
      }
      cryptoTradeIdeasRequestCount++;
      return {
        'data': {
          'trade_ideas': List.generate(
            5,
            (index) => {
              'uuid': 'crypto-idea-${index + 1}',
              'category': 'CRYPTO',
            },
          ),
        },
      };
    }
    if (path.startsWith('/api/v1/trade-ideas/crypto-idea-')) {
      final ideaNumber = int.tryParse(path.split('-').last) ?? 1;
      return {
        'data': {
          'trade_idea': {
            'uuid': 'crypto-idea-$ideaNumber',
            'category': 'CRYPTO',
            'symbol': ideaNumber == 1 ? 'BTCUSDT' : 'ETHUSDT',
            'instrument_name': ideaNumber == 1
                ? 'Bitcoin / Tether'
                : 'Ethereum / Tether',
            'direction': 'BUY',
            'timeframe': 'H1',
            'entry': {'low': '68000', 'high': '68200'},
            'stop_loss': {'current': '67000'},
            'targets': [
              {'label': 'TP1', 'price': '70000'},
            ],
            'chart_available': false,
            'tradingview_url':
                'https://www.tradingview.com/chart/?symbol=BINANCE:BTCUSDT',
            'timeline': <dynamic>[],
            'reactions': {
              'likes_count': 2,
              'dislikes_count': 0,
              'viewer_reaction': null,
            },
          },
        },
      };
    }
    if (path.startsWith('/api/v1/screener/bubbles')) {
      bubbleRequestCount++;
      lastBubbleRequestPath = path;
      if (failBubbles) throw StateError('Route not deployed');
      final page = int.tryParse(Uri.parse(path).queryParameters['page'] ?? '');
      final pages = moverPages;
      if (page != null && pages != null) {
        return {
          'data': {
            'summary': {'gainers': 1, 'losers': 1},
            'assets': pages[page - 1],
            'pagination': {
              'current_page': page,
              'last_page': pages.length,
              'has_more': page < pages.length,
            },
          },
        };
      }
      final selectedBubbles = path.contains('bubble_mode=LOSERS')
          ? loserBubbleAssets ??
                [
                  asset(
                    symbol: 'ETHUSDT',
                    changePercent: -3.4,
                    quoteVolume: 1800000000,
                  ),
                ]
          : bubbleAssets ?? [asset()];
      final liveBubbles = path.contains('bubble_mode=LOSERS')
          ? selectedBubbles
          : bubbleAssets ?? [asset(price: liveBubblePrice)];
      return {
        'data': {
          'generated_at_utc': DateTime.now().toUtc().toIso8601String(),
          'stale': false,
          'summary': {
            'total_quote_volume': 2500000000,
            'average_change': 1.25,
            'gainers': 12,
            'losers': 8,
          },
          'bubble_selection': path.contains('bubble_mode=LOSERS')
              ? 'TOP_LOSERS_24H'
              : 'TOP_GAINERS_24H',
          'bubbles': liveBubbles,
          'assets': liveBubbles,
          'pagination': {
            'current_page': 1,
            'last_page': 1,
            'total': 1,
            'has_more': false,
          },
          'partial_data': false,
        },
      };
    }
    if (Uri.parse(path).path == '/api/v1/screener/symbols') {
      final query = Uri.parse(path).queryParameters;
      final market = query['market'];
      if (market != null && market != 'CRYPTO') instrumentQueries.add(query);
      if (market == 'STOCKS' &&
          query['region'] == 'INTERNATIONAL' &&
          query['search'] == '') {
        return {
          'data': {
            'symbols': [
              {'symbol': 'AAPL', 'name': 'Apple Inc.'},
              {'symbol': 'NVDA', 'name': 'NVIDIA Corporation'},
            ],
          },
        };
      }
      if (market == 'FOREX' && query['search'] == 'USDZAR') {
        return {
          'data': {
            'symbols': [
              {
                'symbol': 'USDZAR',
                'base_currency': 'USD',
                'quote_currency': 'ZAR',
              },
            ],
          },
        };
      }
      if (query['search'] == 'remote pair' || query['search'] == 'no results') {
        return {
          'data': {
            'symbols': [
              if (query['search'] == 'remote pair') {'symbol': '$market-MATCH'},
            ],
          },
        };
      }
      if (market == 'DERIV' && query['search'] == '500') {
        final firstPage = query['page'] == '1';
        return {
          'data': {
            'symbols': [
              {'symbol': firstPage ? 'CRASH500' : 'BOOM500'},
            ],
            'pagination': {'has_more': firstPage},
          },
        };
      }
      if (market == 'FOREX') {
        final page = int.parse(query['page']!);
        forexCatalogPages.add(page);
        // The secondary host only has the configured seed list.
        final total = Uri.parse(path).hasAuthority ? 63 : 10;
        return {
          'data': {
            'symbols': [
              for (
                var index = (page - 1) * 10;
                index < page * 10 && index < total;
                index++
              )
                {'symbol': index == 10 ? 'EXTRA-FX' : 'FX$index'},
            ],
            'pagination': {'has_more': page * 10 < total},
          },
        };
      }
      if (query['market'] == 'DERIV') {
        final symbol = {
          'BOOM': 'BOOM500',
          'CRASH': 'CRASH500',
          'JUMP': 'JD50',
          'RANGE BREAK': 'RDBULL',
          'VOLATILITY': 'R_75',
        }[query['search']];
        return {
          'data': {
            'symbols': [
              if (symbol != null) {'symbol': symbol},
            ],
          },
        };
      }
      final segment = query['segment'] ?? 'SPOT';
      final page = int.tryParse(query['page'] ?? '') ?? 1;
      final symbols = pagedCatalog
          ? page == 1
                ? List.generate(
                    10,
                    (index) => asset(symbol: 'COIN${index}USDT'),
                  )
                : [asset(symbol: 'EXTRAUSDT')]
          : [asset()];
      return {
        'data': {
          'segment': segment,
          'symbols': symbols,
          'pagination': {
            'current_page': page,
            'last_page': pagedCatalog ? 2 : 1,
            'total': pagedCatalog ? 11 : 1,
            'has_more': pagedCatalog && page == 1,
          },
        },
      };
    }
    if (path.startsWith('/api/v1/screener/results')) {
      if (Uri.parse(path).queryParameters['region'] == 'INTERNATIONAL') {
        stockQuoteAttempts++;
        if (failStockQuotes) throw StateError('Stock quote feed unavailable');
      }
      return {
        'data': {
          'results': Uri.parse(path).queryParameters['market'] == 'FOREX'
              ? [
                  ...List.generate(10, (index) => asset(symbol: 'FX$index')),
                  asset(symbol: 'EXTRA-FX', price: 123.45, changePercent: -1),
                ]
              : [asset()],
        },
      };
    }
    throw StateError('Unexpected request: $path');
  }

  static Map<String, dynamic> asset({
    String symbol = 'BTCUSDT',
    double price = 68000,
    double changePercent = 2.4,
    double quoteVolume = 2500000000,
  }) => {
    'symbol': symbol,
    'name': '${symbol.replaceAll('USDT', '')} / Tether',
    'base_currency': symbol.replaceAll('USDT', ''),
    'quote_currency': 'USDT',
    'logo_url': '',
    'price': price,
    'change_percent': changePercent,
    'trend': 'BULLISH',
    'quote_volume': quoteVolume,
  };
}
