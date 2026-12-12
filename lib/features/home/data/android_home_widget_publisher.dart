import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/domain/api_gateway.dart';
import '../../../core/domain/app_platform.dart';
import '../../affiliate/domain/repositories/affiliate_repository.dart';
import '../domain/affiliate_widget_schedule.dart';
import '../domain/home_widget_publisher.dart';
import '../domain/market_news_repository.dart';
import '../domain/trade_ideas_repository.dart';

final class AndroidHomeWidgetPublisher implements HomeWidgetPublisher {
  AndroidHomeWidgetPublisher({
    required ApiGateway apiGateway,
    required MarketNewsRepositoryContract newsRepository,
    required DashboardTradeIdeasRepository tradeIdeasRepository,
    required AffiliateRepository affiliateRepository,
    DateTime Function()? now,
  }) : this._(
         apiGateway,
         newsRepository,
         tradeIdeasRepository,
         affiliateRepository,
         now ?? DateTime.now,
       );

  AndroidHomeWidgetPublisher._(
    this._apiGateway,
    this._newsRepository,
    this._tradeIdeasRepository,
    this._affiliateRepository,
    this._now,
  );

  static const _channel = MethodChannel(
    'com.azonixnetworks.tradex_mobile/home_widget',
  );

  final ApiGateway _apiGateway;
  final MarketNewsRepositoryContract _newsRepository;
  final DashboardTradeIdeasRepository _tradeIdeasRepository;
  final AffiliateRepository _affiliateRepository;
  final DateTime Function() _now;
  final _affiliateUpdates = StreamController<JsonMap>.broadcast();
  Future<void>? _marketRefreshInFlight;
  Future<void>? _earningsRefreshInFlight;
  int _session = 0;

  @override
  Stream<JsonMap> get affiliateOverviewUpdates => _affiliateUpdates.stream;

  @override
  Future<void> refresh() async {
    final session = _session;
    final enabled = await _hasWidget();
    if ((!enabled && !_affiliateUpdates.hasListener) || session != _session) {
      return;
    }
    await Future.wait([
      if (enabled) _marketRefreshInFlight ??= _refreshMarketContent(session),
      _earningsRefreshInFlight ??= _refreshEarnings(
        session,
        widgetEnabled: enabled,
      ),
    ]);
  }

  @override
  Future<void> refreshAffiliateEarnings() async {
    final session = _session;
    final enabled = await _hasWidget();
    if ((!enabled && !_affiliateUpdates.hasListener) || session != _session) {
      return;
    }
    await (_earningsRefreshInFlight ??= _refreshEarnings(
      session,
      widgetEnabled: enabled,
    ));
  }

  Future<bool> _hasWidget() async {
    try {
      return await _channel.invokeMethod<bool>('isEnabled') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _refreshMarketContent(int session) async {
    try {
      final snapshot = <String, Object?>{};
      await Future.wait([
        _loadClock(snapshot),
        _loadNews(snapshot),
        _loadSignal(snapshot),
      ]);
      if (snapshot.isEmpty) return;
      snapshot['updated_at'] = DateTime.now().millisecondsSinceEpoch;
      await _publish(snapshot, session);
    } finally {
      if (session == _session) _marketRefreshInFlight = null;
    }
  }

  Future<void> _refreshEarnings(
    int session, {
    required bool widgetEnabled,
  }) async {
    try {
      final stored = await _channel.invokeMapMethod<String, dynamic>(
        'affiliateSyncState',
      );
      if (session != _session) return;
      final seen = (stored?['referral_receipts'] as String? ?? '').split(',');
      final referrals = await _recentReferralReceipts();
      if (session != _session) return;
      final hasNewReferral = referrals.any(
        (receipt) => !seen.contains(receipt),
      );
      final lastSync = stored?['last_synced_at'] as int? ?? 0;
      final requestedAt = _now();
      final dailyDue =
          widgetEnabled &&
          lastSync <
              latestAffiliateWidgetCutoff(requestedAt).millisecondsSinceEpoch;
      if (!dailyDue && !hasNewReferral) return;

      final overview = await _affiliateRepository.overview();
      if (session != _session) return;
      final earnings = _formatEarnings(overview);
      if (earnings == null) return;
      await _publish({
        'affiliate_earnings': earnings,
        'affiliate_synced_at': requestedAt.millisecondsSinceEpoch,
        if (hasNewReferral)
          'affiliate_referral_receipts': {
            ...referrals,
            ...seen,
          }.where((receipt) => receipt.isNotEmpty).take(50).join(','),
      }, session);
      if (session == _session) {
        _affiliateUpdates.add(overview);
      }
    } catch (_) {
      // Keep the last successful snapshot and retry at the next sync opportunity.
    } finally {
      if (session == _session) _earningsRefreshInFlight = null;
    }
  }

  Future<List<String>> _recentReferralReceipts() async {
    try {
      final response = await _apiGateway.getJson(
        '/api/v1/notifications?category=AFFILIATE&per_page=50',
      );
      final data = AffiliateRepository.dataOf(response);
      final items = AffiliateRepository.listOf(data['items']);
      return [
        for (final item in items)
          if (item['category'] == 'AFFILIATE' &&
              item['title'] == 'New Referral Joined' &&
              AffiliateRepository.mapOf(item['action'])['type'] ==
                  'AFFILIATE' &&
              item['uuid'] is String &&
              (item['uuid'] as String).isNotEmpty)
            item['uuid'] as String,
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _publish(Map<String, Object?> snapshot, int session) async {
    if (session != _session) return;
    try {
      await _channel.invokeMethod<void>('update', snapshot);
    } on MissingPluginException {
      // The launcher widget is Android-only.
    } on PlatformException {
      // A launcher failure must not interrupt the signed-in app.
    }
  }

  Future<void> _loadClock(Map<String, Object?> snapshot) async {
    try {
      final timezone = await AppPlatformRegistry.current.timezoneId();
      final response = await _apiGateway.getJson(
        '/api/v1/market-clock?timezone=${Uri.encodeQueryComponent(timezone)}',
      );
      final data = AffiliateRepository.mapOf(response['data']);
      final sessions = data['sessions'];
      if (sessions is! List || sessions.isEmpty) return;
      snapshot['clock_timezone'] = data['display_timezone'] ?? timezone;
      snapshot['clock_sessions'] = jsonEncode([
        for (final raw in sessions.whereType<Map>())
          {
            'key': raw['key'],
            'segments': raw['dial_segments'],
            'open': _epochMillis(raw['open_at_utc']),
            'close': _epochMillis(raw['close_at_utc']),
            'next_open': _epochMillis(raw['next_open_at_utc']),
            'next_close': _epochMillis(raw['next_close_at_utc']),
          },
      ]);
      snapshot['clock_synced_at'] = DateTime.now().millisecondsSinceEpoch;
    } catch (_) {
      // Keep the last market schedule while offline.
    }
  }

  Future<void> _loadNews(Map<String, Object?> snapshot) async {
    try {
      final news = await _newsRepository.today();
      snapshot['news'] = news.isEmpty
          ? 'No major economic news scheduled today'
          : news.take(2).map((item) => item.title).join('  •  ');
    } catch (_) {
      // Keep the last news while offline.
    }
  }

  Future<void> _loadSignal(Map<String, Object?> snapshot) async {
    try {
      final ideas = await _tradeIdeasRepository.latestThree();
      if (ideas.isEmpty) return;
      final idea = ideas.first;
      snapshot['signal'] = [
        idea.symbol,
        idea.direction,
        idea.timeframe,
      ].where((part) => part.trim().isNotEmpty).join('  •  ');
    } catch (_) {
      // Premium or session errors must not interrupt the dashboard.
    }
  }

  String? _formatEarnings(JsonMap overview) {
    final financials = AffiliateRepository.mapOf(overview['financials']);
    final earnings = AffiliateRepository.mapOf(
      financials['lifetime_commission_earned'],
    );
    final cents = int.tryParse(
      AffiliateRepository.text(earnings['amount_cents'], ''),
      radix: 10,
    );
    if (cents != null) {
      final currency = AffiliateRepository.text(earnings['currency'], 'USD');
      final prefix = currency == 'USD' ? r'$' : '$currency ';
      final digits = cents.toString().replaceFirst('-', '').padLeft(3, '0');
      final split = digits.length - 2;
      final sign = cents < 0 ? '-' : '';
      return '$prefix$sign${digits.substring(0, split)}.${digits.substring(split)}';
    }

    final amount = double.tryParse(
      AffiliateRepository.text(earnings['amount'], ''),
    );
    return amount != null && amount.isFinite
        ? AffiliateRepository.moneyText(earnings)
        : null;
  }

  int? _epochMillis(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '')?.millisecondsSinceEpoch;

  @override
  Future<void> clear() async {
    _session++;
    _marketRefreshInFlight = null;
    _earningsRefreshInFlight = null;
    try {
      await _channel.invokeMethod<void>('clear');
    } on MissingPluginException {
      // The launcher widget is Android-only.
    } on PlatformException {
      // A launcher failure must not interrupt sign-out.
    }
  }
}
