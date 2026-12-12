part of '../crypto_market_screen.dart';

class CryptoMarketScreen extends StatefulWidget {
  const CryptoMarketScreen({
    super.key,
    required this.dependencies,
    this.enableDirectBubbleStream = true,
  });

  final MarketFeatureDependencies dependencies;
  final bool enableDirectBubbleStream;

  @override
  State<CryptoMarketScreen> createState() => _CryptoMarketScreenState();
}

class _CryptoMarketScreenState extends State<CryptoMarketScreen>
    with WidgetsBindingObserver {
  late final CryptoMarketCubit _cubit;
  late final CryptoMarketRepositoryContract _cryptoRepository;
  late final DashboardTradeIdeasRepository _tradeIdeasRepository;
  late final MarketScreenerRepositoryContract _screenerRepository;
  late final BinanceLiveTickerSource _liveTickerSource;
  final _search = TextEditingController();
  final _cryptoPageFooter = GlobalKey();
  Timer? _searchDebounce;
  final _marketSearchController = TextEditingController();
  Timer? _marketSearchDebounce;
  String _marketSearch = '';
  Map<String, MarketScreenerQuote> _marketLiveQuotes = const {};
  Timer? _liveRefreshTimer;
  var _appIsActive = true;
  var _typedQuery = '';
  String _selectedMarket = 'CRYPTO';
  String _stockRegion = 'INTERNATIONAL';
  String _derivGroup = '';
  MarketScreenerSnapshot? _screenerSnapshot;
  bool _screenerLoading = false;
  String? _screenerError;
  int _screenerRequestVersion = 0;
  int _catalogPage = 1;
  bool _catalogLoading = false;
  bool _catalogError = false;
  bool _refreshInFlight = false;
  bool _catalogPageRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final dependencies = widget.dependencies;
    _cryptoRepository = dependencies.repository;
    _liveTickerSource = dependencies.liveTickerSource;
    _cubit = CryptoMarketCubit(
      _cryptoRepository,
      watchlistStore: dependencies.watchlistRepository,
    );
    _tradeIdeasRepository = dependencies.tradeIdeasRepository;
    _screenerRepository = dependencies.screenerRepository;
    _cubit.initialize();
    _liveRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || !_appIsActive) return;
      if (_selectedMarket == 'CRYPTO') {
        _cubit.refreshBubbles();
      } else {
        _loadSelectedMarket(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (_appIsActive && _selectedMarket != 'CRYPTO') {
      _loadSelectedMarket(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveRefreshTimer?.cancel();
    _searchDebounce?.cancel();
    _search.dispose();
    _marketSearchDebounce?.cancel();
    _marketSearchController.dispose();
    _cubit.close();
    super.dispose();
  }

  Future<void> _reload() =>
      _selectedMarket == 'CRYPTO' ? _cubit.refresh() : _loadSelectedMarket();

  Future<void> _loadSelectedMarket({bool silent = false}) async {
    if (_selectedMarket == 'CRYPTO' ||
        _marketSearchDebounce?.isActive == true) {
      return;
    }
    final previous = _screenerSnapshot;
    if (silent && (_catalogLoading || _refreshInFlight)) return;
    _refreshInFlight = true;
    _catalogLoading = false;
    final requestVersion = ++_screenerRequestVersion;
    final market = _selectedMarket;
    final region = _stockRegion;
    final group = market == 'DERIV' ? _derivGroup : '';
    final loadInternationalCatalog =
        market == 'STOCKS' &&
        region == 'INTERNATIONAL' &&
        _marketSearch.isEmpty &&
        previous == null;
    var loadedInitialCatalog = false;
    if (!silent) {
      _catalogPageRequested = false;
      setState(() {
        _screenerLoading = true;
        _screenerError = null;
      });
    }
    try {
      final snapshot = await _screenerRepository.load(
        market: market,
        stockRegion: market == 'STOCKS' ? region : '',
        derivGroup: group,
        catalogPage: loadInternationalCatalog ? 1 : null,
        search: _marketSearch,
      );
      if (!mounted ||
          requestVersion != _screenerRequestVersion ||
          market != _selectedMarket ||
          region != _stockRegion) {
        return;
      }
      loadedInitialCatalog = loadInternationalCatalog;
      setState(() {
        if (previous == null) {
          if (_marketSearch.isEmpty) {
            _marketLiveQuotes = snapshot.liveQuotes;
          }
          _screenerSnapshot = MarketScreenerSnapshot(
            market: snapshot.market,
            timeframe: snapshot.timeframe,
            generatedAt: snapshot.generatedAt,
            quotes: [
              for (final quote in snapshot.quotes)
                _marketSearch.isNotEmpty && !quote.hasChange
                    ? _marketLiveQuotes[quote.symbol] ?? quote
                    : quote,
            ],
            hasMore: snapshot.hasMore,
            liveQuotes: _marketLiveQuotes,
          );
          _catalogPage = snapshot.nextCatalogPage;
          _catalogError = false;
        } else {
          final refreshed = {
            ...snapshot.liveQuotes,
            for (final quote in snapshot.quotes) quote.symbol: quote,
          };
          if (_marketSearch.isEmpty) _marketLiveQuotes = snapshot.liveQuotes;
          _screenerSnapshot = MarketScreenerSnapshot(
            market: snapshot.market,
            timeframe: snapshot.timeframe,
            generatedAt: snapshot.generatedAt,
            quotes: [
              for (final quote in previous.quotes)
                refreshed[quote.symbol]?.hasChange == true
                    ? refreshed[quote.symbol]!
                    : _marketSearch.isNotEmpty && quote.hasChange
                    ? quote
                    : refreshed[quote.symbol] ?? quote,
            ],
            hasMore: previous.hasMore,
            liveQuotes: _marketLiveQuotes,
          );
        }
        _screenerLoading = false;
        _screenerError = null;
      });
    } catch (_) {
      if (!mounted ||
          requestVersion != _screenerRequestVersion ||
          market != _selectedMarket ||
          region != _stockRegion) {
        return;
      }
      setState(() {
        _screenerLoading = false;
        _screenerError = '${_marketLabel(market)} live data is unavailable.';
      });
    } finally {
      if (requestVersion == _screenerRequestVersion) {
        _refreshInFlight = false;
        if (mounted && _catalogPageRequested) {
          _catalogPageRequested = false;
          unawaited(_loadNextCatalogPage());
        } else if (mounted && loadedInitialCatalog) {
          unawaited(_loadSelectedMarket(silent: true));
        }
      }
    }
  }

  Future<void> _loadNextCatalogPage() async {
    final snapshot = _screenerSnapshot;
    if (snapshot == null || !snapshot.hasMore || _catalogLoading) return;
    if (_screenerLoading || _refreshInFlight) {
      _catalogPageRequested = true;
      return;
    }
    final version = _screenerRequestVersion;
    final market = _selectedMarket;
    final region = _stockRegion;
    final group = _derivGroup;
    setState(() {
      _catalogLoading = true;
      _catalogError = false;
    });
    final quotes = {for (final quote in snapshot.quotes) quote.symbol: quote};
    try {
      MarketScreenerSnapshot page;
      do {
        page = await _screenerRepository.load(
          market: market,
          stockRegion: market == 'STOCKS' ? region : '',
          derivGroup: market == 'DERIV' ? group : '',
          catalogPage: _catalogPage,
          search: _marketSearch,
        );
        if (!mounted || version != _screenerRequestVersion) return;
        _catalogPage = page.nextCatalogPage;
        for (final quote in page.quotes) {
          quotes.putIfAbsent(
            quote.symbol,
            () => snapshot.liveQuotes[quote.symbol] ?? quote,
          );
        }
      } while (page.hasMore && quotes.length == snapshot.quotes.length);
      setState(() {
        _screenerSnapshot = MarketScreenerSnapshot(
          market: snapshot.market,
          timeframe: snapshot.timeframe,
          generatedAt: snapshot.generatedAt,
          quotes: quotes.values.toList(growable: false),
          hasMore: page.hasMore,
          liveQuotes: snapshot.liveQuotes,
        );
        _catalogLoading = false;
      });
    } catch (_) {
      if (!mounted || version != _screenerRequestVersion) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = true;
      });
    }
  }

  void _selectMarket(String market) {
    if (_selectedMarket == market) return;
    _marketSearchDebounce?.cancel();
    _marketSearchController.clear();
    setState(() {
      _screenerRequestVersion++;
      _refreshInFlight = false;
      _catalogPageRequested = false;
      _catalogLoading = false;
      _catalogError = false;
      _selectedMarket = market;
      _marketSearch = '';
      _marketLiveQuotes = const {};
      _screenerSnapshot = null;
      _screenerError = null;
    });
    if (market != 'CRYPTO') _loadSelectedMarket();
  }

  void _selectStockRegion(String region) {
    if (_stockRegion == region) return;
    _marketSearchDebounce?.cancel();
    _marketLiveQuotes = const {};
    setState(() {
      _stockRegion = region;
      _screenerSnapshot = null;
      _screenerError = null;
    });
    _loadSelectedMarket();
  }

  void _selectDerivGroup(String group) {
    if (_derivGroup == group) return;
    _marketSearchDebounce?.cancel();
    _marketLiveQuotes = const {};
    setState(() {
      _derivGroup = group;
      _screenerSnapshot = null;
    });
    _loadSelectedMarket();
  }

  void _searchMarket(String value) {
    final query = value.trim();
    if (_marketSearch == query) return;
    _marketSearchDebounce?.cancel();
    setState(() {
      _marketSearch = query;
      _screenerRequestVersion++;
      _refreshInFlight = false;
      _catalogPageRequested = false;
      _catalogLoading = false;
      _catalogError = false;
      _screenerSnapshot = null;
      _screenerLoading = true;
      _screenerError = null;
    });
    if (query.isEmpty) {
      _loadSelectedMarket();
    } else {
      _marketSearchDebounce = Timer(const Duration(milliseconds: 300), () {
        _marketSearchDebounce = null;
        _loadSelectedMarket();
      });
    }
  }

  Future<void> _toggleWatchlist(CryptoAsset asset) async {
    final wasSaved = _cubit.isWatchlisted(asset);
    await _cubit.toggleWatchlist(asset.symbol, segment: asset.segment);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            wasSaved
                ? '${asset.symbol} removed from watchlist.'
                : '${asset.symbol} added to watchlist.',
          ),
        ),
      );
  }

  void _openWatchlist(CryptoMarketState state) {
    final market = state.snapshot;
    final assetsBySymbol = <String, CryptoAsset>{};
    if (market != null) {
      for (final asset in <CryptoAsset>[
        ...market.assets,
        ...market.topAssets,
        ...market.bubbleAssets,
      ]) {
        assetsBySymbol[asset.marketKey] = asset;
      }
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: _cubit,
          child: CryptoWatchlistScreen(
            repository: _cryptoRepository,
            initialAssets: assetsBySymbol.values.toList(growable: false),
          ),
        ),
      ),
    );
  }

  void _openMovers(
    CryptoBubbleMode mode,
    CryptoMarketSnapshot market,
    String segment,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: _cubit,
          child: _CryptoMoversScreen(
            mode: mode,
            segment: market.moverSegment ?? segment,
            repository: _cryptoRepository,
            snapshotAssets: market.moverAssets,
          ),
        ),
      ),
    );
  }

  void _searchCoins(String value) {
    final query = value.trim();
    setState(() => _typedQuery = query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _cubit.search(value);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _search.clear();
    setState(() => _typedQuery = '');
    _cubit.search('');
  }

  void _openAssetChart(CryptoAsset asset) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          TradingViewChartScreen(symbol: asset.symbol, segment: asset.segment),
    ),
  );

  List<CryptoAsset> _matchingSuggestions(List<CryptoAsset> assets) {
    final normalized = _typedQuery.toUpperCase();
    if (normalized.isEmpty) return const [];
    final futuresOnly = normalized.endsWith('.P');
    final term = futuresOnly
        ? normalized.substring(0, normalized.length - 2)
        : normalized;
    if (term.isEmpty) return const [];
    return assets
        .where((asset) {
          if (futuresOnly && asset.segment != 'FUTURES') return false;
          final searchable =
              '${asset.symbol} ${asset.baseCurrency} ${asset.name}'
                  .toUpperCase();
          return searchable.contains(term);
        })
        .take(5)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Market Screener',
              style: TextStyle(
                fontSize: 17 * TradeXTypography.scale,
                fontWeight: TradeXTypography.black,
              ),
            ),
            Text(
              '${_marketLabel(_selectedMarket)} Market',
              style: const TextStyle(
                color: TradeXColors.secondaryText,
                fontSize: 10 * TradeXTypography.scale,
                fontWeight: TradeXTypography.bold,
              ),
            ),
          ],
        ),
        actions: [
          if (_selectedMarket == 'CRYPTO')
            BlocBuilder<CryptoMarketCubit, CryptoMarketState>(
              buildWhen: (previous, current) =>
                  previous.watchlistSymbols != current.watchlistSymbols,
              builder: (context, state) => IconButton(
                tooltip: 'Open watchlist',
                onPressed: () => _openWatchlist(state),
                icon: _WatchlistActionIcon(
                  count: state.watchlistSymbols.length,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Refresh live market',
            onPressed: _selectedMarket == 'CRYPTO'
                ? _reload
                : (_screenerLoading ? null : _reload),
            icon: _selectedMarket != 'CRYPTO' && _screenerLoading
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          _MarketTypeSelector(
            selected: _selectedMarket,
            onSelected: _selectMarket,
          ),
          if (_selectedMarket == 'DERIV')
            _MarketTypeSelector(
              derivGroups: true,
              selected: _derivGroup,
              onSelected: _selectDerivGroup,
            ),
          if (_selectedMarket == 'STOCKS')
            _StockRegionSelector(
              selected: _stockRegion,
              onSelected: _selectStockRegion,
            ),
          Expanded(
            child: _selectedMarket == 'CRYPTO'
                ? BlocConsumer<CryptoMarketCubit, CryptoMarketState>(
                    listenWhen: (previous, current) =>
                        previous.errorMessage != current.errorMessage &&
                        current.snapshot != null &&
                        current.errorMessage != null,
                    listener: (context, state) => ScaffoldMessenger.of(context)
                        .showSnackBar(
                          SnackBar(content: Text(state.errorMessage!)),
                        ),
                    builder: (context, state) {
                      if (state.loading && state.snapshot == null) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: TradeXColors.goldBright,
                          ),
                        );
                      }
                      final market = state.snapshot;
                      if (market == null) {
                        return _MarketError(onRetry: _reload);
                      }
                      final visible = market.assets;
                      final suggestions = _matchingSuggestions(visible);
                      return RefreshIndicator(
                        color: TradeXColors.goldBright,
                        onRefresh: _reload,
                        child: NotificationListener<ScrollUpdateNotification>(
                          onNotification: (notification) {
                            final footer = _cryptoPageFooter.currentContext
                                ?.findRenderObject();
                            final viewport = notification.context
                                ?.findRenderObject();
                            if (notification.depth == 0 &&
                                (notification.scrollDelta ?? 0) > 0 &&
                                market.pagination.hasMore &&
                                !state.refreshing &&
                                state.errorMessage == null &&
                                footer is RenderBox &&
                                viewport is RenderBox &&
                                footer.hasSize &&
                                viewport.hasSize &&
                                footer.localToGlobal(Offset.zero).dy <
                                    viewport
                                        .localToGlobal(
                                          Offset(0, viewport.size.height),
                                        )
                                        .dy) {
                              _cubit.nextPage();
                            }
                            return false;
                          },
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            slivers: [
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  14,
                                ),
                                sliver: SliverList.list(
                                  children: [
                                    _SnapshotGrid(
                                      summary: market.summary,
                                      onOpenMovers: (mode) =>
                                          _openMovers(mode, market, state.segment),
                                    ),
                                    const SizedBox(height: 24),
                                    _BubbleSectionHeader(
                                      onOpen: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => BlocProvider.value(
                                            value: _cubit,
                                            child: CryptoBubbleMapScreen(
                                              assets: market.bubbleAssets,
                                              repository: _cryptoRepository,
                                              segment: state.segment,
                                              liveTickerService:
                                                  _liveTickerSource,
                                              enableDirectStream: widget
                                                  .enableDirectBubbleStream,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    _BubblePanel(
                                      assets: market.bubbleAssets,
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => BlocProvider.value(
                                            value: _cubit,
                                            child: CryptoBubbleMapScreen(
                                              assets: market.bubbleAssets,
                                              repository: _cryptoRepository,
                                              segment: state.segment,
                                              liveTickerService:
                                                  _liveTickerSource,
                                              enableDirectStream: widget
                                                  .enableDirectBubbleStream,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  0,
                                ),
                                sliver: SliverList.list(
                                  children: [
                                    _MarketTradeIdeasSection(
                                      repository: _tradeIdeasRepository,
                                    ),
                                    const SizedBox(height: 24),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _LiveHeader(
                                            market: market,
                                            fromCache: state.fromCache,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        _CryptoSegmentSwitcher(
                                          segment: state.segment,
                                          onChanged: _cubit.selectSegment,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    TextField(
                                      controller: _search,
                                      onChanged: _searchCoins,
                                      decoration: InputDecoration(
                                        hintText: 'Search BTC, ETH, SOL...',
                                        hintStyle: TextStyle(
                                          color: context.palette.secondaryText,
                                          fontSize: 13 * TradeXTypography.scale,
                                        ),
                                        prefixIcon: Icon(
                                          Icons.search_rounded,
                                          color: context.palette.secondaryText,
                                          size: 20,
                                        ),
                                        suffixIcon: _typedQuery.isEmpty
                                            ? null
                                            : IconButton(
                                                tooltip: 'Clear coin search',
                                                onPressed: _clearSearch,
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                ),
                                              ),
                                        filled: true,
                                        fillColor: context.palette.surface,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 13,
                                            ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14 * TradeXRadii.scale,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14 * TradeXRadii.scale,
                                          ),
                                          borderSide: BorderSide(
                                            color: context.palette.border,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14 * TradeXRadii.scale,
                                          ),
                                          borderSide: BorderSide(
                                            color: TradeXColors.goldBright
                                                .withValues(alpha: .7),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_typedQuery.isNotEmpty) ...[
                                      const SizedBox(height: 7),
                                      _CryptoSearchSuggestions(
                                        query: _typedQuery,
                                        assets: suggestions,
                                        loading:
                                            state.refreshing ||
                                            state.search.trim() !=
                                                _typedQuery.trim(),
                                        onTap: _openAssetChart,
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    const _AllCryptoHeader(),
                                    if (state.search.trim().isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        state.search
                                                .trim()
                                                .toUpperCase()
                                                .endsWith('.P')
                                            ? 'Futures results (.P)'
                                            : 'Matching Spot and Futures markets',
                                        style: const TextStyle(
                                          color: TradeXColors.secondaryText,
                                          fontSize: 10 * TradeXTypography.scale,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    if (visible.isEmpty)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 30,
                                        ),
                                        child: Center(
                                          child: Text(
                                            'No matching coins found.',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                sliver: SliverList.builder(
                                  itemCount: visible.length,
                                  itemBuilder: (context, index) {
                                    final asset = visible[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: SizedBox(
                                        height: 74,
                                        child: _CoinRow(
                                          asset: asset,
                                          segment: asset.segment,
                                          isWatchlisted: _cubit.isWatchlisted(
                                            asset,
                                          ),
                                          onWatchlistToggle: () =>
                                              _toggleWatchlist(asset),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  key: _cryptoPageFooter,
                                  child: market.pagination.hasMore
                                      ? Center(
                                          child: state.refreshing
                                              ? const CircularProgressIndicator()
                                              : TextButton(
                                                  onPressed: _cubit.nextPage,
                                                  child: const Text(
                                                    'Load more coins',
                                                  ),
                                                ),
                                        )
                                      : null,
                                ),
                              ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 22),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : _MultiMarketScreenerBody(
                    key: ValueKey((_selectedMarket, _stockRegion, _derivGroup)),
                    searchController: _marketSearchController,
                    search: _marketSearch,
                    internationalStocks:
                        _selectedMarket == 'STOCKS' &&
                        _stockRegion == 'INTERNATIONAL',
                    onSearch: _searchMarket,
                    loadingMore: _catalogLoading,
                    loadMoreError: _catalogError,
                    onLoadMore: _loadNextCatalogPage,
                    market: _selectedMarket,
                    tradeIdeasRepository: _tradeIdeasRepository,
                    snapshot: _screenerSnapshot,
                    loading: _screenerLoading,
                    error: _screenerError,
                    onRefresh: _reload,
                  ),
          ),
        ],
      ),
    ),
  );
}
