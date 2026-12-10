part of '../home_dashboard_screen.dart';

typedef _InstrumentResult = (_ScreenerMarketKey, _HomeScreenerQuote);

class _InstrumentSearchEntry {
  _InstrumentSearchEntry(this.result, [Iterable<String> aliases = const []])
    : symbol = _instrumentKey(result.$2.symbol),
      name = _instrumentKey(result.$2.name),
      terms = {
        ...aliases.map(_instrumentKey),
        ..._instrumentNameTerms(result.$2.name),
        if (result.$2.baseCurrency.isNotEmpty)
          _instrumentKey(result.$2.baseCurrency),
      }..remove('');

  final _InstrumentResult result;
  final String symbol;
  final String name;
  final Set<String> terms;

  int? rank(String query, {bool allowTypos = false}) {
    if (symbol == query) return 0;
    if (name == query || terms.contains(query)) return 1;
    if (symbol.startsWith(query)) return 2;
    if (name.startsWith(query) || terms.any((term) => term.startsWith(query))) {
      return 3;
    }
    if (name.contains(query) || symbol.contains(query)) return 4;
    if (!allowTypos || query.length < 4) return null;
    final limit = query.length >= 8 ? 2 : 1;
    for (final term in {symbol, name, ...terms}) {
      if (_matchesInstrumentTypo(query, term, limit)) return 5;
    }
    return null;
  }
}

Iterable<String> _instrumentNameTerms(String name) sync* {
  final words = name
      .toUpperCase()
      .split(RegExp(r'[^A-Z0-9]+'))
      .where(
        (word) =>
            word.isNotEmpty &&
            !{
              'PLC',
              'LTD',
              'LIMITED',
              'INC',
              'CORP',
              'CORPORATION',
            }.contains(word),
      )
      .toList();
  yield* words;
  if (words.length > 1) {
    yield words.join();
    yield words.map((word) => word[0]).join();
  }
}

bool _matchesInstrumentTypo(String query, String term, int limit) {
  if (term.length < query.length - limit) return false;
  final length = math.min(term.length, query.length + limit);
  var previous = List<int>.generate(length + 1, (i) => i);
  var previousPrevious = previous;
  for (var i = 1; i <= query.length; i++) {
    final row = List<int>.filled(length + 1, 0)..[0] = i;
    for (var j = 1; j <= length; j++) {
      final cost = query[i - 1] == term[j - 1] ? 0 : 1;
      row[j] = math.min(
        math.min(previous[j] + 1, row[j - 1] + 1),
        previous[j - 1] + cost,
      );
      if (i > 1 &&
          j > 1 &&
          query[i - 1] == term[j - 2] &&
          query[i - 2] == term[j - 1]) {
        row[j] = math.min(row[j], previousPrevious[j - 2] + 1);
      }
    }
    previousPrevious = previous;
    previous = row;
  }
  return previous
      .skip(query.length - limit)
      .any((distance) => distance <= limit);
}

Future<List<_InstrumentSearchEntry>> _loadEquitySearchEntries() async {
  final payload = await rootBundle.load(
    'assets/market_assets/equity_listings.json',
  );
  final listings =
      (jsonDecode(
            utf8.decode(
              payload.buffer.asUint8List(
                payload.offsetInBytes,
                payload.lengthInBytes,
              ),
            ),
          ) as Map<String, dynamic>)['listings']
          as List;
  return [
    for (final row in listings.cast<List>())
      _InstrumentSearchEntry((
        ('STOCKS', row[0] == 'CSE' ? 'SRI_LANKA' : 'INDIA'),
        _referenceInstrument(
          exchange: row[0] as String,
          symbol: row[1] as String,
          name: row[1] == 'PKME.N0000'
              ? 'PickMe (${row[2]})'
              : row[2] as String,
          currency: row[0] == 'CSE' ? 'LKR' : 'INR',
        ),
      ), (row[3] as List).cast<String>()),
  ];
}

String _instrumentResultKey(_InstrumentResult result) {
  final (market, quote) = result;
  final exchange = market == ('STOCKS', 'INDIA') ? quote.exchange : '';
  return '${market.$1}:${market.$2}:$exchange:${quote.identity}';
}
