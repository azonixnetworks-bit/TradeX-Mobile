abstract interface class MarketCategorySeenStore {
  Future<Set<String>> readSeen(String category);

  Future<void> writeSeen(String category, Iterable<String> ideaUuids);
}
