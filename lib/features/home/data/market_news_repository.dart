import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/tradex_api_client.dart';
import '../domain/market_news_repository.dart';

class MarketNewsRepository implements MarketNewsRepositoryContract {
  const MarketNewsRepository(this._apiClient);

  static const _dailyCacheKey = 'tradex.economic_news.calendar.v5';
  static const _cacheFreshFor = Duration(minutes: 5);
  static final Map<String, Future<List<MarketNewsItem>>> _inFlightByDay = {};

  final TradeXApiClient _apiClient;

  @override
  Future<List<MarketNewsItem>> latest({
    int limit = 4,
    bool forceRefresh = false,
  }) async {
    var events = await today(forceRefresh: forceRefresh);
    if (events.isEmpty) {
      // The upstream weekly calendar can legitimately have no future releases
      // during weekends. Keep the Home dashboard useful by showing the most
      // recent published server events, while `today()` remains future-only
      // for No Trade Zone evaluation.
      events = await pastSevenDays(forceRefresh: false);
    }
    return events.take(limit).toList(growable: false);
  }

  @override
  Future<List<MarketNewsItem>> today({
    DateTime? now,
    bool forceRefresh = false,
  }) async {
    final localNow = now ?? DateTime.now();
    final day = _dayKey(localNow);
    final preferences = await SharedPreferences.getInstance();
    final cached = _readCache(preferences.getString(_dailyCacheKey));
    if (!forceRefresh &&
        cached?.day == day &&
        cached!.events.isNotEmpty &&
        DateTime.now().toUtc().difference(cached.savedAt) < _cacheFreshFor) {
      return _parseUpcomingEvents(cached.events, localNow, cached.savedAt);
    }

    final requestKey = forceRefresh ? '$day:refresh' : day;
    final existing = _inFlightByDay[requestKey];
    if (existing != null) return existing;

    final request = _fetchAndCache(
      preferences: preferences,
      day: day,
      localNow: localNow,
      stale: cached,
    );
    _inFlightByDay[requestKey] = request;
    try {
      return await request;
    } finally {
      if (identical(_inFlightByDay[requestKey], request)) {
        _inFlightByDay.remove(requestKey);
      }
    }
  }

  @override
  Future<List<MarketNewsItem>> pastSevenDays({
    DateTime? now,
    bool forceRefresh = false,
  }) async {
    final localNow = now ?? DateTime.now();
    await today(now: localNow, forceRefresh: forceRefresh);
    final preferences = await SharedPreferences.getInstance();
    final cached = _readCache(preferences.getString(_dailyCacheKey));
    if (cached == null) return const [];
    return _parsePastEvents(cached.events, localNow, cached.savedAt);
  }

  Future<List<MarketNewsItem>> _fetchAndCache({
    required SharedPreferences preferences,
    required String day,
    required DateTime localNow,
    required _MarketNewsCache? stale,
  }) async {
    final from = Uri.encodeQueryComponent(
      localNow.subtract(const Duration(days: 7)).toUtc().toIso8601String(),
    );
    final to = Uri.encodeQueryComponent(
      localNow.add(const Duration(days: 14)).toUtc().toIso8601String(),
    );

    try {
      var events = <Map<String, dynamic>>[];
      Object? lastError;
      StackTrace? lastStackTrace;
      var receivedResponse = false;
      for (final endpoint in const ['events', 'calendar']) {
        try {
          final response = await _apiClient.getJson(
            '/api/v1/economic-news/$endpoint?from=$from&to=$to&per_page=100',
          );
          receivedResponse = true;
          events = _eventMaps(response);
          if (events.isNotEmpty) break;
        } catch (error, stackTrace) {
          lastError = error;
          lastStackTrace = stackTrace;
        }
      }
      if (!receivedResponse && lastError != null) {
        Error.throwWithStackTrace(lastError, lastStackTrace!);
      }
      final savedAt = DateTime.now().toUtc();
      await preferences.setString(
        _dailyCacheKey,
        jsonEncode(<String, dynamic>{
          'day': day,
          'saved_at': savedAt.toIso8601String(),
          'events': events,
        }),
      );
      return _parseUpcomingEvents(events, localNow, savedAt);
    } catch (_) {
      if (stale != null) {
        return _parseUpcomingEvents(stale.events, localNow, stale.savedAt);
      }
      rethrow;
    }
  }

  static List<Map<String, dynamic>> _eventMaps(Map<String, dynamic> response) {
    Object? payload = response['data'];
    if (payload is Map) {
      payload = payload['events'] ?? payload['items'] ?? payload['data'];
    }
    payload ??= response['events'] ?? response['items'];
    if (payload is Map) payload = payload['data'];
    if (payload is! List) return const [];
    return payload
        .whereType<Map>()
        .map((event) => Map<String, dynamic>.from(event))
        .toList(growable: false);
  }

  static List<MarketNewsItem> _parseUpcomingEvents(
    List<Map<String, dynamic>> events,
    DateTime reference,
    DateTime observedAt,
  ) {
    final parsed = events
        .map(
          (event) => _MarketNewsMapper.fromEvent(event, observedAt: observedAt),
        )
        .where((item) => item.title.isNotEmpty)
        .where((item) {
          final status = item.status.toUpperCase();
          if (status == 'CANCELLED') return false;
          if (status == 'LIVE') return true;
          final scheduled = item.occurredAt;
          return scheduled == null ||
              !scheduled.add(const Duration(minutes: 35)).isBefore(reference);
        })
        .toList(growable: false);
    parsed.sort((a, b) {
      final left = a.occurredAt;
      final right = b.occurredAt;
      if (left == null && right == null) return 0;
      if (left == null) return 1;
      if (right == null) return -1;
      return left.compareTo(right);
    });
    return parsed;
  }

  static List<MarketNewsItem> _parsePastEvents(
    List<Map<String, dynamic>> events,
    DateTime reference,
    DateTime observedAt,
  ) {
    final cutoff = reference.subtract(const Duration(days: 7));
    final parsed = events
        .map(
          (event) => _MarketNewsMapper.fromEvent(event, observedAt: observedAt),
        )
        .where((item) => item.title.isNotEmpty)
        .where((item) => item.status.toUpperCase() != 'CANCELLED')
        .where((item) {
          final scheduled = item.occurredAt?.toLocal();
          return scheduled != null &&
              scheduled.isBefore(reference) &&
              !scheduled.isBefore(cutoff);
        })
        .toList(growable: false);
    parsed.sort((a, b) => b.occurredAt!.compareTo(a.occurredAt!));
    return parsed;
  }

  static _MarketNewsCache? _readCache(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['events'] is! List) return null;
      return _MarketNewsCache(
        day: decoded['day']?.toString() ?? '',
        savedAt:
            DateTime.tryParse(decoded['saved_at']?.toString() ?? '')?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        events: (decoded['events'] as List)
            .whereType<Map>()
            .map((event) => Map<String, dynamic>.from(event))
            .toList(growable: false),
      );
    } catch (_) {
      return null;
    }
  }

  static String _dayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

abstract final class _MarketNewsMapper {
  static MarketNewsItem fromEvent(
    Map<String, dynamic> json, {
    DateTime? observedAt,
  }) {
    final actual = _nullableText(json['actual']);
    final forecast = _nullableText(json['forecast']);
    final previous =
        _nullableText(json['revised_previous']) ??
        _nullableText(json['previous']);
    final reason = _nullableText(json['reason']);
    final details = <String>[];
    if (actual != null) details.add('Actual $actual');
    if (forecast != null) details.add('Forecast $forecast');
    if (previous != null) details.add('Previous $previous');
    if (reason != null) details.add(reason);
    final pairs = _pairSymbols(json['affected_pairs']);
    return MarketNewsItem(
      uuid: _text(json['uuid']),
      title: _text(json['title']),
      summary: details.isEmpty
          ? 'Scheduled market-moving economic event'
          : details.join(' • '),
      category: _text(json['category']),
      previous: previous,
      forecast: forecast,
      actual: actual,
      countryCode: _text(json['country_code']),
      currency: _text(
        json['currency'],
        fallback: pairs.isEmpty ? _text(json['country_code']) : pairs.first,
      ),
      impact: _text(json['impact'], fallback: 'LOW'),
      bias: _text(json['bias'], fallback: 'NEUTRAL'),
      confidenceScore: _score(json['confidence_score']),
      source: _source(json['source']),
      affectedPairs: pairs,
      status: _text(json['status'], fallback: 'SCHEDULED'),
      occurredAt: DateTime.tryParse(_text(json['scheduled_at_utc'])),
      isLiveUpdate: false,
      observedAtUtc: (observedAt ?? DateTime.now()).toUtc(),
    );
  }

  static List<String> _pairSymbols(Object? value) {
    if (value is! List) return const [];
    final symbols = <String>[];
    for (final pair in value.whereType<Map>()) {
      final symbol = _text(pair['symbol']);
      if (symbol.isNotEmpty && !symbols.contains(symbol)) symbols.add(symbol);
    }
    return List.unmodifiable(symbols);
  }

  static String _source(Object? value) {
    if (value is! Map) return 'TradeX Economic Calendar';
    return _text(
      value['name'],
      fallback: _text(value['code'], fallback: 'TradeX'),
    );
  }

  static int _score(Object? value) {
    if (value is num) return value.round().clamp(0, 100);
    return (int.tryParse(value?.toString() ?? '') ?? 0).clamp(0, 100);
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static String? _nullableText(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}

class _MarketNewsCache {
  const _MarketNewsCache({
    required this.day,
    required this.savedAt,
    required this.events,
  });

  final String day;
  final DateTime savedAt;
  final List<Map<String, dynamic>> events;
}
