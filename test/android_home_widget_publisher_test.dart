import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:tradex_mobile/core/domain/api_gateway.dart';
import 'package:tradex_mobile/features/affiliate/domain/repositories/affiliate_repository.dart';
import 'package:tradex_mobile/features/home/data/android_home_widget_publisher.dart';
import 'package:tradex_mobile/features/home/domain/market_news_repository.dart';
import 'package:tradex_mobile/features/home/domain/trade_ideas_repository.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  timezone_data.initializeTimeZones();
  const channel = MethodChannel('com.azonixnetworks.tradex_mobile/home_widget');
  late List<MethodCall> calls;
  late Completer<MethodCall> earningsPublished;
  late _AffiliateRepository affiliate;
  late _ReferralApiGateway api;
  late _NewsRepository news;
  late AndroidHomeWidgetPublisher publisher;
  late DateTime clock;
  late Map<String, Object?> stored;

  setUp(() {
    calls = [];
    earningsPublished = Completer<MethodCall>();
    affiliate = _AffiliateRepository();
    api = _ReferralApiGateway();
    news = _NewsRepository();
    clock = DateTime.utc(2026, 12, 12, 19, 59);
    stored = {};
    publisher = AndroidHomeWidgetPublisher(
      apiGateway: api,
      newsRepository: news,
      tradeIdeasRepository: _OfflineTradeIdeasRepository(),
      affiliateRepository: affiliate,
      now: () => clock,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      if (call.method == 'affiliateSyncState') return Map.of(stored);
      if (call.method == 'clear') stored.clear();
      if (call.method == 'update') {
        final data = call.arguments as Map;
        if (data.containsKey('affiliate_earnings')) {
          stored['last_synced_at'] = data['affiliate_synced_at'];
          if (data.containsKey('affiliate_referral_receipts')) {
            stored['referral_receipts'] = data['affiliate_referral_receipts'];
          }
          if (!earningsPublished.isCompleted) earningsPublished.complete(call);
        }
      }
      return call.method == 'isEnabled' ? true : null;
    });
  });

  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('publishes the lifetime total in the account currency', () async {
    final refresh = publisher.refreshAffiliateEarnings();
    await affiliate.requested.future;
    affiliate.response.complete({
      'financials': {
        'lifetime_commission_earned': {
          'amount_cents': 19225,
          'amount': '192.00',
          'currency': 'EUR',
        },
        'available_balance': {'amount': '41.20', 'currency': 'EUR'},
      },
    });
    await refresh;

    final snapshot = calls.singleWhere((call) => call.method == 'update');
    expect(snapshot.arguments['affiliate_earnings'], 'EUR 192.25');
    expect(news.requests, 0);
  });

  test('publishes earnings while another widget section is loading', () async {
    final pendingNews = Completer<List<MarketNewsItem>>();
    news.response = pendingNews.future;
    final refresh = publisher.refresh();
    await affiliate.requested.future;
    final secondRefresh = publisher.refreshAffiliateEarnings();
    await Future<void>.delayed(Duration.zero);
    affiliate.response.complete({
      'financials': {
        'lifetime_commission_earned': {'amount': '0.00', 'currency': 'USD'},
      },
    });

    final update = await earningsPublished.future;
    await secondRefresh;
    expect(update.arguments['affiliate_earnings'], r'$0.00');
    expect(affiliate.requests, 1);
    expect(pendingNews.isCompleted, isFalse);

    pendingNews.complete([]);
    await refresh;
    final market = calls.last.arguments as Map;
    expect(market['news'], 'No major economic news scheduled today');
    expect(market.containsKey('affiliate_earnings'), isFalse);
  });

  test('an incomplete response leaves the last amount in the widget', () async {
    final refresh = publisher.refreshAffiliateEarnings();
    await affiliate.requested.future;
    affiliate.response.complete({
      'financials': {
        'lifetime_commission_earned': {'amount': 'unavailable'},
      },
    });
    await refresh;

    expect(calls.map((call) => call.method), [
      'isEnabled',
      'affiliateSyncState',
    ]);
  });

  test('refreshes once per 1:30 AM Sri Lanka cutoff', () async {
    stored['last_synced_at'] = DateTime.utc(
      2026,
      12,
      12,
      12,
    ).millisecondsSinceEpoch;
    await publisher.refreshAffiliateEarnings();
    expect(affiliate.requests, 0);

    clock = DateTime.utc(2026, 12, 12, 20);
    final refresh = publisher.refreshAffiliateEarnings();
    await affiliate.requested.future;
    affiliate.response.complete(_overview('3.25'));
    await refresh;
    await publisher.refreshAffiliateEarnings();

    expect(affiliate.requests, 1);
    expect(
      (await earningsPublished.future).arguments['affiliate_earnings'],
      r'$3.25',
    );
  });

  test(
    'one referral receipt publishes the same overview to the widget and screen',
    () async {
      stored['last_synced_at'] = clock.millisecondsSinceEpoch;
      api.receipt = '7ed39824-72a4-42b6-983b-204b834831f5';
      final updatedScreen = publisher.affiliateOverviewUpdates.first;
      final refresh = publisher.refreshAffiliateEarnings();
      await affiliate.requested.future;
      final overview = _overview('16.00');
      affiliate.response.complete(overview);
      await refresh;
      await publisher.refreshAffiliateEarnings();

      expect(await updatedScreen, overview);
      expect(
        (await earningsPublished.future).arguments['affiliate_earnings'],
        r'$16.00',
      );
      expect(stored['referral_receipts'], api.receipt);
      expect(affiliate.requests, 1);
    },
  );

  test(
    'a refresh in flight cannot republish earnings after sign-out',
    () async {
      final refresh = publisher.refresh();
      await affiliate.requested.future;
      await publisher.clear();
      affiliate.response.complete({
        'financials': {
          'lifetime_commission_earned': {'amount': 40, 'currency': 'USD'},
        },
      });
      await refresh;

      expect(calls.map((call) => call.method), [
        'isEnabled',
        'affiliateSyncState',
        'clear',
      ]);
    },
  );
}

class _AffiliateRepository implements AffiliateRepository {
  final requested = Completer<void>();
  final response = Completer<JsonMap>();
  int requests = 0;

  @override
  Future<JsonMap> overview() {
    requests++;
    if (!requested.isCompleted) requested.complete();
    return response.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

JsonMap _overview(String amount) => {
  'financials': {
    'lifetime_commission_earned': {'amount': amount, 'currency': 'USD'},
  },
};

class _ReferralApiGateway implements ApiGateway {
  String? receipt;

  @override
  Future<Map<String, dynamic>> getJson(String path) async {
    if (path != '/api/v1/notifications?category=AFFILIATE&per_page=50') {
      throw StateError('Offline');
    }
    return {
      'data': {
        'items': [
          if (receipt != null)
            {
              'uuid': receipt,
              'category': 'AFFILIATE',
              'title': 'New Referral Joined',
              'action': {'type': 'AFFILIATE'},
            },
        ],
      },
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Offline');
}

class _NewsRepository implements MarketNewsRepositoryContract {
  Future<List<MarketNewsItem>>? response;
  int requests = 0;

  @override
  Future<List<MarketNewsItem>> today({
    DateTime? now,
    bool forceRefresh = false,
  }) {
    requests++;
    return response ?? Future.error(StateError('Offline'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Offline');
}

class _OfflineTradeIdeasRepository implements DashboardTradeIdeasRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Offline');
}
