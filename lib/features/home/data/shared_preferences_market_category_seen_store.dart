import 'package:shared_preferences/shared_preferences.dart';

import '../domain/market_category_seen_store.dart';

final class SharedPreferencesMarketCategorySeenStore
    implements MarketCategorySeenStore {
  const SharedPreferencesMarketCategorySeenStore();

  @override
  Future<Set<String>> readSeen(String category) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_key(category))?.toSet() ?? <String>{};
  }

  @override
  Future<void> writeSeen(String category, Iterable<String> ideaUuids) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _key(category),
      ideaUuids.toList(growable: false),
    );
  }

  String _key(String category) =>
      'tradex.market_category_seen.${category.toLowerCase()}';
}
