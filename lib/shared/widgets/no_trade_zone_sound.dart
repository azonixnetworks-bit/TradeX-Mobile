import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class NoTradeZoneSound {
  static const _key = 'tradex.no_trade_zone_sonar';
  static const _channel = MethodChannel(
    'com.azonixnetworks.tradex_mobile/no_trade_sound',
  );

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  static Future<void> setEnabled(bool enabled) async {
    await (await SharedPreferences.getInstance()).setBool(_key, enabled);
  }

  static Future<void> play({required bool ended, bool preview = false}) async {
    try {
      if (!preview && !await isEnabled()) return;
      await _channel.invokeMethod<void>('play', ended ? 'end' : 'start');
    } on PlatformException {
      // The warning remains visible if the device cannot play audio.
    } on MissingPluginException {
      // Sound playback is implemented on Android and iOS.
    }
  }
}
