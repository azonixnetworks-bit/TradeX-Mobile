abstract interface class HomeWidgetPublisher {
  Stream<Map<String, dynamic>> get affiliateOverviewUpdates;
  Future<void> refresh();
  Future<void> refreshAffiliateEarnings();
  Future<void> clear();
}
