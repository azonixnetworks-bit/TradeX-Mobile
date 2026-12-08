part of '../home_dashboard_screen.dart';

class _CategoryGrid extends StatefulWidget {
  const _CategoryGrid({
    required this.repository,
    required this.seenStore,
    required this.onTap,
  });

  final DashboardTradeIdeasRepository repository;
  final MarketCategorySeenStore seenStore;
  final ValueChanged<String> onTap;

  @override
  State<_CategoryGrid> createState() => _CategoryGridState();
}

class _CategoryGridState extends State<_CategoryGrid>
    with WidgetsBindingObserver {
  static const _categoryLabels = <String>[
    'Forex',
    'Commodity',
    'Crypto',
    'Stocks',
    'Deriv',
    'Indices',
  ];
  final Map<String, int> _unread = {};
  final Map<String, List<DashboardTradeIdea>> _loadedIdeas = {};
  final Map<String, DashboardTradeIdeaCategory> _metadata = {};
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshBadges());
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(_refreshBadges()),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshBadges());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshBadges() async {
    final metadata = await widget.repository.categories();
    final results = await Future.wait(
      _categoryLabels.map((label) async {
        try {
          final ideas = await widget.repository.latestByCategory(
            _marketApiCategory(label),
          );
          final seen = await widget.seenStore.readSeen(label);
          return (
            label: label,
            ideas: ideas,
            unread: ideas.where((idea) => !seen.contains(idea.uuid)).length,
          );
        } catch (_) {
          return (label: label, ideas: const <DashboardTradeIdea>[], unread: 0);
        }
      }),
    );
    if (!mounted) return;
    setState(() {
      for (final item in metadata) {
        _metadata[item.slug] = item;
      }
      for (final result in results) {
        _loadedIdeas[result.label] = result.ideas;
        _unread[result.label] = result.unread;
      }
    });
  }

  Future<void> _openCategory(String label) async {
    var ideas = _loadedIdeas[label] ?? const <DashboardTradeIdea>[];
    if (ideas.isEmpty) {
      try {
        ideas = await widget.repository.latestByCategory(
          _marketApiCategory(label),
        );
      } catch (_) {
        // Navigation remains available when the badge refresh is offline.
      }
    }
    await widget.seenStore.writeSeen(
      label,
      ideas.map((idea) => idea.uuid).toList(growable: false),
    );
    if (mounted) setState(() => _unread[label] = 0);
    widget.onTap('$label trade ideas');
  }

  DateTime? _latestCategoryActivity(String label) {
    DateTime? latest;
    for (final idea in _loadedIdeas[label] ?? const <DashboardTradeIdea>[]) {
      final activity = idea.lastActivityAt ?? idea.publishedAt;
      if (activity != null && (latest == null || activity.isAfter(latest))) {
        latest = activity;
      }
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    final categories = [
      (
        slug: 'FOREX',
        label: 'Forex',
        ideas: '30+ Ideas',
        accent: TradeXColorTones.teal450Variant2,
        imageAsset: 'assets/branding/market_forex.png',
        iconAsset: 'assets/home_ui/simple_svg/market_forex.svg',
      ),
      (
        slug: 'COMMODITY',
        label: 'Commodity',
        ideas: '15+ Ideas',
        accent: TradeXColorTones.amber420,
        imageAsset:
            'assets/home_ui/complex_png/polished_gold_bullion_stack.png',
        iconAsset: 'assets/home_ui/simple_svg/market_commodities.svg',
      ),
      (
        slug: 'CRYPTO',
        label: 'Crypto',
        ideas: '20+ Ideas',
        accent: TradeXColorTones.red340Variant2,
        imageAsset: 'assets/branding/market_crypto.png',
        iconAsset: 'assets/home_ui/simple_svg/market_crypto.svg',
      ),
      (
        slug: 'STOCKS',
        label: 'Stocks',
        ideas: '50+ Ideas',
        accent: TradeXColorTones.cyan390,
        imageAsset: 'assets/branding/market_stocks.png',
        iconAsset: 'assets/home_ui/simple_svg/market_indices.svg',
      ),
      (
        slug: 'DERIV',
        label: 'Deriv',
        ideas: '20+ Ideas',
        accent: TradeXColorTones.violet290,
        imageAsset: 'assets/branding/market_deriv.png',
        iconAsset: 'assets/home_ui/simple_svg/market_forex.svg',
      ),
      (
        slug: 'INDICES',
        label: 'Indices',
        ideas: '50+ Ideas',
        accent: TradeXColorTones.blue410,
        imageAsset: 'assets/branding/market_stocks.png',
        iconAsset: 'assets/home_ui/simple_svg/market_indices.svg',
      ),
    ];
    categories.sort((left, right) {
      final leftActivity = _latestCategoryActivity(left.label);
      final rightActivity = _latestCategoryActivity(right.label);
      if (leftActivity == null && rightActivity == null) {
        return _categoryLabels
            .indexOf(left.label)
            .compareTo(_categoryLabels.indexOf(right.label));
      }
      if (leftActivity == null) return 1;
      if (rightActivity == null) return -1;
      return rightActivity.compareTo(leftActivity);
    });
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth * .48).clamp(168.0, 240.0);
        final cardHeight = (cardWidth * .72).clamp(124.0, 170.0);
        return SizedBox(
          key: const ValueKey('home-market-categories-scroll'),
          height: cardHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final category = categories[index];
              final metadata = _metadata[category.slug];
              return SizedBox(
                key: ValueKey(
                  'home-market-category-${category.label.toLowerCase()}',
                ),
                width: cardWidth,
                child: _CategoryTile(
                  label: metadata?.label ?? category.label,
                  ideas: metadata == null
                      ? '${_loadedIdeas[category.label]?.length ?? 0} Ideas'
                      : '${metadata.ideasCount} ${metadata.ideasCount == 1 ? 'Idea' : 'Ideas'}',
                  accent: category.accent,
                  imageAsset: category.imageAsset,
                  iconAsset: category.iconAsset,
                  unreadCount:
                      metadata?.unreadCount ?? _unread[category.label] ?? 0,
                  onTap: () => unawaited(_openCategory(category.label)),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.label,
    required this.ideas,
    required this.accent,
    required this.imageAsset,
    required this.iconAsset,
    required this.unreadCount,
    required this.onTap,
  });

  final String label;
  final String ideas;
  final Color accent;
  final String imageAsset;
  final String iconAsset;
  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The category data and existing navigation callbacks are intentionally
    // untouched. This styling matches the compact white/gold session cards.
    const cornerRadius = BorderRadius.all(
      Radius.circular(18 * TradeXRadii.scale),
    );
    final dark = context.isDarkMode;
    final palette = context.palette;
    const gold = TradeXColorTones.amber470;

    return Padding(
      padding: const EdgeInsets.fromLTRB(1, 2, 1, 8),
      child: DecoratedBox(
        decoration: dark
            ? context.cardDecoration(corners: cornerRadius)
            : BoxDecoration(
                borderRadius: cornerRadius,
                boxShadow: [
                  BoxShadow(
                    color: TradeXColorTones.amber680Variant1.withValues(
                      alpha: .18,
                    ),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .045),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
        child: Material(
          color: Colors.transparent,
          borderRadius: cornerRadius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: dark
                ? BoxDecoration(
                    borderRadius: cornerRadius,
                    color: palette.surface,
                  )
                : BoxDecoration(
                    borderRadius: cornerRadius,
                    border: Border.all(
                      color: TradeXColorTones.amber440Variant1,
                      width: 1.1,
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        TradeXLightColors.surface,
                        TradeXColorTones.amber10,
                        TradeXColorTones.amber40Variant2,
                      ],
                    ),
                  ),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: dark ? .12 : 1,
                        child: const CustomPaint(
                          painter: _SessionCardFinishPainter(),
                        ),
                      ),
                    ),
                  ),
                  if (!dark)
                    Positioned(
                      right: -8,
                      bottom: 0,
                      width: 137,
                      height: 65,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: .16,
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              gold,
                              BlendMode.srcIn,
                            ),
                            child: Image.asset(
                              imageAsset,
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomRight,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: dark
                                      ? palette.primaryText
                                      : TradeXColorTones.blue890Variant1,
                                  fontSize: 15 * TradeXTypography.scale,
                                  fontWeight: TradeXTypography.extraBold,
                                  height: 1.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            SvgPicture.asset(
                              iconAsset,
                              width: 23,
                              height: 23,
                              colorFilter: const ColorFilter.mode(
                                TradeXColorTones.amber580Variant1,
                                BlendMode.srcIn,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Container(
                          width: 26,
                          height: 2,
                          decoration: BoxDecoration(
                            color: gold,
                            borderRadius: BorderRadius.circular(
                              2 * TradeXRadii.scale,
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Trade Ideas',
                          style: TextStyle(
                            color: dark
                                ? palette.secondaryText
                                : TradeXLightColors.secondaryText,
                            fontSize: 10.5 * TradeXTypography.scale,
                            fontWeight: TradeXTypography.semibold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: dark
                                ? palette.goldSoft
                                : TradeXColorTones.amber50,
                            borderRadius: BorderRadius.circular(
                              99 * TradeXRadii.scale,
                            ),
                            border: Border.all(
                              color: gold.withValues(alpha: .55),
                              width: .8,
                            ),
                          ),
                          child: Text(
                            ideas,
                            style: TextStyle(
                              color: dark
                                  ? palette.goldText
                                  : TradeXColorTones.amber690,
                              fontSize: 10 * TradeXTypography.scale,
                              fontWeight: TradeXTypography.extraBold,
                              height: 1.1,
                            ),
                          ),
                        ),
                        // Keep existing per-market accent in the visual
                        // treatment without recoloring the common gold theme.
                        const Spacer(),
                        Container(
                          width: 24,
                          height: 1,
                          color: accent.withValues(alpha: .12),
                        ),
                      ],
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 7,
                      top: 7,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 21),
                        height: 21,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: TradeXColorTones.amber470,
                          borderRadius: BorderRadius.circular(
                            99 * TradeXRadii.scale,
                          ),
                          border: Border.all(color: Colors.white, width: 1.5),
                          boxShadow: const [
                            BoxShadow(
                              color: TradeXColorTones.neutral1000Alpha20,
                              blurRadius: 5,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            color: TradeXColorTones.amber940Variant1,
                            fontSize: 9 * TradeXTypography.scale,
                            fontWeight: TradeXTypography.black,
                          ),
                        ),
                      ),
                    ),
                  if (dark)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: cornerRadius,
                            border: Border.all(
                              color: palette.gold,
                              width: TradeXStyle.cardBorderWidth,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _marketApiCategory(String label) => switch (label.toLowerCase()) {
  'commodity' => 'COMMODITY',
  _ => label.toUpperCase(),
};

class _LatestContentCard extends StatefulWidget {
  const _LatestContentCard({
    required this.apiClient,
    required this.onActionTap,
  });

  final ApiGateway apiClient;
  final ValueChanged<String> onActionTap;

  @override
  State<_LatestContentCard> createState() => _LatestContentCardState();
}

class _LatestContentCardState extends State<_LatestContentCard> {
  late Future<List<_ChannelVideo>> _videos;

  @override
  void initState() {
    super.initState();
    _videos = _loadVideos();
  }

  Future<List<_ChannelVideo>> _loadVideos() async {
    final response = await widget.apiClient.getJson(
      '/api/v1/our-channel/videos?per_page=12',
    );
    final data = response['data'];
    final videos = data is Map ? data['videos'] : null;
    if (videos is! List) return const [];
    final result = videos
        .whereType<Map>()
        .map(
          (video) => _ChannelVideo.fromJson(Map<String, dynamic>.from(video)),
        )
        .toList();
    result.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return result;
  }

  Future<void> _react(_ChannelVideo video, String reaction) async {
    final previous = video.viewerReaction;
    final next = previous == reaction ? null : reaction;
    setState(() => video.applyReaction(next));
    try {
      final response = await widget.apiClient.putJson(
        '/api/v1/our-channel/videos/${video.uuid}/reaction',
        next == null ? const {} : {'reaction': next},
      );
      final data = response['data'];
      final raw = data is Map ? data['reaction'] : null;
      if (mounted && raw is Map) {
        setState(
          () => video.applyReactionSummary(Map<String, dynamic>.from(raw)),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => video.applyReaction(previous));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to save your reaction.')),
        );
      }
    }
  }

  Future<void> _openVideo(String? rawUrl) async {
    final uri = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (uri == null ||
        !await AppPlatformRegistry.current.launchExternal(uri.toString())) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open YouTube right now.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => BlocFutureBuilder<List<_ChannelVideo>>(
    future: _videos,
    builder: (context, snapshot) {
      final videos = snapshot.data ?? const <_ChannelVideo>[];
      if (videos.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: _panelDecoration(context),
          child: const Row(
            children: [
              Icon(
                Icons.ondemand_video_rounded,
                color: TradeXColors.goldBright,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'New TradeX videos will appear here as soon as they are published.',
                  style: TextStyle(
                    color: TradeXColors.secondaryText,
                    fontSize: TradeXTypography.caption,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return SizedBox(
        height: 126,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(right: 16),
          itemCount: videos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) => SizedBox(
            width: 298,
            child: _LatestVideoCard(
              video: videos[index],
              onOpen: _openVideo,
              onReact: _react,
            ),
          ),
        ),
      );
    },
  );
}

class _LatestVideoCard extends StatelessWidget {
  const _LatestVideoCard({
    required this.video,
    required this.onOpen,
    required this.onReact,
  });

  final _ChannelVideo video;
  final ValueChanged<String?> onOpen;
  final Future<void> Function(_ChannelVideo, String) onReact;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onOpen(video.watchUrl),
    borderRadius: BorderRadius.circular(TradeXRadii.lg),
    child: TradeXCardInk(
      padding: const EdgeInsets.all(12),
      decoration: _panelDecoration(context),
      child: Row(
        children: [
          _YoutubeThumbnail(video: video),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: TradeXColors.primaryText,
                    fontWeight: TradeXTypography.extraBold,
                  ),
                ),
                if (video.description.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    video.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: TradeXColors.secondaryText,
                      fontSize: 10 * TradeXTypography.scale,
                    ),
                  ),
                ],
                const Spacer(),
                Row(
                  children: [
                    _ReactionButton(
                      icon: Icons.thumb_up_alt_outlined,
                      count: video.likesCount,
                      selected: video.viewerReaction == 'LIKE',
                      onTap: () => onReact(video, 'LIKE'),
                    ),
                    const SizedBox(width: 8),
                    _ReactionButton(
                      icon: Icons.thumb_down_alt_outlined,
                      count: video.dislikesCount,
                      selected: video.viewerReaction == 'DISLIKE',
                      onTap: () => onReact(video, 'DISLIKE'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _YoutubeThumbnail extends StatelessWidget {
  const _YoutubeThumbnail({required this.video});

  final _ChannelVideo video;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14 * TradeXRadii.scale),
    child: SizedBox(
      width: 102,
      height: 78,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (video.thumbnailUrl != null)
            Image.network(
              video.thumbnailUrl!,
              fit: BoxFit.cover,
              cacheWidth: 306,
              cacheHeight: 234,
              errorBuilder: (_, _, _) => _fallback(),
            )
          else
            _fallback(),
          const Center(
            child: Icon(
              Icons.play_circle_fill_rounded,
              color: TradeXColors.goldBright,
              size: 29,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _fallback() => Image.asset(
    'assets/branding/tradex_bull_bear_trading_emblem.png',
    fit: BoxFit.cover,
    cacheWidth: 306,
  );
}

class _ReactionButton extends StatelessWidget {
  const _ReactionButton({
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(99 * TradeXRadii.scale),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: selected
                ? TradeXColors.goldBright
                : TradeXColors.secondaryText,
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: TextStyle(
              color: selected
                  ? TradeXColors.goldBright
                  : TradeXColors.secondaryText,
              fontSize: 10 * TradeXTypography.scale,
              fontWeight: TradeXTypography.extraBold,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ChannelVideo {
  _ChannelVideo({
    required this.uuid,
    required this.title,
    required this.description,
    required this.thumbnailUrl,
    required this.watchUrl,
    required this.likesCount,
    required this.dislikesCount,
    required this.viewerReaction,
    required this.publishedAt,
  });

  factory _ChannelVideo.fromJson(Map<String, dynamic> json) {
    final youtube = json['youtube'] is Map
        ? Map<String, dynamic>.from(json['youtube'] as Map)
        : const <String, dynamic>{};
    final reactions = json['reactions'] is Map
        ? Map<String, dynamic>.from(json['reactions'] as Map)
        : const <String, dynamic>{};
    return _ChannelVideo(
      uuid: json['uuid']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Latest from TradeX',
      description: json['short_description']?.toString() ?? '',
      thumbnailUrl: youtube['thumbnail_url']?.toString(),
      watchUrl: youtube['watch_url']?.toString(),
      likesCount: (reactions['likes_count'] as num?)?.toInt() ?? 0,
      dislikesCount: (reactions['dislikes_count'] as num?)?.toInt() ?? 0,
      viewerReaction: reactions['viewer_reaction']?.toString(),
      publishedAt:
          DateTime.tryParse(json['published_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String uuid;
  final String title;
  final String description;
  final String? thumbnailUrl;
  final String? watchUrl;
  int likesCount;
  int dislikesCount;
  String? viewerReaction;
  final DateTime publishedAt;

  void applyReaction(String? next) {
    if (viewerReaction == next) return;
    if (viewerReaction == 'LIKE') likesCount--;
    if (viewerReaction == 'DISLIKE') dislikesCount--;
    if (next == 'LIKE') likesCount++;
    if (next == 'DISLIKE') dislikesCount++;
    viewerReaction = next;
  }

  void applyReactionSummary(Map<String, dynamic> json) {
    likesCount = (json['likes_count'] as num?)?.toInt() ?? likesCount;
    dislikesCount = (json['dislikes_count'] as num?)?.toInt() ?? dislikesCount;
    viewerReaction = json['viewer_reaction']?.toString();
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.titleColor,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final Color? titleColor;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: TradeXColors.goldBright, size: 22),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: titleColor ?? TradeXColors.primaryText,
              fontSize: 19 * TradeXTypography.scale,
              fontWeight: TradeXTypography.black,
            ),
          ),
        ),
        if (action != null)
          TextButton.icon(
            onPressed: onAction,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
            label: Text(action!),
            style: context.compactLink,
          ),
      ],
    );
  }
}
