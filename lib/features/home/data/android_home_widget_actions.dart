import 'dart:async';

import 'package:flutter/services.dart';

final class AndroidHomeWidgetActions {
  AndroidHomeWidgetActions._();

  static const _channel = MethodChannel(
    'com.azonixnetworks.tradex_mobile/home_widget_actions',
  );
  static final StreamController<void> _requests =
      StreamController<void>.broadcast(
        onListen: () => _channel.setMethodCallHandler((call) async {
          if (call.method == 'createTradePlan') _requests.add(null);
        }),
        onCancel: () => _channel.setMethodCallHandler(null),
      );

  static Stream<void> get tradePlanRequests => _requests.stream;
}
