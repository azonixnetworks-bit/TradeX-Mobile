part of '../home_dashboard_screen.dart';

typedef _ScreenerMarketKey = (String, String);
typedef _ScreenerSearchKey = (_ScreenerMarketKey, String);

typedef _ScreenerQuotes = ({
  List<_HomeScreenerQuote> rows,
  DateTime? updatedAt,
  DateTime? fetchedAt,
  bool failed,
});

typedef _ScreenerCatalog = ({
  Map<String, _HomeScreenerQuote> rows,
  int page,
  String segment,
  bool hasMore,
  bool failed,
});

class _HomeScreenerCache {
  const _HomeScreenerCache({this.quotes = const {}, this.catalogs = const {}});

  final Map<_ScreenerMarketKey, _ScreenerQuotes> quotes;
  final Map<_ScreenerSearchKey, _ScreenerCatalog> catalogs;
}

class _HomeScreenerCubit extends Cubit<_HomeScreenerCache> {
  _HomeScreenerCubit(this._api) : super(const _HomeScreenerCache());

  static const refreshInterval = Duration(seconds: 5);
  final ApiGateway _api;
  final _loadingQuotes = <_ScreenerMarketKey>{};
  final _loadingCatalogs = <_ScreenerSearchKey>{};

  Future<void> refreshQuotes(
    _ScreenerMarketKey key, {
    bool force = false,
  }) async {
    final previous = state.quotes[key];
    final fetchedAt = previous?.fetchedAt;
    if (!force &&
        fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < refreshInterval) {
      return;
    }
    if (!_loadingQuotes.add(key)) return;
    final (market, region) = key;
    final regionQuery = region.isEmpty ? '' : '&region=$region';
    final timeframe = region.isEmpty || region == 'INTERNATIONAL' ? 'H1' : 'D1';
    try {
      final response = await _api.getJson(
        '/api/v1/screener/results?market=$market'
        '&timeframe=$timeframe$regionQuery&sort=change_percent&order=desc',
      );
      final data = _screenerMap(response['data']);
      _storeQuotes(key, (
        rows: List.unmodifiable(
          _screenerRows(data['results'])
              .map(_HomeScreenerQuote.fromJson)
              .where((quote) => quote.symbol.isNotEmpty),
        ),
        updatedAt: DateTime.tryParse(data['generated_at_utc']?.toString() ?? '')
            ?.toLocal(),
        fetchedAt: DateTime.now(),
        failed: false,
      ));
    } catch (_) {
      _storeQuotes(key, (
        rows: previous?.rows ?? const [],
        updatedAt: previous?.updatedAt,
        fetchedAt: previous?.fetchedAt,
        failed: true,
      ));
    } finally {
      _loadingQuotes.remove(key);
    }
  }

  void _storeQuotes(_ScreenerMarketKey key, _ScreenerQuotes quotes) {
    if (isClosed) return;
    emit(
      _HomeScreenerCache(
        quotes: Map.unmodifiable({...state.quotes, key: quotes}),
        catalogs: state.catalogs,
      ),
    );
  }

  Future<void> loadCatalog(
    _ScreenerMarketKey marketKey,
    String search, {
    bool nextPage = false,
  }) async {
    final key = (marketKey, search);
    final cached = state.catalogs[key];
    if (cached != null && (!cached.hasMore || (!nextPage && !cached.failed))) {
      return;
    }
    if (!_loadingCatalogs.add(key)) return;
    final (market, region) = marketKey;
    final regionQuery = region.isEmpty || market == 'CRYPTO'
        ? ''
        : '&region=$region';
    var page = cached?.page ?? 1;
    var segment = cached?.segment ?? (region == 'FUTURES' ? 'FUTURES' : 'SPOT');
    final rows = {...?cached?.rows};

    try {
      while (!isClosed) {
        final segmentQuery = market == 'CRYPTO' ? '&segment=$segment' : '';
        final path =
            '/api/v1/screener/symbols?market=$market$regionQuery$segmentQuery'
            '&page=$page&per_page=10&search=${Uri.encodeQueryComponent(search)}';
        final base = TradeXApiConfig.baseUrl;
        final response = await _api.getJson(
          (market == 'DERIV' ||
                      market == 'FOREX' ||
                      (market == 'STOCKS' && region == 'INTERNATIONAL')) &&
                  Uri.parse(base).host == TradeXApiConfig.productionHost
              ? '$base$path'
              : path,
        );
        final data = _screenerMap(response['data']);
        for (final json in _screenerRows(data['symbols'])) {
          final quote = _HomeScreenerQuote.fromJson({
            ...json,
            if (market == 'CRYPTO') 'segment': segment,
          });
          if (quote.symbol.isNotEmpty) rows[quote.identity] = quote;
        }

        final hasMorePages =
            _screenerMap(data['pagination'])['has_more'] == true;
        final startFutures =
            !hasMorePages &&
            market == 'CRYPTO' &&
            region.isEmpty &&
            segment == 'SPOT';
        if (hasMorePages) page++;
        if (startFutures) {
          segment = 'FUTURES';
          page = 1;
        }
        _storeCatalog(key, (
          rows: Map.unmodifiable(rows),
          page: page,
          segment: segment,
          hasMore: hasMorePages || startFutures,
          failed: false,
        ));
        if (!startFutures || (rows.isNotEmpty && search.isEmpty)) break;
      }
    } catch (_) {
      _storeCatalog(key, (
        rows: Map.unmodifiable(rows),
        page: page,
        segment: segment,
        hasMore: true,
        failed: true,
      ));
    } finally {
      _loadingCatalogs.remove(key);
    }
  }

  void _storeCatalog(_ScreenerSearchKey key, _ScreenerCatalog catalog) {
    if (isClosed) return;
    emit(
      _HomeScreenerCache(
        quotes: state.quotes,
        catalogs: Map.unmodifiable({...state.catalogs, key: catalog}),
      ),
    );
  }
}
