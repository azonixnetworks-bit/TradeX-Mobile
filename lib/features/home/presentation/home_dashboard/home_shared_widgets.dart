part of '../home_dashboard_screen.dart';

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onTap,
    label: Text(label),
    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
    iconAlignment: IconAlignment.end,
  );
}

class _CourseThumbnail extends StatelessWidget {
  const _CourseThumbnail({required this.label, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final width = compact ? 102.0 : 116.0;
    return Container(
      width: width,
      height: compact ? 88 : 102,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14 * TradeXRadii.scale),
        image: const DecorationImage(
          image: AssetImage(
            'assets/home_ui/complex_png/continue_learning_books_and_cap.png',
          ),
          fit: BoxFit.contain,
          alignment: Alignment.center,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14 * TradeXRadii.scale),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              TradeXColorTones.neutral1000Alpha16,
              TradeXColorTones.neutral1000Alpha85,
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: TradeXColors.primaryText,
                  height: 1.02,
                  fontSize: TradeXTypography.bodySmall,
                  fontWeight: TradeXTypography.black,
                ),
              ),
              const Spacer(),
              const Align(
                alignment: Alignment.bottomRight,
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  color: TradeXColors.goldBright,
                  size: 27,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarketSession {
  const _MarketSession({
    required this.name,
    required this.isOpen,
    required this.timezone,
    required this.openLocal,
    required this.closeLocal,
    required this.dialSegments,
  });

  factory _MarketSession.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString().toLowerCase();
    return _MarketSession(
      name: json['name']?.toString() ?? 'Market',
      isOpen: status == 'open',
      timezone: json['timezone']?.toString() ?? 'UTC',
      openLocal: json['configured_open_local']?.toString() ?? '--:--',
      closeLocal: json['configured_close_local']?.toString() ?? '--:--',
      dialSegments: (json['dial_segments'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (segment) =>
                _MarketDialSegment.fromJson(Map<String, dynamic>.from(segment)),
          )
          .toList(growable: false),
    );
  }

  factory _MarketSession.fromFallback(
    String name,
    int startHour,
    int endHour,
    int utcHour,
  ) {
    final isOpen = startHour < endHour
        ? utcHour >= startHour && utcHour < endHour
        : utcHour >= startHour || utcHour < endHour;
    final timezone = switch (name) {
      'Sydney' => 'Australia/Sydney',
      'Tokyo' => 'Asia/Tokyo',
      'London' => 'Europe/London',
      'New York' => 'America/New_York',
      _ => 'UTC',
    };
    final configuredHours = switch (name) {
      'Tokyo' => ('09:00', '18:00'),
      _ => ('08:00', '17:00'),
    };
    final startMinute = startHour * 60;
    final endMinute = endHour * 60;
    final segments = endMinute > startMinute
        ? [_MarketDialSegment(startMinute.toDouble(), endMinute.toDouble())]
        : [
            _MarketDialSegment(startMinute.toDouble(), 1440),
            _MarketDialSegment(0, endMinute.toDouble()),
          ];
    return _MarketSession(
      name: name,
      isOpen: isOpen,
      timezone: timezone,
      openLocal: configuredHours.$1,
      closeLocal: configuredHours.$2,
      dialSegments: segments,
    );
  }

  final String name;
  final bool isOpen;
  final String timezone;
  final String openLocal;
  final String closeLocal;
  final List<_MarketDialSegment> dialSegments;
}

class _MarketDialSegment {
  const _MarketDialSegment(this.startMinute, this.endMinute);

  factory _MarketDialSegment.fromJson(Map<String, dynamic> json) =>
      _MarketDialSegment(
        (json['start_minute'] as num?)?.toDouble() ?? 0,
        (json['end_minute'] as num?)?.toDouble() ?? 0,
      );

  final double startMinute;
  final double endMinute;
}

class _TabItem {
  const _TabItem(this.label, this.icon);

  final String label;
  final IconData icon;
}

// Visual order, with stable IDs for saved tabs and dashboard actions.
const _dashboardTabOrder = [0, 6, 1, 2, 3, 4, 5];

const _tabItems = [
  _TabItem('Home', Icons.home_rounded),
  _TabItem('Learn', Icons.menu_book_rounded),
  _TabItem('Ideas', Icons.lightbulb_rounded),
  _TabItem('Affiliate', Icons.groups_rounded),
  _TabItem('Trade', Icons.candlestick_chart_rounded),
  _TabItem('Profile', Icons.person_outline_rounded),
  _TabItem('Market', Icons.show_chart_rounded),
];

BoxDecoration _panelDecoration(BuildContext context) {
  final palette = TradeXPalette.of(context);
  return context
      .cardDecoration(accent: palette.gold.withValues(alpha: .72))
      .copyWith(
        image: DecorationImage(
          image: const AssetImage(
            'assets/home_ui/complex_png/soft_ivory_wave_footer.png',
          ),
          alignment: Alignment.bottomCenter,
          fit: BoxFit.fitWidth,
          opacity: context.isDarkMode ? .06 : .34,
        ),
      );
}
