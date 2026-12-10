import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/tradex_colors.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../../../core/serialization/structured_text_codec.dart';

class TradingViewChartScreen extends StatefulWidget {
  const TradingViewChartScreen({
    super.key,
    required this.symbol,
    required this.segment,
  }) : qualifiedSymbol = null,
       interval = '60',
       useInstrumentTheme = false;

  const TradingViewChartScreen.qualified({
    super.key,
    required this.qualifiedSymbol,
    required this.interval,
    this.useInstrumentTheme = false,
  }) : symbol = '',
       segment = '';

  final String symbol;
  final String segment;
  final String? qualifiedSymbol;
  final String interval;
  final bool useInstrumentTheme;

  @override
  State<TradingViewChartScreen> createState() => _TradingViewChartScreenState();
}

class _TradingViewChartScreenState extends State<TradingViewChartScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qualifiedSymbol =
        widget.qualifiedSymbol ??
        tradingViewTicker(widget.symbol, widget.segment);
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 8, 6),
              child: Row(
                children: [
                  Image.asset(
                    'assets/branding/trade_x_final_logo.png',
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Full Chart',
                          style: TextStyle(fontWeight: TradeXTypography.black),
                        ),
                        Text(
                          qualifiedSymbol,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.secondaryText,
                            fontSize: TradeXTypography.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.goldSoft,
                      borderRadius: BorderRadius.circular(
                        99 * TradeXRadii.scale,
                      ),
                    ),
                    child: Text(
                      widget.interval,
                      style: TextStyle(
                        color: context.palette.goldText,
                        fontSize: TradeXTypography.caption,
                        fontWeight: TradeXTypography.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'Close chart',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18 * TradeXRadii.scale),
                ),
                child: TradingViewChartView(
                  qualifiedSymbol: qualifiedSymbol,
                  interval: widget.interval,
                  useInstrumentTheme: widget.useInstrumentTheme,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TradingViewChartView extends StatefulWidget {
  const TradingViewChartView({
    super.key,
    required this.qualifiedSymbol,
    required this.interval,
    this.useInstrumentTheme = false,
  });

  final String qualifiedSymbol;
  final String interval;
  final bool useInstrumentTheme;

  @override
  State<TradingViewChartView> createState() => _TradingViewChartViewState();
}

class _TradingViewChartViewState extends State<TradingViewChartView>
    with AutomaticKeepAliveClientMixin {
  late final WebViewController _controller;
  var _loading = true;
  String? _error;
  Brightness? _brightness;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(TradeXColors.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final trusted =
                uri != null &&
                (uri.scheme == 'about' ||
                    (uri.scheme == 'https' &&
                        uri.host.toLowerCase().endsWith('tradingview.com')));
            return trusted
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == false || !mounted) return;
            setState(() {
              _loading = false;
              _error = 'Live chart could not be loaded.';
            });
          },
        ),
      );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = widget.useInstrumentTheme
        ? Theme.of(context).brightness
        : Brightness.dark;
    if (_brightness == brightness) return;
    _brightness = brightness;
    _load();
  }

  @override
  void didUpdateWidget(covariant TradingViewChartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qualifiedSymbol != widget.qualifiedSymbol ||
        oldWidget.interval != widget.interval) {
      _load();
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    await _controller.loadHtmlString(
      buildTradingViewChartHtml(
        widget.qualifiedSymbol,
        interval: widget.interval,
        instrumentBrightness: widget.useInstrumentTheme ? _brightness : null,
      ),
      baseUrl: 'https://www.tradingview.com',
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (_loading)
          const ColoredBox(
            color: TradeXColors.background,
            child: Center(
              child: CircularProgressIndicator(color: TradeXColors.goldBright),
            ),
          ),
        if (_error != null)
          ColoredBox(
            color: TradeXColors.background,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    color: TradeXColors.secondaryText,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(color: TradeXColors.secondaryText),
                  ),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String buildTradingViewChartHtml(
  String qualifiedSymbol, {
  required String interval,
  Brightness? instrumentBrightness,
}) {
  final light = instrumentBrightness == Brightness.light;
  final background = light ? '#FFFFFF' : '#050706';
  final configuration = encodeStructuredText({
    'autosize': true,
    'symbol': qualifiedSymbol,
    'interval': interval,
    'timezone': 'Etc/UTC',
    'theme': light ? 'light' : 'dark',
    'style': '1',
    'locale': 'en',
    'backgroundColor': background,
    'gridColor': light ? 'rgba(0, 0, 0, 0.08)' : 'rgba(255, 255, 255, 0.04)',
    if (instrumentBrightness != null)
      'overrides': {
        'scalesProperties.textColor': light ? '#000000' : '#FFFFFF',
        'mainSeriesProperties.candleStyle.upColor': '#2563EB',
        'mainSeriesProperties.candleStyle.downColor': '#DC2626',
        'mainSeriesProperties.candleStyle.borderUpColor': '#2563EB',
        'mainSeriesProperties.candleStyle.borderDownColor': '#DC2626',
        'mainSeriesProperties.candleStyle.wickUpColor': '#2563EB',
        'mainSeriesProperties.candleStyle.wickDownColor': '#DC2626',
      },
    'hide_top_toolbar': false,
    'hide_side_toolbar': false,
    'hide_legend': false,
    'hide_volume': true,
    'allow_symbol_change': false,
    'save_image': true,
    'withdateranges': true,
  });
  return '''
<!doctype html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>html,body,.tradingview-widget-container,.tradingview-widget-container__widget{width:100%;height:100%;margin:0;background:$background;overflow:hidden}.tradingview-widget-copyright{display:none}</style>
</head><body><div class="tradingview-widget-container"><div class="tradingview-widget-container__widget"></div>
<script type="text/javascript" src="https://s3.tradingview.com/external-embedding/embed-widget-advanced-chart.js" async>$configuration</script>
</div></body></html>''';
}

String tradingViewTicker(String symbol, String segment) {
  final clean = symbol.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
  return segment == 'FUTURES' ? 'BINANCE:$clean.P' : 'BINANCE:$clean';
}
