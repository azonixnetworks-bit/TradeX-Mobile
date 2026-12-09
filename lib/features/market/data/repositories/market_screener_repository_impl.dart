import '../../../../core/config/tradex_api_config.dart';
import '../../../../core/network/tradex_api_client.dart';
import '../../domain/entities/market_screener_entities.dart';
import '../../domain/repositories/market_screener_repository.dart';

final class MarketScreenerRepository
    implements MarketScreenerRepositoryContract {
  const MarketScreenerRepository(this._apiClient);

  final TradeXApiClient _apiClient;

  @override
  Future<MarketScreenerSnapshot> load({
    required String market,
    String stockRegion = '',
    String derivGroup = '',
    int? catalogPage,
    String search = '',
  }) async {
    final normalizedMarket = market.trim().toUpperCase();
    final normalizedRegion = stockRegion.trim().toUpperCase();
    final timeframe =
        normalizedMarket == 'STOCKS' && normalizedRegion == 'INDIA'
        ? 'D1'
        : 'H1';
    final regionQuery =
        normalizedMarket == 'STOCKS' && normalizedRegion.isNotEmpty
        ? '&region=${Uri.encodeQueryComponent(normalizedRegion)}'
        : '';
    if (catalogPage != null || derivGroup.isNotEmpty || search.isNotEmpty) {
      return _loadCatalog(
        market: normalizedMarket,
        timeframe: timeframe,
        regionQuery: regionQuery,
        group: derivGroup,
        search: search,
        page: catalogPage ?? 1,
      );
    }
    final response = await _apiClient.getJson(
      '/api/v1/screener/results?market=${Uri.encodeQueryComponent(normalizedMarket)}'
      '&timeframe=$timeframe&sort=change_percent&order=desc$regionQuery',
    );
    final data = _map(response['data']);
    final quotes = _maps(data['results'])
        .map(MarketScreenerQuote.fromJson)
        .where((quote) => quote.symbol.isNotEmpty)
        .toList(growable: false);
    return MarketScreenerSnapshot(
      market: data['market']?.toString().toUpperCase() ?? normalizedMarket,
      timeframe: data['timeframe']?.toString().toUpperCase() ?? timeframe,
      generatedAt: DateTime.tryParse(
        data['generated_at_utc']?.toString() ?? '',
      ),
      quotes: quotes.take(10).toList(growable: false),
      hasMore: true,
      liveQuotes: {for (final quote in quotes) quote.symbol: quote},
    );
  }

  Future<MarketScreenerSnapshot> _loadCatalog({
    required String market,
    required String timeframe,
    required String regionQuery,
    required String group,
    required int page,
    required String search,
  }) async {
    final query = Uri.encodeQueryComponent(search.isEmpty ? group : search);
    final base = TradeXApiConfig.baseUrl;
    final host =
        (market == 'DERIV' ||
                market == 'FOREX' ||
                (market == 'STOCKS' &&
                    regionQuery == '&region=INTERNATIONAL')) &&
            Uri.parse(base).host == TradeXApiConfig.productionHost
        ? base
        : '';
    var nextPage = page;
    bool hasMore;
    List<MarketScreenerQuote> quotes;
    do {
      final response = await _apiClient.getJson(
        '$host/api/v1/screener/symbols?market=${Uri.encodeQueryComponent(market)}'
        '$regionQuery&page=$nextPage&per_page=10&search=$query',
      );
      final data = _map(response['data']);
      quotes = _maps(data['symbols'])
          .map(MarketScreenerQuote.fromJson)
          .where(
            (quote) =>
                quote.symbol.isNotEmpty &&
                (group.isEmpty ||
                    search.isEmpty ||
                    _inDerivGroup(quote, group)),
          )
          .toList(growable: false);
      hasMore = _map(data['pagination'])['has_more'] == true;
      nextPage++;
    } while (quotes.isEmpty && hasMore);

    return MarketScreenerSnapshot(
      market: market,
      timeframe: timeframe,
      generatedAt: null,
      quotes: quotes,
      hasMore: hasMore,
      nextCatalogPage: nextPage,
    );
  }

  bool _inDerivGroup(MarketScreenerQuote quote, String group) {
    final symbol = quote.symbol;
    return quote.name.toUpperCase().startsWith(group) ||
        symbol.startsWith(group) ||
        switch (group) {
          'JUMP' => RegExp(r'^JD[0-9]').hasMatch(symbol),
          'RANGE BREAK' =>
            symbol.startsWith('RDBULL') || symbol.startsWith('RDBEAR'),
          'VOLATILITY' => symbol.startsWith('R_') || symbol.startsWith('1HZ'),
          _ => false,
        };
  }

  Map<String, dynamic> _map(Object? value) => value is Map
      ? value.map((key, value) => MapEntry(key.toString(), value))
      : <String, dynamic>{};

  List<Map<String, dynamic>> _maps(Object? value) => value is List
      ? value.map(_map).toList(growable: false)
      : const <Map<String, dynamic>>[];
}
