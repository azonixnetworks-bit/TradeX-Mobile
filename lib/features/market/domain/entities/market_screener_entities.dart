class MarketScreenerSnapshot {
  const MarketScreenerSnapshot({
    required this.market,
    required this.timeframe,
    required this.generatedAt,
    required this.quotes,
    this.hasMore = false,
    this.nextCatalogPage = 1,
    this.liveQuotes = const {},
  });

  final String market;
  final String timeframe;
  final DateTime? generatedAt;
  final List<MarketScreenerQuote> quotes;
  final bool hasMore;
  final int nextCatalogPage;
  final Map<String, MarketScreenerQuote> liveQuotes;
}

class MarketScreenerQuote {
  const MarketScreenerQuote({
    required this.symbol,
    required this.name,
    required this.price,
    required this.changePercent,
    required this.trend,
    required this.rsi,
    required this.region,
    required this.exchange,
    this.hasChange = true,
  });

  factory MarketScreenerQuote.fromJson(Map<String, dynamic> json) =>
      MarketScreenerQuote(
        symbol: json['symbol']?.toString().trim().toUpperCase() ?? '',
        name: json['name']?.toString().trim() ?? '',
        price: _number(json['close'] ?? json['price']),
        changePercent: _number(json['change_percent']),
        trend: json['trend']?.toString().trim().toUpperCase() ?? '',
        hasChange:
            double.tryParse(json['change_percent']?.toString() ?? '') != null,
        rsi: _number(json['rsi']),
        region: json['region']?.toString().trim().toUpperCase() ?? '',
        exchange: json['exchange']?.toString().trim().toUpperCase() ?? '',
      );

  final String symbol;
  final String name;
  final double price;
  final double changePercent;
  final bool hasChange;
  final String trend;
  final double rsi;
  final String region;
  final String exchange;
}

double _number(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
