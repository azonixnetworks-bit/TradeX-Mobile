import 'package:flutter/material.dart';

import 'tradex_palette.dart';
import 'tradex_style.dart' show TradeXRadii, TradeXSpacing, TradeXStyle;

export 'tradex_style.dart'
    show
        TradeXTypography,
        TradeXSpacing,
        TradeXRadii,
        TradeXMotion,
        TradeXStyle;

abstract final class TradeXElevation {
  static List<BoxShadow> surface({
    required Brightness brightness,
    required TradeXPalette palette,
  }) {
    final dark = brightness == Brightness.dark;
    final opacity = dark
        ? TradeXStyle.darkCardShadowOpacity
        : TradeXStyle.lightCardShadowOpacity;
    return <BoxShadow>[
      if (dark)
        BoxShadow(
          color: palette.primaryText.withValues(alpha: .06),
          blurRadius: 5,
          offset: const Offset(0, -1),
        ),
      BoxShadow(
        color: Colors.black.withValues(alpha: opacity),
        blurRadius: TradeXStyle.cardAmbientShadowBlur,
        offset: const Offset(0, TradeXStyle.cardAmbientShadowOffset),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: opacity * .55),
        blurRadius: TradeXStyle.cardContactShadowBlur,
        offset: const Offset(0, 2),
      ),
    ];
  }

  static List<BoxShadow> floating({
    required Brightness brightness,
    required TradeXPalette palette,
  }) {
    final dark = brightness == Brightness.dark;
    return <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? .42 : .13),
        blurRadius: 28,
        offset: const Offset(0, 10),
      ),
      BoxShadow(
        color: palette.gold.withValues(alpha: dark ? .06 : .04),
        blurRadius: 24,
        offset: const Offset(0, 6),
      ),
    ];
  }
}

/// Paints elevation outside the Material ink layer while keeping tap ripples.
class TradeXCardInk extends StatelessWidget {
  const TradeXCardInk({
    super.key,
    required this.decoration,
    this.padding,
    this.height,
    required this.child,
  });

  final BoxDecoration decoration;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TradeXCardShadowPainter(decoration, Directionality.of(context)),
      child: Ink(
        decoration: decoration.copyWith(boxShadow: const []),
        padding: padding,
        height: height,
        child: child,
      ),
    );
  }
}

class _TradeXCardShadowPainter extends CustomPainter {
  const _TradeXCardShadowPainter(this.decoration, this.direction);

  final BoxDecoration decoration;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final radius =
        decoration.borderRadius?.resolve(direction) ?? BorderRadius.zero;
    final Path cardShape;
    if (decoration.shape == BoxShape.circle) {
      cardShape = Path()
        ..addOval(
          Rect.fromCircle(
            center: bounds.center,
            radius: bounds.shortestSide / 2,
          ),
        );
    } else {
      cardShape = Path()..addRRect(radius.toRRect(bounds));
    }
    final painter = BoxDecoration(
      borderRadius: decoration.borderRadius,
      shape: decoration.shape,
      boxShadow: decoration.boxShadow,
    ).createBoxPainter();
    canvas.save();
    final shadowBounds = (decoration.boxShadow ?? const <BoxShadow>[]).fold(
      bounds,
      (area, shadow) => area.expandToInclude(
        bounds
            .shift(shadow.offset)
            .inflate(shadow.spreadRadius + shadow.blurRadius * 3),
      ),
    );
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(shadowBounds),
        cardShape,
      ),
    );
    painter.paint(
      canvas,
      Offset.zero,
      ImageConfiguration(size: size, textDirection: direction),
    );
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(_TradeXCardShadowPainter oldDelegate) =>
      decoration != oldDelegate.decoration ||
      direction != oldDelegate.direction;
}

extension TradeXThemeContext on BuildContext {
  TradeXPalette get palette => TradeXPalette.of(this);

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  TextStyle? get pageHeading => Theme.of(this).textTheme.headlineLarge;

  TextStyle? get pageSubheading => Theme.of(this).textTheme.bodySmall;

  TextStyle? get sectionHeading => Theme.of(this).textTheme.titleMedium;

  ButtonStyle get accentOutline => OutlinedButton.styleFrom(
    foregroundColor: palette.goldText,
    side: BorderSide(color: palette.gold),
  );

  ButtonStyle get dangerOutline => OutlinedButton.styleFrom(
    foregroundColor: palette.error,
    side: BorderSide(color: palette.error),
  );

  ButtonStyle get dangerButton => FilledButton.styleFrom(
    backgroundColor: palette.error,
    foregroundColor: Theme.of(this).colorScheme.onError,
  );

  ButtonStyle get dangerLink =>
      TextButton.styleFrom(foregroundColor: palette.error);

  ButtonStyle get compactLink => TextButton.styleFrom(
    foregroundColor: palette.goldText,
    padding: const EdgeInsets.symmetric(horizontal: TradeXSpacing.xxs),
    minimumSize: const Size(0, 36),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  ButtonStyle get surfaceIcon => IconButton.styleFrom(
    minimumSize: const Size.square(48),
    backgroundColor: palette.surfaceRaised,
    side: BorderSide(color: palette.border),
    shape: RoundedRectangleBorder(borderRadius: TradeXRadii.control),
  );

  ButtonStyle get accentIcon => IconButton.styleFrom(
    backgroundColor: palette.gold,
    foregroundColor: palette.primaryButtonText,
  );

  ButtonStyle get compactPrimary => FilledButton.styleFrom(
    minimumSize: const Size(0, TradeXStyle.compactButtonHeight),
  );

  ButtonStyle get compactWidePrimary =>
      FilledButton.styleFrom(minimumSize: const Size(100, 46));

  ButtonStyle get mediaPlayButton => accentIcon.copyWith(
    minimumSize: const WidgetStatePropertyAll(Size.square(58)),
  );

  ButtonStyle selectionButton(bool selected, {bool pill = false}) =>
      OutlinedButton.styleFrom(
        foregroundColor: selected
            ? palette.primaryButtonText
            : palette.primaryText,
        backgroundColor: selected ? palette.gold : palette.surfaceRaised,
        disabledForegroundColor: selected
            ? palette.primaryButtonText
            : palette.tertiaryText,
        disabledBackgroundColor: selected ? palette.gold : palette.surfaceMuted,
        side: BorderSide(color: selected ? palette.gold : palette.borderStrong),
        shape: pill ? const StadiumBorder() : null,
        padding: const EdgeInsets.symmetric(horizontal: TradeXSpacing.xs),
      );

  ButtonStyle get overlayAction => FilledButton.styleFrom(
    backgroundColor: Colors.transparent,
    disabledBackgroundColor: Colors.transparent,
    foregroundColor: palette.primaryButtonText,
    shadowColor: Colors.transparent,
  );

  ButtonStyle notificationPermissionButton(bool granted) => granted
      ? FilledButton.styleFrom(
          disabledBackgroundColor: palette.success.withValues(alpha: .16),
          disabledForegroundColor: palette.success,
        )
      : const ButtonStyle();

  ButtonStyle authenticationMethod({required bool primary}) => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size.fromHeight(TradeXStyle.authenticationButtonHeight),
    ),
    backgroundColor: WidgetStatePropertyAll(
      primary ? palette.gold : palette.goldSoft,
    ),
    foregroundColor: WidgetStatePropertyAll(
      primary ? palette.primaryButtonText : palette.goldText,
    ),
    side: WidgetStatePropertyAll(BorderSide(color: palette.borderStrong)),
    textStyle: WidgetStatePropertyAll(Theme.of(this).textTheme.labelLarge),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: TradeXRadii.control),
    ),
  );

  BoxDecoration cardDecoration({
    Color? accent,
    BorderRadius? corners,
    bool selected = false,
    bool muted = false,
  }) {
    final card = Theme.of(this).cardTheme;
    final shape = card.shape;
    final rounded = shape is RoundedRectangleBorder ? shape : null;
    final side = rounded?.side ?? BorderSide(color: palette.border);
    return BoxDecoration(
      color: selected
          ? palette.goldSoft
          : muted
          ? palette.surfaceMuted
          : card.color ?? palette.surface,
      borderRadius: corners ?? rounded?.borderRadius ?? TradeXRadii.card,
      border: Border.fromBorderSide(
        accent == null ? side : side.copyWith(color: accent),
      ),
      boxShadow: TradeXElevation.surface(
        brightness: Theme.of(this).brightness,
        palette: palette,
      ),
    );
  }
}
