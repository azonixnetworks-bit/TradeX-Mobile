part of '../home_dashboard_screen.dart';

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    super.key,
    required this.onActionTap,
    required this.onLogout,
    required this.apiClient,
    required this.tradeIdeasRepository,
    required this.learningRepository,
    required this.courseRepository,
    required this.marketNewsRepository,
    required this.warningSource,
    required this.marketCategorySeenStore,
    required this.loadEquityListings,
  });

  final ValueChanged<String> onActionTap;
  final Future<void> Function() onLogout;
  final ApiGateway apiClient;
  final DashboardTradeIdeasRepository tradeIdeasRepository;
  final DashboardLearningRepository learningRepository;
  final LearnRepository courseRepository;
  final MarketNewsRepositoryContract marketNewsRepository;
  final NoTradeWarningSource warningSource;
  final MarketCategorySeenStore marketCategorySeenStore;
  final EquityListingsLoader loadEquityListings;

  @override
  Widget build(BuildContext context) {
    final homeHeadingColor = context.isDarkMode ? Colors.white : Colors.black;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: context.isDarkMode ? .07 : .62,
              child: Image.asset(
                'assets/home_ui/complex_png/soft_ivory_wave_footer.png',
                height: 105,
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  NoTradeZoneWarningBanner(
                    source: warningSource,
                    activeOnly: true,
                    playSound: true,
                  ),
                  _HomeInstrumentSearch(
                    api: apiClient,
                    news: marketNewsRepository,
                    loadEquityListings: loadEquityListings,
                  ),
                  const SizedBox(height: 18),
                  _SessionClockCard(apiClient: apiClient),
                  const SizedBox(height: 18),
                  _HomeMarketScreener(
                    apiClient: apiClient,
                    news: marketNewsRepository,
                    loadEquityListings: loadEquityListings,
                  ),
                  const SizedBox(height: 18),
                  _SectionTitle(
                    key: const ValueKey('economic-news-title'),
                    icon: Icons.newspaper_rounded,
                    title: 'Economic News',
                    titleColor: homeHeadingColor,
                    action: 'View all',
                    onAction: () => onActionTap('Economic News'),
                  ),
                  const SizedBox(height: 10),
                  _MarketNewsSection(
                    repository: marketNewsRepository,
                    onOpenAll: () => onActionTap('Economic News'),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(
                    icon: Icons.bar_chart_rounded,
                    title: 'Market Categories',
                    titleColor: homeHeadingColor,
                    action: 'View all',
                    onAction: () => onActionTap('Market categories'),
                  ),
                  const SizedBox(height: 10),
                  _CategoryGrid(
                    repository: tradeIdeasRepository,
                    seenStore: marketCategorySeenStore,
                    onTap: onActionTap,
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(
                    icon: Icons.menu_book_rounded,
                    title: 'Continue Learning',
                    titleColor: homeHeadingColor,
                    action: 'View all',
                    onAction: () => onActionTap('Learning library'),
                  ),
                  const SizedBox(height: 10),
                  _ContinueLearningSection(
                    repository: learningRepository,
                    courseRepository: courseRepository,
                    onActionTap: onActionTap,
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(
                    icon: Icons.lightbulb_rounded,
                    title: 'Latest Trade Idea',
                    titleColor: homeHeadingColor,
                    action: 'View all',
                    onAction: () => onActionTap('Trade ideas'),
                  ),
                  const SizedBox(height: 10),
                  _LiveTradeIdeasCarousel(
                    repository: tradeIdeasRepository,
                    onActionTap: onActionTap,
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(
                    icon: Icons.article_rounded,
                    title: 'Latest from TradeX',
                    titleColor: homeHeadingColor,
                    action: 'View all',
                    onAction: () => onActionTap('TradeX content'),
                  ),
                  const SizedBox(height: 10),
                  _LatestContentCard(
                    apiClient: apiClient,
                    onActionTap: onActionTap,
                  ),
                  const SizedBox(height: 20),
                  _CompletedIdeasSection(apiClient: apiClient),
                  const SizedBox(height: 115),
                ]),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
