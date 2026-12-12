part of '../home_dashboard_screen.dart';

class _HomeInstrumentSearch extends StatefulWidget {
  const _HomeInstrumentSearch({
    required this.api,
    required this.news,
    required this.loadEquityListings,
    this.fieldKey,
    this.hintText = 'Search any instrument',
    this.onSearchingChanged,
  });
  final ApiGateway api;
  final MarketNewsRepositoryContract news;
  final EquityListingsLoader loadEquityListings;
  final Key? fieldKey;
  final String hintText;
  final ValueChanged<bool>? onSearchingChanged;

  @override
  State<_HomeInstrumentSearch> createState() => _HomeInstrumentSearchState();
}

class _HomeInstrumentSearchState extends State<_HomeInstrumentSearch> {
  static const _markets = <_ScreenerMarketKey, String>{
    ('CRYPTO', 'SPOT'): 'Crypto',
    ('CRYPTO', 'FUTURES'): 'Crypto',
    ('FOREX', ''): 'Forex',
    ('STOCKS', 'SRI_LANKA'): 'CSE',
    ('STOCKS', 'INDIA'): 'India',
    ('STOCKS', 'INTERNATIONAL'): 'International Stocks',
    ('DERIV', ''): 'Deriv',
    ('COMMODITY', ''): 'Commodity',
    ('INDICES', ''): 'Indices',
  };
  final _input = TextEditingController();
  late final _catalog = _HomeScreenerCubit(widget.api);
  late final _searchIndex = _loadSearchIndex();
  Timer? _debounce;
  int _generation = 0;
  bool _loading = false;
  bool _failed = false;
  bool _hasMore = false;
  List<(_ScreenerMarketKey, _HomeScreenerQuote)> _results = [];

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    unawaited(_catalog.close());
    super.dispose();
  }

  void _schedule(String input) {
    _debounce?.cancel();
    final generation = ++_generation;
    final query = input.trim();
    widget.onSearchingChanged?.call(query.length >= 2);
    setState(() {
      _loading = query.length >= 2;
      _failed = false;
      _hasMore = false;
      _results = [];
    });
    if (_loading) {
      _debounce = Timer(const Duration(milliseconds: 650), () async {
        await _search(query, generation);
      });
    }
  }

  Future<void> _search(
    String query,
    int generation, {
    bool nextPage = false,
  }) async {
    final deriv = query.replaceFirstMapped(
      RegExp(
        r'^(boom|crash|jump|volatility|range ?break)(\d+)$',
        caseSensitive: false,
      ),
      (match) => '${match[1]} ${match[2]}',
    );
    final indexFuture = _searchIndex;
    final groups = await Future.wait(
      _markets.keys.map((key) async {
        var term = key.$1 == 'DERIV' ? deriv : query;
        await _catalog.loadCatalog(key, term, nextPage: nextPage);
        var page = _catalog.state.catalogs[(key, term)];
        if (mounted &&
            generation == _generation &&
            term != query &&
            page?.rows.isEmpty == true &&
            page?.failed == false) {
          term = query;
          await _catalog.loadCatalog(key, term, nextPage: nextPage);
          page = _catalog.state.catalogs[(key, term)];
        }
        return (key, page);
      }),
    );
    final indexed = await indexFuture;
    if (!mounted || generation != _generation) return;
    final normalized = _instrumentKey(query);
    final ranked = <String, (int, _InstrumentResult)>{};
    void addIndexMatches({bool allowTypos = false}) {
      for (final entry in indexed) {
        final rank = entry.rank(normalized, allowTypos: allowTypos);
        if (rank == null) continue;
        final key = _instrumentResultKey(entry.result);
        final previous = ranked[key];
        if (previous == null || rank < previous.$1) {
          ranked[key] = (rank, previous?.$2 ?? entry.result);
        }
      }
    }

    if (normalized.isNotEmpty) {
      addIndexMatches();
    }
    for (final (market, page) in groups) {
      for (final quote in page?.rows.values ?? <_HomeScreenerQuote>[]) {
        final result = (market, quote);
        final key = _instrumentResultKey(result);
        final indexedRank = ranked[key]?.$1 ?? 6;
        final rank = _InstrumentSearchEntry(result).rank(normalized) ?? 6;
        ranked[key] = (math.min(rank, indexedRank), result);
      }
    }
    if (normalized.isNotEmpty && !ranked.values.any((entry) => entry.$1 <= 3)) {
      addIndexMatches(allowTypos: true);
    }
    final ordered = ranked.values.toList()
      ..sort((a, b) {
        final rank = a.$1.compareTo(b.$1);
        return rank == 0 ? a.$2.$2.symbol.compareTo(b.$2.$2.symbol) : rank;
      });
    final results = ordered.map((entry) => entry.$2).toList(growable: false);
    setState(() {
      _results = results;
      _failed = groups.any((group) => group.$2?.failed == true);
      _hasMore = groups.any(
        (group) => group.$2?.failed == false && group.$2?.hasMore == true,
      );
      _loading = false;
    });
  }

  Future<List<_InstrumentSearchEntry>> _loadSearchIndex() async {
    final groups = await Future.wait([
      widget.loadEquityListings().then(_equitySearchEntries),
      for (final market in _markets.keys)
        if (market != ('STOCKS', 'SRI_LANKA')) _loadProviderEntries(market),
    ]);
    return [
      ...groups.expand((group) => group),
      _InstrumentSearchEntry((
        ('COMMODITY', ''),
        _referenceInstrument(
          symbol: 'WTI',
          name: 'WTI Crude Oil Futures CFD',
          currency: 'USD',
        ),
      )),
    ];
  }

  Future<List<_InstrumentSearchEntry>> _loadProviderEntries(
    _ScreenerMarketKey key,
  ) async {
    final (market, segmentOrRegion) = key;
    final base = TradeXApiConfig.baseUrl;
    final host =
        (market == 'DERIV' ||
                market == 'FOREX' ||
                key == ('STOCKS', 'INTERNATIONAL')) &&
            Uri.parse(base).host == TradeXApiConfig.productionHost
        ? base
        : '';
    final filters = [
      if (market == 'CRYPTO') 'segment=$segmentOrRegion',
      if (market == 'STOCKS') 'region=$segmentOrRegion',
    ];
    final entries = <_InstrumentSearchEntry>[];
    var page = 1;
    try {
      while (mounted) {
        final path =
            '$host/api/v1/screener/symbols?'
            '${['market=$market', ...filters, if (market == 'FOREX') 'page=$page&per_page=50'].join('&')}';
        final response = await widget.api.getJson(path);
        final data = _screenerMap(response['data']);
        for (final row in _screenerRows(data['symbols'])) {
          final quote = _HomeScreenerQuote.fromJson({
            ...row,
            if (market == 'CRYPTO') 'segment': segmentOrRegion,
          });
          if (quote.symbol.isEmpty) continue;
          final aliases = row['aliases'];
          entries.add(
            _InstrumentSearchEntry(
              (key, quote),
              [
                if (aliases is List) ...aliases.whereType<String>(),
                if (row['provider_symbol'] is String)
                  row['provider_symbol'] as String,
              ],
            ),
          );
        }
        if (market != 'FOREX' ||
            _screenerMap(data['pagination'])['has_more'] != true)
          break;
        page++;
      }
    } catch (_) {
      // Keep available entries. The regular query can retry a failed market.
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: widget.fieldKey,
        controller: _input,
        maxLength: 30,
        onChanged: _schedule,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.hintText,
          counterText: '',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _loading
              ? const _InstrumentSearchDots()
              : _input.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _input.clear();
                    _schedule('');
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      ),
      if (_input.text.trim().length >= 2 && !_loading)
        Card(
          child: Column(
            children: [
              if (_results.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.builder(
                    primary: false,
                    shrinkWrap: true,
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final (market, quote) = _results[index];
                      return ListTile(
                        title: Text(quote.symbol),
                        subtitle: Text(
                          [
                            if (market == ('STOCKS', 'INDIA') &&
                                quote.exchange.isNotEmpty)
                              quote.exchange
                            else
                              _markets[market]!,
                            if (quote.name.isNotEmpty) quote.name,
                            if (quote.segment.isNotEmpty) quote.segment,
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _InstrumentDetails(
                                api: widget.api,
                                news: widget.news,
                                market: market,
                                instrument: quote,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              if (_failed)
                TextButton(
                  onPressed: () => _schedule(_input.text),
                  child: const Text('Some markets unavailable. Retry'),
                ),
              if (_hasMore)
                TextButton(
                  onPressed: () {
                    setState(() => _loading = true);
                    unawaited(
                      _search(
                        _input.text.trim(),
                        ++_generation,
                        nextPage: true,
                      ),
                    );
                  },
                  child: const Text('More results'),
                ),
              if (!_failed && _results.isEmpty)
                const ListTile(title: Text('No matching instruments.')),
            ],
          ),
        ),
    ],
  );
}

String _instrumentKey(String value) =>
    value.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

_HomeScreenerQuote _referenceInstrument({
  required String symbol,
  required String name,
  required String currency,
  String exchange = '',
}) => _HomeScreenerQuote.fromJson({
  'symbol': symbol,
  'name': name,
  'quote_currency': currency,
  'exchange': exchange,
});

class _InstrumentSearchDots extends StatefulWidget {
  const _InstrumentSearchDots();

  @override
  State<_InstrumentSearchDots> createState() => _InstrumentSearchDotsState();
}

class _InstrumentSearchDotsState extends State<_InstrumentSearchDots>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.palette.goldText;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Searching instruments',
      child: SizedBox(
        width: 65,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var index = 0; index < 5; index++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(
                      alpha:
                          reduceMotion ||
                              (_animation.value * 5).floor() == index
                          ? 1
                          : .3,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InstrumentDetails extends StatefulWidget {
  const _InstrumentDetails({
    required this.api,
    required this.news,
    required this.market,
    required this.instrument,
  });
  final ApiGateway api;
  final MarketNewsRepositoryContract news;
  final _ScreenerMarketKey market;
  final _HomeScreenerQuote instrument;

  @override
  State<_InstrumentDetails> createState() => _InstrumentDetailsState();
}

class _InstrumentDetailsState extends State<_InstrumentDetails> {
  _HomeScreenerQuote? _latest;
  DateTime? _updatedAt;
  String? _trend;
  String? _rsi;
  bool _loadingQuote = false;
  late final _news = widget.news.today();
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshQuote());
    _refresh = Timer.periodic(_HomeScreenerCubit.refreshInterval, (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_refreshQuote());
      }
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _refreshQuote() async {
    if (_loadingQuote || widget.instrument.segment == 'FUTURES') return;
    _loadingQuote = true;
    final (market, region) = widget.market;
    final symbol = Uri.encodeComponent(widget.instrument.symbol);
    final timeframe = market == 'STOCKS' && region != 'INTERNATIONAL'
        ? 'D1'
        : 'H1';
    try {
      final response = await widget.api.getJson(
        '/api/v1/screener/symbols/$symbol?market=$market&timeframe=$timeframe'
        '${market != 'STOCKS' || region.isEmpty ? '' : '&region=$region'}',
      );
      final data = _screenerMap(response['data']);
      final row = _screenerMap(data['symbol']);
      final quote = _HomeScreenerQuote.fromJson(row);
      if (!mounted || quote.symbol != widget.instrument.symbol) return;
      setState(() {
        _latest = quote;
        _updatedAt = DateTime.tryParse(
          data['generated_at_utc']?.toString() ?? '',
        )?.toLocal();
        _rsi = row['rsi_14']?.toString();
        final trend = row['trend']?.toString().trim();
        _trend = trend == null || trend.isEmpty ? null : trend;
      });
    } catch (_) {
      // Keep the last available price if the quote feed is unavailable.
    } finally {
      _loadingQuote = false;
    }
  }

  String? _chartSymbol() {
    final quote = widget.instrument;
    final (market, region) = widget.market;
    if (market == 'DERIV' &&
        {
          _instrumentKey(quote.symbol),
          _instrumentKey(quote.name),
        }.any((key) => key == 'BOOM1000' || key == 'BOOM1000INDEX')) {
      return 'DERIV:BOOM_1000_INDEX';
    }
    if (RegExp(r'^[A-Z0-9_]+:[A-Z0-9._-]+$')
        .hasMatch(quote.tradingViewSymbol)) {
      return quote.tradingViewSymbol;
    }
    if (region == 'SRI_LANKA' &&
        RegExp(r'^[A-Z0-9]+\.N[0-9]+$').hasMatch(quote.symbol)) {
      return 'CSELK:${quote.symbol}';
    }
    if (market == 'DERIV' ||
        (market == 'STOCKS' &&
            !{'NASDAQ', 'NYSE', 'NSE', 'BSE'}.contains(quote.exchange))) {
      return null;
    }
    return _screenerTradingViewSymbol(market: market, quote: quote);
  }

  @override
  Widget build(BuildContext context) {
    final instrument = widget.instrument;
    final chart = _chartSymbol();
    final region = widget.market.$2;
    final timeframe = widget.market.$1 == 'STOCKS' && region != 'INTERNATIONAL'
        ? 'D1'
        : 'H1';
    final interval = tradeIdeaTradingViewInterval(timeframe);
    final quote = _latest ?? instrument;
    final currency = region == 'SRI_LANKA' ? 'LKR' : instrument.quoteCurrency;
    final isCse = region == 'SRI_LANKA';
    return Scaffold(
      appBar: AppBar(title: Text(instrument.symbol)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (instrument.name.isNotEmpty)
            Text(
              instrument.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          const SizedBox(height: 12),
          if (chart == null)
            const Card(child: ListTile(title: Text('Chart data unavailable')))
          else ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.fullscreen_rounded),
                label: const Text('Full view'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TradingViewChartScreen.qualified(
                      qualifiedSymbol: chart,
                      interval: interval,
                      useInstrumentTheme: true,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 360,
              child: TradingViewChartView(
                qualifiedSymbol: chart,
                interval: interval,
                useInstrumentTheme: true,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('Latest available price'),
              subtitle: Text(
                [
                  if (quote.price > 0)
                    '$currency ${_screenerPrice(quote.price)}'.trim()
                  else
                    isCse ? 'CSE quote feed unavailable' : 'Quote unavailable',
                  if (quote.hasQuote)
                    '${quote.changePercent.toStringAsFixed(2)}%',
                  if (quote.price > 0 && _updatedAt != null)
                    'Updated ${_screenerTime(_updatedAt!)}',
                ].join(' · '),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('Technical analysis'),
              subtitle: Text(
                _trend != null || _rsi != null
                    ? [
                        timeframe,
                        if (_trend != null) _trend!,
                        if (_rsi != null) 'RSI $_rsi',
                      ].join(' · ')
                    : isCse
                    ? 'CSE indicator data unavailable'
                    : 'Trend data unavailable',
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              title: Text('Fundamental analysis'),
              subtitle: Text('Fundamental data unavailable'),
            ),
          ),
          const SizedBox(height: 12),
          const ListTile(title: Text('Today’s related news')),
          FutureBuilder<List<MarketNewsItem>>(
            future: _news,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return const ListTile(
                  title: Text('News is temporarily unavailable'),
                );
              }
              final symbol = _instrumentKey(instrument.symbol);
              final currencies = {
                instrument.baseCurrency,
                instrument.quoteCurrency,
              }..remove('');
              final related = snapshot.data!.where(
                (item) =>
                    item.affectedPairs.any(
                      (pair) => _instrumentKey(pair) == symbol,
                    ) ||
                    (widget.market.$1 == 'FOREX' &&
                        currencies.contains(item.currency.toUpperCase())),
              );
              if (related.isEmpty) {
                return const ListTile(title: Text('No related news today'));
              }
              return Column(
                children: [
                  for (final item in related)
                    ListTile(
                      title: Text(item.title),
                      subtitle: item.summary.isEmpty
                          ? null
                          : Text(item.summary),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
