part of '../home_dashboard_screen.dart';

class _HomeMarketScreener extends StatefulWidget {
  const _HomeMarketScreener({required this.apiClient});

  final ApiGateway apiClient;

  @override
  State<_HomeMarketScreener> createState() => _HomeMarketScreenerState();
}

class _HomeMarketScreenerState extends State<_HomeMarketScreener>
    with WidgetsBindingObserver {
  static const _markets = <(String, String)>[
    ('CRYPTO', 'Crypto'),
    ('FOREX', 'Forex'),
    ('STOCKS', 'Stocks'),
    ('DERIV', 'Deriv'),
    ('COMMODITY', 'Commodity'),
    ('INDICES', 'Indices'),
  ];
  static const _stockRegions = <(String, String)>[
    ('SRI_LANKA', 'CSE'),
    ('INDIA', 'India'),
    ('INTERNATIONAL', 'International'),
  ];

  static const _derivGroups = [
    'All',
    'Boom',
    'Crash',
    'Jump',
    'Range Break',
    'Volatility',
  ];

  String _derivGroup = 'All';
  String get _catalogSearch =>
      _search.isNotEmpty || _market != 'DERIV' || _derivGroup == 'All'
      ? _search
      : _derivGroup.toUpperCase();

  bool _matchesDerivGroup(_HomeScreenerQuote quote) {
    if (_market != 'DERIV' || _derivGroup == 'All') return true;
    final group = _derivGroup.toUpperCase();
    return quote.name.startsWith(group) ||
        quote.symbol.startsWith(group) ||
        (group == 'VOLATILITY' &&
            RegExp(r'^(?:R_|1HZ)').hasMatch(quote.symbol));
  }

  String _market = 'CRYPTO';
  String _stockRegion = 'INTERNATIONAL';
  late final _cache = _HomeScreenerCubit(widget.apiClient);
  (String, String) get _marketKey =>
      (_market, _market == 'STOCKS' ? _stockRegion : '');
  final ScrollController _marketTabsController = ScrollController();
  Timer? _timer;
  Timer? _searchDebounce;
  final _searchController = TextEditingController();
  String _search = '';
  double _horizontalDragDistance = 0;

  void _changeSearch(String value) {
    final search = value.trim().toUpperCase();
    if (search == _search) return;
    _searchDebounce?.cancel();
    setState(() => _search = search);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _searchDebounce = null;
      unawaited(_loadCatalog());
    });
  }

  Future<void> _loadCatalog({bool nextPage = false}) {
    if (_searchDebounce?.isActive == true) return Future<void>.value();
    return _cache.loadCatalog(_marketKey, _catalogSearch, nextPage: nextPage);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadMarket());
    _startTimer();
    WidgetsBinding.instance.addObserver(this);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      _HomeScreenerCubit.refreshInterval,
      (_) => _cache.refreshQuotes(_marketKey, force: true),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_cache.refreshQuotes(_marketKey, force: true));
      _startTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _loadMarket({bool force = false}) async {
    final key = _marketKey;
    await Future.wait([
      _cache.refreshQuotes(key, force: force),
      _loadCatalog(),
    ]);
  }

  void _selectMarket(String market) {
    if (market == _market) return;
    setState(() => _market = market);
    _revealSelectedMarket(market);
    unawaited(_loadMarket());
  }

  void _revealSelectedMarket(String market) {
    final index = _markets.indexWhere((item) => item.$1 == market);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_marketTabsController.hasClients) return;
      final target = (index * 86.0).clamp(
        0.0,
        _marketTabsController.position.maxScrollExtent,
      );
      _marketTabsController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _moveMarket(int direction) {
    final current = _markets.indexWhere((item) => item.$1 == _market);
    final next = (current + direction).clamp(0, _markets.length - 1);
    if (next != current) _selectMarket(_markets[next].$1);
  }

  void _selectStockRegion(String region) {
    if (region == _stockRegion) return;
    setState(() => _stockRegion = region);
    unawaited(_loadMarket());
  }

  void _openChart(_HomeScreenerQuote quote) {
    final qualifiedSymbol = _screenerTradingViewSymbol(
      market: _market,
      quote: quote,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/market-screener/tradingview'),
        builder: (_) => TradingViewChartScreen.qualified(
          qualifiedSymbol: qualifiedSymbol,
          interval: _market == 'STOCKS' && _stockRegion != 'INTERNATIONAL'
              ? 'D'
              : '60',
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    unawaited(_cache.close());
    _marketTabsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      key: const ValueKey('home-market-screener'),
      padding: const EdgeInsets.all(14),
      decoration: _panelDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.monitor_heart_rounded, color: palette.goldText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Market Screener',
                  style: TextStyle(
                    color: palette.primaryText,
                    fontSize: 17 * TradeXTypography.scale,
                    fontWeight: TradeXTypography.black,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: palette.success.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(99 * TradeXRadii.scale),
                  border: Border.all(
                    color: palette.success.withValues(alpha: .5),
                  ),
                ),
                child: Text(
                  'QUOTES · ${_HomeScreenerCubit.refreshInterval.inSeconds}S',
                  style: TextStyle(
                    color: palette.success,
                    fontSize: 9 * TradeXTypography.scale,
                    fontWeight: TradeXTypography.black,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('home-screener-search'),
            controller: _searchController,
            maxLength: 30,
            textInputAction: TextInputAction.search,
            onChanged: _changeSearch,
            decoration: InputDecoration(
              hintText: 'Search symbol or instrument',
              counterText: '',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        _changeSearch('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          if (_search.isNotEmpty) ...[
            const SizedBox(height: 8),
            _marketBody(palette),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView.separated(
              controller: _marketTabsController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _markets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final market = _markets[index];
                final selected = market.$1 == _market;
                return ChoiceChip(
                  key: ValueKey('home-screener-${market.$1.toLowerCase()}'),
                  label: Text(market.$2),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: palette.gold,
                  backgroundColor: palette.surfaceRaised,
                  side: BorderSide(
                    color: selected ? palette.gold : palette.borderStrong,
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.black : palette.primaryText,
                    fontSize: TradeXTypography.caption,
                    fontWeight: TradeXTypography.extraBold,
                  ),
                  onSelected: (_) => _selectMarket(market.$1),
                );
              },
            ),
          ),
          if (_market == 'STOCKS') ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                key: const ValueKey('home-screener-stock-regions'),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _stockRegions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final region = _stockRegions[index];
                  final selected = region.$1 == _stockRegion;
                  return ChoiceChip(
                    key: ValueKey(
                      'home-screener-stock-${region.$1.toLowerCase()}',
                    ),
                    label: Text(region.$2),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: palette.gold,
                    backgroundColor: palette.surfaceRaised,
                    side: BorderSide(
                      color: selected ? palette.gold : palette.borderStrong,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.black : palette.primaryText,
                      fontSize: 10.5 * TradeXTypography.scale,
                      fontWeight: TradeXTypography.extraBold,
                    ),
                    onSelected: (_) => _selectStockRegion(region.$1),
                  );
                },
              ),
            ),
          ],
          if (_market == 'DERIV') ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: SingleChildScrollView(
                key: const ValueKey('home-screener-deriv-groups'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _derivGroups
                      .map((group) {
                        final selected = group == _derivGroup;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: ValueKey('home-screener-deriv-$group'),
                            label: Text(group),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: palette.gold,
                            backgroundColor: palette.surfaceRaised,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.black
                                  : palette.primaryText,
                              fontSize: 10.5 * TradeXTypography.scale,
                              fontWeight: TradeXTypography.extraBold,
                            ),
                            onSelected: (_) {
                              if (selected) return;
                              setState(() => _derivGroup = group);
                              unawaited(_loadCatalog());
                            },
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
              ),
            ),
          ],
          if (_search.isEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              key: const ValueKey('home-screener-swipe-area'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => _horizontalDragDistance = 0,
              onHorizontalDragUpdate: (details) {
                _horizontalDragDistance += details.delta.dx;
              },
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -180 || _horizontalDragDistance < -48) {
                  _moveMarket(1);
                } else if (velocity > 180 || _horizontalDragDistance > 48) {
                  _moveMarket(-1);
                }
              },
              child: _marketBody(palette),
            ),
          ],
        ],
      ),
    );
  }

  Widget _marketBody(TradeXPalette palette) =>
      BlocBuilder<_HomeScreenerCubit, _HomeScreenerCache>(
        bloc: _cache,
        builder: (context, state) {
          final quotes = state.quotes[_marketKey];
          final catalog = state.catalogs[(_marketKey, _catalogSearch)];
          return _buildMarketBody(palette, quotes, catalog);
        },
      );

  Widget _buildMarketBody(
    TradeXPalette palette,
    _ScreenerQuotes? quotePage,
    _ScreenerCatalog? catalog,
  ) {
    final quotes = quotePage?.rows ?? const <_HomeScreenerQuote>[];
    final catalogRows = catalog?.rows ?? const <String, _HomeScreenerQuote>{};
    final loading = quotePage == null;
    final updatedAt = quotePage?.updatedAt;
    final hasMore = catalog?.hasMore ?? true;
    final catalogFailed = catalog?.failed ?? false;
    if (_search.isEmpty &&
        (loading || catalog == null) &&
        quotes.isEmpty &&
        catalogRows.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_search.isEmpty &&
        quotePage?.failed == true &&
        quotes.isEmpty &&
        catalogRows.isEmpty) {
      return _HomeScreenerMessage(
        message: '$_market live data is temporarily unavailable.',
        onRetry: () => _loadMarket(force: true),
      );
    }
    if (_search.isEmpty && quotes.isEmpty && catalogRows.isEmpty) {
      return const _HomeScreenerMessage(
        message: 'No live instruments are available for this market.',
      );
    }

    final liveByIdentity = {for (final quote in quotes) quote.identity: quote};
    final initialQuotes = quotes.where(
      (quote) =>
          _matchesDerivGroup(quote) &&
          (quote.symbol.contains(_search) || quote.name.contains(_search)),
    );
    final byIdentity = {
      for (final quote in initialQuotes.take(10)) quote.identity: quote,
    };
    for (final entry in catalogRows.entries) {
      if (_matchesDerivGroup(entry.value)) {
        byIdentity.putIfAbsent(
          entry.key,
          () => liveByIdentity[entry.key] ?? entry.value,
        );
      }
    }
    final rows = byIdentity.values.toList(growable: false);
    if (rows.isEmpty) {
      if (catalogFailed) {
        return _HomeScreenerMessage(
          message: 'Search is temporarily unavailable.',
          onRetry: () => _loadCatalog(nextPage: true),
        );
      }
      return _HomeScreenerMessage(
        message: hasMore
            ? (_search.isEmpty
                  ? 'Loading instruments...'
                  : 'Searching instruments...')
            : 'No matching instruments.',
        onRetry: catalog?.hasMore == true
            ? () => _loadCatalog(nextPage: true)
            : null,
      );
    }
    final visibleRows = math.min(_search.isEmpty ? 8 : 4, rows.length);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _search.isEmpty
                    ? 'Showing $visibleRows · ${rows.length} loaded'
                    : 'Matching instruments',
                key: const ValueKey('home-screener-count'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.secondaryText,
                  fontSize: TradeXTypography.caption,
                  fontWeight: TradeXTypography.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_search.isEmpty && updatedAt != null)
              Text(
                'Updated ${_screenerTime(updatedAt!)}',
                style: TextStyle(
                  color: palette.secondaryText,
                  fontSize: 10 * TradeXTypography.scale,
                ),
              ),
          ],
        ),
        const SizedBox(height: 7),
        SizedBox(
          key: const ValueKey('home-screener-results-viewport'),
          height: visibleRows * 53.0,
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (event) {
              if (event.depth == 0 &&
                  (event.scrollDelta ?? 0) > 0 &&
                  event.metrics.extentAfter < 106 &&
                  !catalogFailed &&
                  hasMore) {
                _loadCatalog(nextPage: true);
              }
              return false;
            },
            child: ListView.separated(
              key: ValueKey('home-screener-results-${_market.toLowerCase()}'),
              primary: false,
              physics: const BouncingScrollPhysics(),
              itemCount: rows.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: palette.border),
              itemBuilder: (context, index) => _HomeScreenerRow(
                market: _market,
                quote: rows[index],
                catalogQuote: catalogRows[rows[index].identity],
                onTap: () => _openChart(rows[index]),
              ),
            ),
          ),
        ),
        if (catalogFailed || (hasMore && rows.length <= visibleRows))
          TextButton(
            onPressed: () => _loadCatalog(nextPage: true),
            child: Text(catalogFailed ? 'Retry instruments' : 'Load more'),
          ),
      ],
    );
  }
}

class _HomeScreenerRow extends StatelessWidget {
  const _HomeScreenerRow({
    required this.market,
    required this.quote,
    required this.catalogQuote,
    required this.onTap,
  });

  final String market;
  final _HomeScreenerQuote? catalogQuote;

  final _HomeScreenerQuote quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final positive = quote.changePercent >= 0;
    final movement = !quote.hasQuote
        ? palette.secondaryText
        : positive
        ? palette.success
        : palette.error;
    return InkWell(
      key: ValueKey(
        'home-screener-quote-${quote.segment == 'FUTURES' ? quote.identity : quote.symbol}',
      ),
      onTap: onTap,
      borderRadius: BorderRadius.circular(TradeXRadii.sm),
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            ScreenerInstrumentAvatar(
              market: market,
              symbol: quote.symbol,
              baseCurrency: quote.baseCurrency.isNotEmpty
                  ? quote.baseCurrency
                  : catalogQuote?.baseCurrency ?? '',
              quoteCurrency: quote.quoteCurrency.isNotEmpty
                  ? quote.quoteCurrency
                  : catalogQuote?.quoteCurrency ?? '',
              logoUrl: quote.logoUrl.isNotEmpty
                  ? quote.logoUrl
                  : catalogQuote?.logoUrl ?? '',
              size: 36,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    quote.symbol,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.primaryText,
                      fontSize: 13 * TradeXTypography.scale,
                      fontWeight: TradeXTypography.black,
                    ),
                  ),
                  Text(
                    quote.trend,
                    maxLines: 1,
                    style: TextStyle(
                      color: palette.secondaryText,
                      fontSize: 9.5 * TradeXTypography.scale,
                      fontWeight: TradeXTypography.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _screenerPrice(quote.price),
              style: TextStyle(
                color: palette.primaryText,
                fontSize: TradeXTypography.bodySmall,
                fontWeight: TradeXTypography.extraBold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 62,
              child: Text(
                quote.hasQuote
                    ? '${positive ? '+' : ''}${quote.changePercent.toStringAsFixed(2)}%'
                    : '—',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: movement,
                  fontSize: TradeXTypography.caption,
                  fontWeight: TradeXTypography.black,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.candlestick_chart_rounded,
              size: 16,
              color: palette.goldText,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeScreenerMessage extends StatelessWidget {
  const _HomeScreenerMessage({required this.message, this.onRetry});

  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 140,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.query_stats_rounded, color: context.palette.goldText),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.palette.secondaryText,
              fontSize: TradeXTypography.bodySmall,
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: () => onRetry!(), child: const Text('Retry')),
        ],
      ),
    ),
  );
}

class _HomeScreenerQuote {
  const _HomeScreenerQuote({
    required this.symbol,
    required this.name,
    required this.price,
    required this.changePercent,
    required this.trend,
    required this.segment,
    required this.hasQuote,
    required this.exchange,
    required this.tradingViewSymbol,
    required this.baseCurrency,
    required this.quoteCurrency,
    required this.logoUrl,
  });

  factory _HomeScreenerQuote.fromJson(Map<String, dynamic> json) =>
      _HomeScreenerQuote(
        symbol: json['symbol']?.toString().trim().toUpperCase() ?? '',
        baseCurrency:
            json['base_currency']?.toString().trim().toUpperCase() ?? '',
        quoteCurrency:
            json['quote_currency']?.toString().trim().toUpperCase() ?? '',
        logoUrl: json['logo_url']?.toString().trim() ?? '',
        name: json['name']?.toString().trim().toUpperCase() ?? '',
        price: _screenerNumber(json['close'] ?? json['price']),
        changePercent: _screenerNumber(json['change_percent']),
        segment: json['segment']?.toString() ?? '',
        hasQuote: json['change_percent'] != null,
        trend:
            json['trend']?.toString().trim().toUpperCase() ??
            (json['segment']?.toString() ?? 'QUOTE UNAVAILABLE'),
        exchange: json['exchange']?.toString().trim().toUpperCase() ?? '',
        tradingViewSymbol:
            json['tradingview_symbol']?.toString().trim().toUpperCase() ?? '',
      );

  final String symbol;
  final String name;
  final double price;
  final double changePercent;
  final String trend;
  final String segment;
  final bool hasQuote;
  String get identity => '${segment == 'FUTURES' ? segment : ''}:$symbol';
  final String exchange;
  final String baseCurrency;
  final String quoteCurrency;
  final String logoUrl;
  final String tradingViewSymbol;
}

String _screenerTradingViewSymbol({
  required String market,
  required _HomeScreenerQuote quote,
}) {
  if (market == 'CRYPTO' && quote.segment == 'FUTURES') {
    return 'BINANCE:${quote.symbol}.P';
  }
  if (quote.tradingViewSymbol.contains(':')) return quote.tradingViewSymbol;
  final symbol = quote.symbol.replaceAll(RegExp(r'[^A-Z0-9._-]'), '');
  final resolved = const TradeIdeaTradingViewSymbolResolver().resolve(
    category: market,
    symbol: symbol,
  );
  if (resolved != null) return resolved;
  return switch (market) {
    'CRYPTO' => 'BINANCE:$symbol',
    'FOREX' => 'OANDA:$symbol',
    'STOCKS' => '${_stockTradingViewExchange(quote.exchange)}:$symbol',
    'COMMODITY' =>
      symbol == 'XAUUSD' || symbol == 'XAGUSD'
          ? 'OANDA:$symbol'
          : 'TVC:$symbol',
    'INDICES' => 'TVC:$symbol',
    'DERIV' => 'OANDA:$symbol',
    _ => 'TVC:$symbol',
  };
}

String _stockTradingViewExchange(String exchange) => switch (exchange) {
  'NASDAQ' || 'NYSE' || 'NSE' || 'BSE' => exchange,
  'CSE' || 'XCOL' => 'CSELK',
  _ => 'NASDAQ',
};

Map<String, dynamic> _screenerMap(Object? value) => value is Map
    ? value.map((key, value) => MapEntry(key.toString(), value))
    : <String, dynamic>{};

List<Map<String, dynamic>> _screenerRows(Object? value) => value is List
    ? value.map(_screenerMap).toList(growable: false)
    : const <Map<String, dynamic>>[];

double _screenerNumber(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;

String _screenerPrice(double value) {
  if (value == 0) return '—';
  if (value.abs() >= 1000) return value.toStringAsFixed(2);
  if (value.abs() >= 1) return value.toStringAsFixed(4);
  return value.toStringAsFixed(6);
}

String _screenerTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
