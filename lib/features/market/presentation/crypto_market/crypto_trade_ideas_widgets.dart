part of '../crypto_market_screen.dart';

class _MarketTradeIdeasSection extends StatefulWidget {
  const _MarketTradeIdeasSection({
    super.key,
    required this.repository,
    this.market = 'CRYPTO',
  });

  final String market;

  final DashboardTradeIdeasRepository repository;

  @override
  State<_MarketTradeIdeasSection> createState() =>
      _MarketTradeIdeasSectionState();
}

class _MarketTradeIdeasSectionState extends State<_MarketTradeIdeasSection> {
  late Future<List<DashboardTradeIdea>> _request;
  final PageController _pageController = PageController();
  var _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _request = _loadIdeas();
  }

  Future<List<DashboardTradeIdea>> _loadIdeas() => widget.market == 'CRYPTO'
      ? widget.repository.latestCrypto(limit: 5)
      : widget.repository.latestByCategory(widget.market, limit: 5);

  void _retry() {
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    setState(() {
      _currentPage = 0;
      _request = _loadIdeas();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _marketLabel(widget.market);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _SectionHeading(
                title: '$label Trade Ideas',
                subtitle: 'Recent signal · swipe for the previous 4',
              ),
            ),
            IconButton(
              tooltip: 'Refresh ${label.toLowerCase()} trade ideas',
              onPressed: _retry,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<DashboardTradeIdea>>(
          future: _request,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 184,
                child: Center(
                  child: CircularProgressIndicator(
                    color: TradeXColors.goldBright,
                    strokeWidth: 2,
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return _MarketTradeIdeasMessage(
                icon: Icons.cloud_off_rounded,
                message: '$label trade ideas are temporarily unavailable.',
                onRetry: _retry,
              );
            }

            final ideas = (snapshot.data ?? const <DashboardTradeIdea>[])
                .where(
                  (idea) =>
                      idea.category.isEmpty || idea.category == widget.market,
                )
                .take(5)
                .toList(growable: false);
            if (ideas.isEmpty) {
              return _MarketTradeIdeasMessage(
                icon: Icons.lightbulb_outline_rounded,
                message:
                    'No ${label.toLowerCase()} trade ideas are published right now.',
                onRetry: _retry,
              );
            }

            return Column(
              children: [
                SizedBox(
                  height: 184,
                  child: PageView.builder(
                    key: const ValueKey('crypto-trade-ideas-carousel'),
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: ideas.length,
                    onPageChanged: (page) =>
                        setState(() => _currentPage = page),
                    itemBuilder: (context, index) => _MarketTradeIdeaCard(
                      idea: ideas[index],
                      position: index,
                      total: ideas.length,
                      onOpenDetails: widget.market == 'CRYPTO'
                          ? null
                          : () => Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => TradeIdeaDetailsScreen(
                                  repository:
                                      widget.repository.detailsRepository,
                                  uuid: ideas[index].uuid,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var index = 0; index < ideas.length; index++) ...[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: index == _currentPage ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: index == _currentPage
                              ? TradeXColors.goldBright
                              : context.palette.borderStrong,
                          borderRadius: BorderRadius.circular(
                            99 * TradeXRadii.scale,
                          ),
                        ),
                      ),
                      if (index < ideas.length - 1) const SizedBox(width: 5),
                    ],
                    const SizedBox(width: 10),
                    Text(
                      '${_currentPage + 1} / ${ideas.length}',
                      style: TextStyle(
                        color: context.palette.secondaryText,
                        fontSize: 10 * TradeXTypography.scale,
                        fontWeight: TradeXTypography.extraBold,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MarketTradeIdeasMessage extends StatelessWidget {
  const _MarketTradeIdeasMessage({
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    height: 150,
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.palette.surfaceRaised,
      borderRadius: BorderRadius.circular(18 * TradeXRadii.scale),
      border: Border.all(color: context.palette.borderStrong),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: context.palette.secondaryText, size: 28),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.palette.secondaryText),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Try again'),
        ),
      ],
    ),
  );
}

class _MarketTradeIdeaCard extends StatelessWidget {
  const _MarketTradeIdeaCard({
    required this.idea,
    required this.position,
    required this.total,
    this.onOpenDetails,
  });

  final DashboardTradeIdea idea;
  final int position;
  final int total;
  final VoidCallback? onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final direction = idea.direction.toUpperCase();
    final directionColor = direction == 'BUY'
        ? TradeXColorTones.teal480Variant2
        : direction == 'SELL'
        ? TradeXColorTones.red310Variant1
        : TradeXColors.goldBright;
    final target = idea.targets.isEmpty ? '—' : idea.targets.first.price;
    final symbol = _tradeIdeaSymbol(idea.symbol);
    final segment = idea.symbol.trim().toUpperCase().endsWith('.P')
        ? 'FUTURES'
        : 'SPOT';
    return SizedBox.expand(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('crypto-trade-idea-${idea.uuid}'),
          onTap:
              onOpenDetails ??
              (symbol.isEmpty
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TradingViewChartScreen(
                          symbol: symbol,
                          segment: segment,
                        ),
                      ),
                    )),
          borderRadius: BorderRadius.circular(18 * TradeXRadii.scale),
          child: TradeXCardInk(
            padding: const EdgeInsets.all(12),
            decoration: context.cardDecoration(accent: context.palette.gold),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: directionColor.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(TradeXRadii.lg),
                        border: Border.all(
                          color: directionColor.withValues(alpha: .45),
                        ),
                      ),
                      child: Text(
                        direction,
                        style: TextStyle(
                          color: directionColor,
                          fontSize: 10 * TradeXTypography.scale,
                          fontWeight: TradeXTypography.black,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        position == 0
                            ? 'RECENT SIGNAL'
                            : 'PREVIOUS ${position + 1} / $total',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: position == 0
                              ? TradeXColors.goldBright
                              : context.palette.secondaryText,
                          fontSize: 9 * TradeXTypography.scale,
                          fontWeight: TradeXTypography.black,
                          letterSpacing: .5,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      idea.timeframe,
                      style: TextStyle(
                        color: context.palette.secondaryText,
                        fontSize: TradeXTypography.caption,
                        fontWeight: TradeXTypography.extraBold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  idea.symbol,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.primaryText,
                    fontSize: 18 * TradeXTypography.scale,
                    fontWeight: TradeXTypography.black,
                  ),
                ),
                if (idea.instrumentName.isNotEmpty)
                  Text(
                    idea.instrumentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.palette.secondaryText,
                      fontSize: TradeXTypography.caption,
                    ),
                  ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: _TradeIdeaValue(label: 'ENTRY', value: idea.entry),
                    ),
                    Expanded(
                      child: _TradeIdeaValue(
                        label: 'STOP LOSS',
                        value: idea.stopLoss,
                      ),
                    ),
                    Expanded(
                      child: _TradeIdeaValue(
                        label: idea.targets.isEmpty
                            ? 'TARGET'
                            : idea.targets.first.label,
                        value: target,
                        color: TradeXColorTones.teal480Variant2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.candlestick_chart_rounded,
                      color: context.palette.gold,
                      size: 17,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      onOpenDetails == null
                          ? 'Open TradingView chart'
                          : 'View trade idea',
                      style: TextStyle(
                        color: TradeXColors.goldBright,
                        fontSize: TradeXTypography.caption,
                        fontWeight: TradeXTypography.extraBold,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: context.palette.secondaryText,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TradeIdeaValue extends StatelessWidget {
  const _TradeIdeaValue({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.palette.secondaryText,
          fontSize: 8 * TradeXTypography.scale,
          fontWeight: TradeXTypography.extraBold,
          letterSpacing: .5,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color ?? context.palette.primaryText,
          fontSize: TradeXTypography.caption,
          fontWeight: TradeXTypography.black,
        ),
      ),
    ],
  );
}

String _tradeIdeaSymbol(String raw) {
  var symbol = raw.trim().toUpperCase();
  if (symbol.contains(':')) symbol = symbol.split(':').last;
  if (symbol.endsWith('.P')) symbol = symbol.substring(0, symbol.length - 2);
  return symbol.replaceAll('/', '');
}
