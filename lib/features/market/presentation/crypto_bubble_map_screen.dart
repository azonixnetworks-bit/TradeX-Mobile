import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/tradex_colors.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../domain/entities/crypto_market_entities.dart';
import '../domain/repositories/crypto_market_repository.dart';
import 'crypto_bubble_field.dart';
import 'crypto_market_cubit.dart';
import 'trading_view_chart_screen.dart';

class CryptoBubbleMapScreen extends StatefulWidget {
  const CryptoBubbleMapScreen({
    super.key,
    required this.assets,
    required this.repository,
    this.segment = 'SPOT',
    this.liveTickerService,
    this.enableDirectStream = true,
  });

  final List<CryptoAsset> assets;
  final CryptoMarketRepositoryContract repository;
  final String segment;
  final BinanceLiveTickerSource? liveTickerService;
  final bool enableDirectStream;

  @override
  State<CryptoBubbleMapScreen> createState() => _CryptoBubbleMapScreenState();
}

class _CryptoBubbleMapScreenState extends State<CryptoBubbleMapScreen>
    with WidgetsBindingObserver {
  late final CryptoBubbleMapCubit _cubit;
  Timer? _refreshTimer;
  var _appIsActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cubit = CryptoBubbleMapCubit(
      widget.repository,
      segment: widget.segment,
      initialGainers: widget.assets,
      liveTickerService: widget.liveTickerService,
    );
    _cubit.initialize();
    if (widget.enableDirectStream) {
      unawaited(_cubit.setLivePricesEnabled(true));
    }
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _appIsActive) _cubit.refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsActive = state == AppLifecycleState.resumed;
    if (widget.enableDirectStream) {
      unawaited(_cubit.setLivePricesEnabled(_appIsActive));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Crypto Bubble Map',
              style: TextStyle(
                fontSize: 18 * TradeXTypography.scale,
                fontWeight: TradeXTypography.black,
              ),
            ),
            Text(
              'Live Crypto Map',
              style: TextStyle(
                color: TradeXColors.secondaryText,
                fontSize: 10 * TradeXTypography.scale,
                fontWeight: TradeXTypography.bold,
              ),
            ),
          ],
        ),
      ),
      body: BlocConsumer<CryptoBubbleMapCubit, CryptoBubbleMapState>(
        listenWhen: (previous, current) =>
            previous.errorMessage != current.errorMessage &&
            current.errorMessage != null &&
            current.assets.isNotEmpty,
        listener: (context, state) =>
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.errorMessage!))),
        builder: (context, state) {
          final gainers = state.mode == CryptoBubbleMode.gainers;
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    'CRYPTO · BINANCE · 24H',
                    style: TextStyle(
                      color: TradeXColors.goldBright,
                      fontSize: TradeXTypography.caption,
                      fontWeight: TradeXTypography.black,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<CryptoBubbleMode>(
                      key: const ValueKey('bubble-map-mode-selector'),
                      segments: const [
                        ButtonSegment(
                          value: CryptoBubbleMode.gainers,
                          icon: Icon(Icons.trending_up_rounded),
                          label: Text('Gainers'),
                        ),
                        ButtonSegment(
                          value: CryptoBubbleMode.losers,
                          icon: Icon(Icons.trending_down_rounded),
                          label: Text('Losers'),
                        ),
                      ],
                      selected: {state.mode},
                      onSelectionChanged: (selection) =>
                          _cubit.selectMode(selection.first),
                      showSelectedIcon: false,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          gainers ? 'Live Gainers Map' : 'Live Losers Map',
                          style: const TextStyle(
                            fontSize: 24 * TradeXTypography.scale,
                            fontWeight: TradeXTypography.black,
                          ),
                        ),
                      ),
                      if (state.refreshing)
                        const Padding(
                          padding: EdgeInsets.only(right: 9),
                          child: SizedBox.square(
                            dimension: 15,
                            child: CircularProgressIndicator(strokeWidth: 1.7),
                          ),
                        ),
                      _LegendDot(
                        color: gainers
                            ? TradeXColorTones.teal510Variant1
                            : TradeXColorTones.red340Variant1,
                        label: gainers ? 'Gain' : 'Loss',
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Text(
                    'Continuous live movement · refreshes every 15s · tap for chart',
                    style: TextStyle(
                      color: TradeXColors.secondaryText,
                      fontSize: TradeXTypography.bodySmall,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: _BubbleMapCanvas(state: state),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _BubbleMapCanvas extends StatelessWidget {
  const _BubbleMapCanvas({required this.state});

  final CryptoBubbleMapState state;

  @override
  Widget build(BuildContext context) {
    if (state.loading && state.assets.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: TradeXColors.goldBright),
      );
    }
    if (state.assets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Bubble data is unavailable.'),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: context.read<CryptoBubbleMapCubit>().refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaSize = MediaQuery.sizeOf(context);
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : mediaSize.width;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : mediaSize.height;
        final assetCount = math.max(1, state.assets.length);
        final averageRadius =
            math.sqrt((width * height) / (assetCount * math.pi)) * .55;
        final minRadius = (averageRadius * .62).clamp(12.0, 24.0).toDouble();
        final maxRadius = (averageRadius * 1.35)
            .clamp(minRadius + 6, 50.0)
            .toDouble();
        final fieldPadding = (averageRadius * .3).clamp(6.0, 16.0).toDouble();
        return ClipRRect(
          borderRadius: BorderRadius.circular(22 * TradeXRadii.scale),
          child: Container(
            decoration: BoxDecoration(
              color: context.palette.surface,
              border: Border.all(color: context.palette.border),
            ),
            child: SizedBox(
              width: width,
              height: height,
              child: CryptoBubbleField(
                assets: state.assets,
                minRadius: minRadius,
                maxRadius: maxRadius,
                padding: fieldPadding,
                speed: 9,
                onBubbleTap: (asset) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TradingViewChartScreen(
                      symbol: asset.symbol,
                      segment: asset.segment,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(
          color: TradeXColors.secondaryText,
          fontSize: 10 * TradeXTypography.scale,
        ),
      ),
    ],
  );
}
