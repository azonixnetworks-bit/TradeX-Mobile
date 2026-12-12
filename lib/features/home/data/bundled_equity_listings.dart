import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/home_feature_dependencies.dart';

Future<List<EquityListing>> loadBundledEquityListings() async {
  final payload = await rootBundle.load(
    'assets/market_assets/equity_listings.json',
  );
  final bytes = payload.buffer.asUint8List(
    payload.offsetInBytes,
    payload.lengthInBytes,
  );
  final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final listings = (data['listings'] as List).cast<List>();
  return [
    for (final row in listings)
      (
        exchange: row[0] as String,
        symbol: row[1] as String,
        name: row[2] as String,
        aliases: (row[3] as List).cast<String>(),
      ),
  ];
}
