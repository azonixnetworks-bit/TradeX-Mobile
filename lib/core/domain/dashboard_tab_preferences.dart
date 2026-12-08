const dashboardTabCount = 7;

abstract interface class DashboardTabPreferences {
  int get dashboardTab;
  Future<void> setDashboardTab(int index);
}
