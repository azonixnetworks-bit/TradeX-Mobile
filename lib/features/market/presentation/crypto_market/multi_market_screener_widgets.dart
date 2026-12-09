part of '../crypto_market_screen.dart';

const _screenerMarkets = <(String, String)>[
  ('CRYPTO', 'Crypto'),
  ('FOREX', 'Forex'),
  ('STOCKS', 'Stocks'),
  ('DERIV', 'Deriv'),
  ('COMMODITY', 'Commodity'),
  ('INDICES', 'Indices'),
];

const _derivGroups = <(String, String)>[
  ('', 'All'),
  ('BOOM', 'Boom'),
  ('CRASH', 'Crash'),
  ('JUMP', 'Jump'),
  ('RANGE BREAK', 'Range Break'),
  ('VOLATILITY', 'Volatility'),
];

String _marketLabel(String market) {
  for (final item in _screenerMarkets) {
    if (item.$1 == market) return item.$2;
  }
  return market;
}

class _MarketTypeSelector extends StatelessWidget {
  const _MarketTypeSelector({
    required this.selected,
    required this.onSelected,
    this.derivGroups = false,
  });

  final bool derivGroups;

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    color: context.palette.background,
    child: SingleChildScrollView(
      key: ValueKey(
        derivGroups
            ? 'market-screener-deriv-groups'
            : 'market-screener-categories',
      ),
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(16, derivGroups ? 0 : 10, 16, 8),
      child: Row(
        children: [
          for (final item in derivGroups ? _derivGroups : _screenerMarkets)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: ValueKey(
                  derivGroups
                      ? 'market-screener-deriv-${item.$2.toLowerCase()}'
                      : 'market-screener-${item.$1.toLowerCase()}',
                ),
                label: Text(item.$2),
                selected: selected == item.$1,
                showCheckmark: false,
                selectedColor: context.palette.gold,
                backgroundColor: context.palette.surfaceRaised,
                side: BorderSide(
                  color: selected == item.$1
                      ? context.palette.gold
                      : context.palette.borderStrong,
                ),
                labelStyle: TextStyle(
                  color: selected == item.$1
                      ? Colors.black
                      : context.palette.primaryText,
                  fontSize: TradeXTypography.caption,
                  fontWeight: TradeXTypography.extraBold,
                ),
                onSelected: (_) => onSelected(item.$1),
              ),
            ),
        ],
      ),
    ),
  );
}

class _StockRegionSelector extends StatelessWidget {
  const _StockRegionSelector({
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    const regions = <(String, String)>[
      ('SRI_LANKA', 'Sri Lanka (CSE)'),
      ('INDIA', 'India'),
      ('INTERNATIONAL', 'International'),
    ];
    return Container(
      color: context.palette.background,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          for (var index = 0; index < regions.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 40,
                child: OutlinedButton(
                  key: ValueKey(
                    'market-screener-stock-${regions[index].$1.toLowerCase()}',
                  ),
                  onPressed: () => onSelected(regions[index].$1),
                  style: context.selectionButton(
                    selected == regions[index].$1,
                    pill: true,
                  ),
                  child: Text(
                    regions[index].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5 * TradeXTypography.scale,
                      fontWeight: TradeXTypography.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MultiMarketScreenerBody extends StatelessWidget {
  const _MultiMarketScreenerBody({
    super.key,
    required this.market,
    required this.searchController,
    required this.internationalStocks,
    required this.search,
    required this.onSearch,
    required this.loadingMore,
    required this.loadMoreError,
    required this.onLoadMore,
    required this.snapshot,
    required this.tradeIdeasRepository,
    required this.loading,
    required this.error,
    required this.onRefresh,
  });

  final String market;
  final TextEditingController searchController;
  final bool internationalStocks;
  final String search;
  final ValueChanged<String> onSearch;
  final bool loadingMore;
  final bool loadMoreError;
  final VoidCallback onLoadMore;
  final MarketScreenerSnapshot? snapshot;
  final DashboardTradeIdeasRepository tradeIdeasRepository;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final quotes = snapshot?.quotes ?? const <MarketScreenerQuote>[];
    return RefreshIndicator(
      color: TradeXColors.goldBright,
      onRefresh: onRefresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          final movingTowardEnd = switch (notification) {
            ScrollUpdateNotification(:final scrollDelta) =>
              (scrollDelta ?? 0) > 0,
            OverscrollNotification(:final overscroll) => overscroll > 0,
            _ => false,
          };
          if (notification.depth == 0 &&
              movingTowardEnd &&
              notification.metrics.extentAfter < 240 &&
              snapshot?.hasMore == true &&
              !loadMoreError) {
            onLoadMore();
          }
          return false;
        },
        child: CustomScrollView(
          key: ValueKey('market-screener-list-${market.toLowerCase()}'),
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  _MarketTradeIdeasSection(
                    key: ValueKey(market),
                    market: market,
                    repository: tradeIdeasRepository,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    key: const ValueKey('market-screener-search'),
                    controller: searchController,
                    onChanged: onSearch,
                    textInputAction: TextInputAction.search,
                    maxLength: 30,
                    decoration: InputDecoration(
                      hintText: 'Search ${_marketLabel(market)} instruments',
                      counterText: '',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear instrument search',
                              onPressed: () {
                                searchController.clear();
                                onSearch('');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (snapshot != null && search.isEmpty) ...[
                    _ScreenerMarketHeader(
                      snapshot: snapshot!,
                      catalogOnly:
                          internationalStocks && snapshot!.liveQuotes.isEmpty,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    '${_marketLabel(market)} Instruments',
                    style: context.sectionHeading,
                  ),
                  const SizedBox(height: 12),
                  if (loading && snapshot == null)
                    const Center(child: CircularProgressIndicator())
                  else if (snapshot == null)
                    _MarketErrorState(
                      message:
                          error ??
                          '${_marketLabel(market)} data is unavailable.',
                      onRetry: onRefresh,
                    )
                  else if (quotes.isEmpty)
                    SizedBox(
                      height: 260,
                      child: Center(
                        child: Text(
                          search.isEmpty
                              ? 'No live instruments are available right now.'
                              : 'No matching instruments.',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: quotes.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ScreenerQuoteCard(
                    market: market,
                    quote: quotes[index],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: loadingMore
                    ? const Center(child: CircularProgressIndicator())
                    : loadMoreError
                    ? Center(
                        child: TextButton(
                          onPressed: onLoadMore,
                          child: const Text('Retry loading instruments'),
                        ),
                      )
                    : snapshot?.hasMore == true
                    ? Center(
                        child: TextButton(
                          onPressed: onLoadMore,
                          child: const Text('Load more instruments'),
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScreenerMarketHeader extends StatelessWidget {
  const _ScreenerMarketHeader({
    required this.snapshot,
    required this.catalogOnly,
  });

  final MarketScreenerSnapshot snapshot;
  final bool catalogOnly;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_marketLabel(snapshot.market)} · ${snapshot.timeframe}',
              style: TextStyle(
                color: context.palette.primaryText,
                fontSize: 18 * TradeXTypography.scale,
                fontWeight: TradeXTypography.black,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${snapshot.quotes.length} instruments',
              style: TextStyle(
                color: context.palette.secondaryText,
                fontSize: TradeXTypography.caption,
              ),
            ),
          ],
        ),
      ),
      if (catalogOnly)
        Text('Catalog', style: context.pageSubheading)
      else
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: context.palette.success.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(99 * TradeXRadii.scale),
            border: Border.all(
              color: context.palette.success.withValues(alpha: .45),
            ),
          ),
          child: Text(
            'LIVE · 15S',
            style: TextStyle(
              color: context.palette.success,
              fontSize: 9 * TradeXTypography.scale,
              fontWeight: TradeXTypography.black,
            ),
          ),
        ),
    ],
  );
}

class _ScreenerQuoteCard extends StatelessWidget {
  const _ScreenerQuoteCard({required this.market, required this.quote});

  final String market;

  final MarketScreenerQuote quote;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final positive = quote.changePercent >= 0;
    final movement = positive ? palette.success : palette.error;
    return Container(
      key: ValueKey('market-screener-quote-${quote.symbol}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceRaised,
        borderRadius: BorderRadius.circular(14 * TradeXRadii.scale),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          ScreenerInstrumentAvatar(
            market: market,
            symbol: quote.symbol,
            baseCurrency: quote.baseCurrency,
            quoteCurrency: quote.quoteCurrency,
            logoUrl: quote.logoUrl,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quote.symbol,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.primaryText,
                    fontSize: 15 * TradeXTypography.scale,
                    fontWeight: TradeXTypography.black,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (quote.name.isNotEmpty) quote.name,
                    if (quote.exchange.isNotEmpty) quote.exchange,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.secondaryText,
                    fontSize: 10 * TradeXTypography.scale,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _marketPrice(quote.price),
                style: TextStyle(
                  color: palette.primaryText,
                  fontSize: 13 * TradeXTypography.scale,
                  fontWeight: TradeXTypography.black,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                quote.hasChange
                    ? '${positive ? '+' : ''}${quote.changePercent.toStringAsFixed(2)}%'
                    : '—',
                style: TextStyle(
                  color: quote.hasChange ? movement : palette.secondaryText,
                  fontSize: TradeXTypography.caption,
                  fontWeight: TradeXTypography.black,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                quote.rsi > 0
                    ? '${quote.trend} · RSI ${quote.rsi.toStringAsFixed(1)}'
                    : quote.trend,
                style: TextStyle(
                  color: palette.secondaryText,
                  fontSize: 8.5 * TradeXTypography.scale,
                  fontWeight: TradeXTypography.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MarketErrorState extends StatelessWidget {
  const _MarketErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, color: context.palette.goldText),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

String _marketPrice(double value) {
  if (value == 0) return '—';
  if (value.abs() >= 1000) return value.toStringAsFixed(2);
  if (value.abs() >= 1) return value.toStringAsFixed(4);
  return value.toStringAsFixed(6);
}
