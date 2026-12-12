part of '../crypto_market_screen.dart';

class _CryptoMoversScreen extends StatefulWidget {
  const _CryptoMoversScreen({
    required this.mode,
    required this.segment,
    required this.repository,
    required this.snapshotAssets,
  });

  final CryptoBubbleMode mode;
  final String segment;
  final CryptoMarketRepositoryContract repository;
  final List<CryptoAsset>? snapshotAssets;

  @override
  State<_CryptoMoversScreen> createState() => _CryptoMoversScreenState();
}

class _CryptoMoversScreenState extends State<_CryptoMoversScreen> {
  late Future<List<CryptoAsset>> _request;

  bool get _gainers => widget.mode == CryptoBubbleMode.gainers;
  String get _title => _gainers ? 'Gainers' : 'Losers';

  @override
  void initState() {
    super.initState();
    _request = _loadInstruments();
  }

  Future<List<CryptoAsset>> _loadInstruments() async {
    final instruments =
        widget.snapshotAssets ??
        await widget.repository.loadMoverInstruments(
          segment: widget.segment,
          mode: widget.mode,
        );
    final byMarket = {
      for (final asset in instruments)
        if (asset.symbol.isNotEmpty &&
            (_gainers ? asset.changePercent > 0 : asset.changePercent < 0))
          cryptoMarketKey(asset.symbol, widget.segment): asset.withSegment(
            widget.segment,
          ),
    };
    return byMarket.values.toList()..sort((left, right) {
      final change = _gainers
          ? right.changePercent.compareTo(left.changePercent)
          : left.changePercent.compareTo(right.changePercent);
      return change != 0 ? change : left.symbol.compareTo(right.symbol);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.palette.background,
    appBar: AppBar(title: Text('24h $_title')),
    body: SafeArea(
      child: FutureBuilder<List<CryptoAsset>>(
        future: _request,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MarketError(
              onRetry: () => setState(() => _request = _loadInstruments()),
            );
          }
          final assets = snapshot.requireData;
          if (assets.isEmpty) {
            return Center(
              child: Text(
                'No ${_title.toLowerCase()} in ${_segmentLabel(widget.segment)}.',
                style: context.pageSubheading,
              ),
            );
          }
          return BlocBuilder<CryptoMarketCubit, CryptoMarketState>(
            buildWhen: (previous, current) =>
                previous.watchlistSymbols != current.watchlistSymbols,
            builder: (context, state) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: assets.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Text(
                    '${_segmentLabel(widget.segment)} · ${assets.length} instruments',
                    style: context.pageSubheading,
                  );
                }
                final asset = assets[index - 1];
                return _CoinRow(
                  asset: asset,
                  segment: widget.segment,
                  isWatchlisted: state.watchlistSymbols.contains(
                    asset.marketKey,
                  ),
                  onWatchlistToggle: () => context
                      .read<CryptoMarketCubit>()
                      .toggleWatchlist(asset.symbol, segment: widget.segment),
                );
              },
            ),
          );
        },
      ),
    ),
  );
}
