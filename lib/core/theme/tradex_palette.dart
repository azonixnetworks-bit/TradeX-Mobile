import 'package:flutter/material.dart';

import 'tradex_colors.dart';

/// Semantic TradeX colors resolved from the active light or dark theme.
@immutable
class TradeXPalette extends ThemeExtension<TradeXPalette> {
  const TradeXPalette({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceMuted,
    required this.primaryText,
    required this.secondaryText,
    required this.tertiaryText,
    required this.border,
    required this.borderStrong,
    required this.gold,
    required this.goldText,
    required this.goldSoft,
    required this.success,
    required this.error,
    required this.warning,
    required this.navBackground,
    required this.primaryButtonText,
  });

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceMuted;
  final Color primaryText;
  final Color secondaryText;
  final Color tertiaryText;
  final Color border;
  final Color borderStrong;
  final Color gold;
  final Color goldText;
  final Color goldSoft;
  final Color success;
  final Color error;
  final Color warning;
  final Color navBackground;
  final Color primaryButtonText;

  static const light = TradeXPalette(
    background: TradeXLightColors.background,
    surface: TradeXLightColors.surface,
    surfaceRaised: TradeXLightColors.surfaceRaised,
    surfaceMuted: TradeXLightColors.surfaceMuted,
    primaryText: TradeXLightColors.primaryText,
    secondaryText: TradeXLightColors.secondaryText,
    tertiaryText: TradeXLightColors.tertiaryText,
    border: TradeXLightColors.border,
    borderStrong: TradeXLightColors.borderStrong,
    gold: TradeXColors.gold,
    goldText: TradeXColors.goldDeep,
    goldSoft: TradeXLightColors.goldSoft,
    success: TradeXLightColors.success,
    error: TradeXLightColors.error,
    warning: TradeXLightColors.warning,
    navBackground: TradeXLightColors.navBackground,
    primaryButtonText: TradeXLightColors.primaryButtonText,
  );

  static const dark = TradeXPalette(
    background: Color(0xFF080909),
    surface: Color(0xFF121414),
    surfaceRaised: Color(0xFF1B1E1E),
    surfaceMuted: Color(0xFF242828),
    primaryText: Color(0xFFFFFFFF),
    secondaryText: Color(0xFFE2E4E4),
    tertiaryText: Color(0xFFAEB3B3),
    border: Color(0xFF303535),
    borderStrong: Color(0xFF565D5D),
    gold: Color(0xFFFFC84B),
    goldText: Color(0xFFFFD36D),
    goldSoft: Color(0xFF3D3016),
    success: TradeXColors.success,
    error: TradeXColors.error,
    warning: TradeXColors.warning,
    navBackground: Color(0xFF111313),
    primaryButtonText: Colors.black,
  );

  static TradeXPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<TradeXPalette>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  TradeXPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceMuted,
    Color? primaryText,
    Color? secondaryText,
    Color? tertiaryText,
    Color? border,
    Color? borderStrong,
    Color? gold,
    Color? goldText,
    Color? goldSoft,
    Color? success,
    Color? error,
    Color? warning,
    Color? navBackground,
    Color? primaryButtonText,
  }) {
    return TradeXPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      tertiaryText: tertiaryText ?? this.tertiaryText,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      gold: gold ?? this.gold,
      goldText: goldText ?? this.goldText,
      goldSoft: goldSoft ?? this.goldSoft,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      navBackground: navBackground ?? this.navBackground,
      primaryButtonText: primaryButtonText ?? this.primaryButtonText,
    );
  }

  @override
  TradeXPalette lerp(TradeXPalette? other, double t) {
    if (other == null) return this;
    return TradeXPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      tertiaryText: Color.lerp(tertiaryText, other.tertiaryText, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldText: Color.lerp(goldText, other.goldText, t)!,
      goldSoft: Color.lerp(goldSoft, other.goldSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
      primaryButtonText: Color.lerp(
        primaryButtonText,
        other.primaryButtonText,
        t,
      )!,
    );
  }
}
