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

  String _market = 'CRYPTO';
  String _stockRegion = 'INTERNATIONAL';
  List<_HomeScreenerQuote> _quotes = const [];
  final ScrollController _marketTabsController = ScrollController();
  Timer? _timer;
  Timer? _searchDebounce;
  final _searchController = TextEditingController();
  String _search = '';

  void _changeSearch(String value) {
    final search = value.trim().toUpperCase();
    if (search == _search) return;
    _searchDebounce?.cancel();
    setState(() {
      _search = search;
      _resetCatalog();
    });
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _searchDebounce = null;
      _fetchCatalog();
    });
  }

  final _catalog = <String, _HomeScreenerQuote>{};
  int _catalogGeneration = 0;
  int _page = 1;
  String _segment = 'SPOT';
  bool _more = true;
  bool _fetchingCatalog = false;
  bool _catalogFailed = false;

  void _resetCatalog() {
    _catalogGeneration++;
    _catalog.clear();
    _page = 1;
    _segment = 'SPOT';
    _more = true;
    _fetchingCatalog = false;
    _catalogFailed = false;
    _updatedAt = null;
  }

  Future<void> _fetchCatalog() async {
    if (_fetchingCatalog || !_more || _searchDebounce?.isActive == true) return;
    final generation = _catalogGeneration;
    final region = _market == 'STOCKS' ? '&region=$_stockRegion' : '';
    final segment = _market == 'CRYPTO' ? '&segment=$_segment' : '';
    setState(() {
      _fetchingCatalog = true;
      _catalogFailed = false;
    });
    try {
      final response = await widget.apiClient.getJson(
        '/api/v1/screener/symbols?market=$_market$region$segment'
        '&page=$_page&per_page=50&search=${Uri.encodeQueryComponent(_search)}',
      );
      if (!mounted || generation != _catalogGeneration) return;
      final data = _screenerMap(response['data']);
      setState(() {
        for (final json in _screenerRows(data['symbols'])) {
          final quote = _HomeScreenerQuote.fromJson({
            ...json,
            if (_market == 'CRYPTO') 'segment': _segment,
          });
          if (quote.symbol.isNotEmpty) _catalog[quote.identity] = quote;
        }
        if (_screenerMap(data['pagination'])['has_more'] == true) {
          _page++;
        } else if (_market == 'CRYPTO' && _segment == 'SPOT') {
          _segment = 'FUTURES';
          _page = 1;
        } else {
          _more = false;
        }
        _fetchingCatalog = false;
      });
      if (_more && _page == 1) await _fetchCatalog();
    } catch (_) {
      if (!mounted || generation != _catalogGeneration) return;
      setState(() {
        _fetchingCatalog = false;
        _catalogFailed = true;
      });
    }
  }

  bool _loading = true;
  int _requestVersion = 0;
  String? _error;
  DateTime? _updatedAt;
  double _horizontalDragDistance = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _load(silent: true),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
      _startTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _load({bool silent = false}) async {
    final requestVersion = ++_requestVersion;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final requestedMarket = _market;
    final requestedStockRegion = _stockRegion;
    final stockQuery = requestedMarket == 'STOCKS'
        ? '&region=$requestedStockRegion'
        : '';
    final timeframe =
        requestedMarket == 'STOCKS' && requestedStockRegion != 'INTERNATIONAL'
        ? 'D1'
        : 'H1';
    try {
      final response = await widget.apiClient.getJson(
        '/api/v1/screener/results?market=$requestedMarket'
        '&timeframe=$timeframe$stockQuery'
        '&sort=change_percent&order=desc',
      );
      final data = _screenerMap(response['data']);
      final rows = _screenerRows(data['results'])
          .map(_HomeScreenerQuote.fromJson)
          .where((quote) => quote.symbol.isNotEmpty)
          .toList(growable: false);
      if (!mounted ||
          requestVersion != _requestVersion ||
          requestedMarket != _market ||
          requestedStockRegion != _stockRegion) {
        return;
      }
      setState(() {
        _quotes = rows;
        _loading = false;
        _error = null;
        _updatedAt = DateTime.tryParse(
          data['generated_at_utc']?.toString() ?? '',
        )?.toLocal();
      });
    } catch (_) {
      if (!mounted ||
          requestVersion != _requestVersion ||
          requestedMarket != _market ||
          requestedStockRegion != _stockRegion) {
        return;
      }
      setState(() {
        _loading = false;
        if (_quotes.isEmpty) {
          _error = '$requestedMarket live data is temporarily unavailable.';
        }
      });
    } finally {
      if (mounted && requestVersion == _requestVersion && !silent) {
        await _fetchCatalog();
      }
    }
  }

  void _selectMarket(String market) {
    if (market == _market) return;
    setState(() {
      _market = market;
      _resetCatalog();
      _quotes = const [];
      _loading = true;
      _error = null;
    });
    _revealSelectedMarket(market);
    _load();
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
    setState(() {
      _stockRegion = region;
      _resetCatalog();
      _quotes = const [];
      _loading = true;
      _error = null;
    });
    _load();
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
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: palette.success.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: palette.success.withValues(alpha: .5),
                  ),
                ),
                child: Text(
                  'QUOTES · 15S',
                  style: TextStyle(
                    color: palette.success,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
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
            _buildMarketBody(palette),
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
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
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
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                    onSelected: (_) => _selectStockRegion(region.$1),
                  );
                },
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
              child: _buildMarketBody(palette),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMarketBody(TradeXPalette palette) {
    if (_search.isEmpty && _loading && _quotes.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_search.isEmpty &&
        _error != null &&
        _quotes.isEmpty &&
        _catalog.isEmpty) {
      return _HomeScreenerMessage(message: _error!, onRetry: _load);
    }
    if (_search.isEmpty && _quotes.isEmpty && _catalog.isEmpty) {
      return const _HomeScreenerMessage(
        message: 'No live instruments are available for this market.',
      );
    }

    final byIdentity = {
      for (final quote in _quotes)
        if (quote.symbol.contains(_search) ||
            _catalog.containsKey(quote.identity))
          quote.identity: quote,
    };
    for (final entry in _catalog.entries) {
      byIdentity.putIfAbsent(entry.key, () => entry.value);
    }
    final rows = byIdentity.values.toList(growable: false);
    if (_search.isNotEmpty && rows.isEmpty) {
      if (_catalogFailed) {
        return _HomeScreenerMessage(
          message: 'Search is temporarily unavailable.',
          onRetry: ({bool silent = false}) => _fetchCatalog(),
        );
      }
      return _HomeScreenerMessage(
        message: _more
            ? 'Searching instruments...'
            : 'No matching instruments.',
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
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_search.isEmpty && _updatedAt != null)
              Text(
                'Updated ${_screenerTime(_updatedAt!)}',
                style: TextStyle(color: palette.secondaryText, fontSize: 10),
              ),
          ],
        ),
        const SizedBox(height: 7),
        SizedBox(
          key: const ValueKey('home-screener-results-viewport'),
          height: visibleRows * 53.0,
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (event) {
              if (event.metrics.extentAfter < 530 && !_catalogFailed) {
                _fetchCatalog();
              }
              return false;
            },
            child: ListView.separated(
              key: ValueKey('home-screener-results-${_market.toLowerCase()}'),
              physics: const BouncingScrollPhysics(),
              itemCount: rows.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: palette.border),
              itemBuilder: (context, index) => _HomeScreenerRow(
                quote: rows[index],
                onTap: () => _openChart(rows[index]),
              ),
            ),
          ),
        ),
        if (_catalogFailed || (_more && rows.length <= visibleRows))
          TextButton(
            onPressed: _fetchingCatalog ? null : _fetchCatalog,
            child: Text(_catalogFailed ? 'Retry instruments' : 'Load more'),
          ),
      ],
    );
  }
}

class _HomeScreenerRow extends StatelessWidget {
  const _HomeScreenerRow({required this.quote, required this.onTap});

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
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.goldSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                quote.symbol.substring(0, math.min(3, quote.symbol.length)),
                style: TextStyle(
                  color: palette.goldText,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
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
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    quote.trend,
                    maxLines: 1,
                    style: TextStyle(
                      color: palette.secondaryText,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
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
                fontSize: 12,
                fontWeight: FontWeight.w800,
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
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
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
  final Future<void> Function({bool silent})? onRetry;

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
              fontSize: 12,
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
    required this.price,
    required this.changePercent,
    required this.trend,
    required this.segment,
    required this.hasQuote,
    required this.exchange,
    required this.tradingViewSymbol,
  });

  factory _HomeScreenerQuote.fromJson(Map<String, dynamic> json) =>
      _HomeScreenerQuote(
        symbol: json['symbol']?.toString().trim().toUpperCase() ?? '',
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
  final double price;
  final double changePercent;
  final String trend;
  final String segment;
  final bool hasQuote;
  String get identity => '${segment == 'FUTURES' ? segment : ''}:$symbol';
  final String exchange;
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
