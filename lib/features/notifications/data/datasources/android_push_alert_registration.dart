import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/tradex_api_client.dart';
import '../../domain/repositories/notification_repository.dart';

final class AndroidPushAlertRegistration implements PushAlertRegistration {
  AndroidPushAlertRegistration(this._api);

  static const _channel = MethodChannel(
    'com.azonixnetworks.tradex_mobile/notifications',
  );
  static const _deviceTokenPath = '/api/v1/push/device-token';
  static final StreamController<void> _referralAlerts =
      StreamController<void>.broadcast(
        onListen: () => _channel.setMethodCallHandler((call) async {
          if (call.method == 'referralJoined') _referralAlerts.add(null);
        }),
        onCancel: () => _channel.setMethodCallHandler(null),
      );
  final TradeXApiClient _api;
  Future<void>? _inFlight;
  int _generation = 0;

  @override
  Stream<void> get referralAlerts => _referralAlerts.stream;

  @override
  Future<void> registerIfAvailable() => _inFlight ??= _register(_generation);

  Future<void> _register(int generation) async {
    try {
      final accountKey = await _api.currentAccountStorageKey();
      if (accountKey == null ||
          !accountKey.startsWith('uuid:') ||
          generation != _generation) {
        return;
      }
      final account = accountKey.substring(5);
      final device = await _channel.invokeMapMethod<String, dynamic>(
        'preparePushRegistration',
        account,
      );
      final token = device?['token'];
      if (token is! String ||
          token.isEmpty ||
          device?['alreadyRegistered'] == true ||
          generation != _generation) {
        return;
      }

      final status = await _api.getJson(_deviceTokenPath);
      final data = status['data'];
      if (data is! Map ||
          data['delivery_enabled'] != true ||
          data['provider'] != 'FCM' ||
          generation != _generation ||
          await _api.currentAccountStorageKey() != accountKey) {
        return;
      }
      if (generation != _generation) return;
      await _api.putJson(_deviceTokenPath, {'token': token});
      final preferences = await SharedPreferences.getInstance();
      await saveAlertPreferences({
        for (final key in ['trade_ideas', 'economic_news', 'affiliate'])
          key:
              preferences.getBool('tradex.notification.preference.$key') ??
              true,
      });
      if (await _api.currentAccountStorageKey() == accountKey &&
          generation == _generation) {
        await _channel.invokeMethod<void>('authorizePushRegistration', {
          'account': account,
          'token': token,
        });
      }
    } catch (_) {
      // Notifications can retry the next time the signed-in user opens the app.
    } finally {
      if (generation == _generation) _inFlight = null;
    }
  }

  @override
  Future<void> clearLocalRegistration() async {
    _generation++;
    _inFlight = null;
    await _optionalPlatformCall('clearPushRegistration');
  }

  static Future<void> saveAlertPreferences(Map<String, bool> values) =>
      _optionalPlatformCall('pushPreferences', values);

  static Future<void> _optionalPlatformCall(
    String method, [
    Object? args,
  ]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // Native registration is Android-only.
    } on PlatformException {
      // A platform failure must not interrupt notification settings or sign-out.
    }
  }
}
