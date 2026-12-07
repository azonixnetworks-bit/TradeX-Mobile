import 'package:flutter/material.dart';

/// Edit these values to tune the shared app controls and cards.
abstract final class TradeXStyle {
  static const double buttonHeight = 52;
  static const double compactButtonHeight = 44;
  static const double authenticationButtonHeight = 64;
  static const double cardBorderWidth = 1;
  static const double cardElevation = 4;
  static const double lightCardShadowOpacity = .15;
  static const double darkCardShadowOpacity = .34;
  static const double cardContactShadowBlur = 6;
  static const double cardAmbientShadowBlur = 22;
  static const double cardAmbientShadowOffset = 9;
}

abstract final class TradeXTypography {
  static const scale = 1.0;
  static const light = FontWeight.w300;
  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const semibold = FontWeight.w600;
  static const bold = FontWeight.w700;
  static const extraBold = FontWeight.w800;
  static const black = FontWeight.w900;
  static const double caption = 11 * scale;
  static const double bodySmall = 12 * scale;
  static const double bodyMedium = 14 * scale;
  static const double titleMedium = 16 * scale;
  static const double titleLarge = 20 * scale;
  static const double headlineSmall = 22 * scale;
  static const double headlineMedium = 26 * scale;
  static const double headlineLarge = 30 * scale;
  static const double displaySmall = 36 * scale;
}

/// Shared visual tokens for the TradeX product surface.
///
/// Keeping these values in one place prevents feature screens from drifting
/// into slightly different spacing, corner radius and motion conventions.
abstract final class TradeXSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  static const EdgeInsets screen = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets card = EdgeInsets.all(md);
}

abstract final class TradeXRadii {
  static const scale = 1.0;
  static const double xs = 8 * scale;
  static const double sm = 12 * scale;
  static const double md = 16 * scale;
  static const double lg = 20 * scale;
  static const double xl = 24 * scale;
  static const double pill = 999;

  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius control = BorderRadius.all(Radius.circular(md));
  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(xl),
  );
}

abstract final class TradeXMotion {
  static const Duration quick = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration deliberate = Duration(milliseconds: 360);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;
}

abstract final class TradeXColors {
  // Legacy compile-time tokens retained for widgets that have not yet moved to
  // TradeXPalette. These mirror the clean graphite dark theme.
  static const Color background = Color(0xFF080D13);
  static const Color backgroundSoft = Color(0xFF0D141D);

  static const Color surface = Color(0xFF111923);
  static const Color surfaceRaised = Color(0xFF17222E);
  static const Color surfaceMuted = Color(0xFF0D141D);

  static const Color gold = Color(0xFFD7B24A);
  static const Color goldBright = Color(0xFFE9C96D);
  static const Color goldSoft = Color(0xFF302815);
  static const Color goldDeep = Color(0xFF76550D);

  static const Color primaryText = Color(0xFFF5F7FA);
  static const Color secondaryText = Color(0xFFADB7C5);
  static const Color tertiaryText = Color(0xFF8793A4);

  static const Color border = Color(0xFF24303F);
  static const Color borderStrong = Color(0xFF38485C);

  static const Color success = Color(0xFF4AD6A3);
  static const Color error = Color(0xFFFF7B7B);
  static const Color warning = Color(0xFFE8C16A);
}

/// Compile-time light palette tokens for the theme and legacy const widgets.
abstract final class TradeXLightColors {
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceRaised = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFEEF1F5);
  static const Color primaryText = Color(0xFF101828);
  static const Color secondaryText = Color(0xFF5D6878);
  static const Color tertiaryText = Color(0xFF7B8493);
  static const Color border = Color(0xFFE3E7ED);
  static const Color borderStrong = Color(0xFFD2D8E1);
  static const Color goldSoft = Color(0xFFF7EFD8);
  static const Color success = Color(0xFF067A55);
  static const Color error = Color(0xFFB42318);
  static const Color warning = Color(0xFF946200);
  static const Color navBackground = Color(0xFFFFFFFF);
  static const Color primaryButtonText = Color(0xFF12100A);
}

/// Reusable luxury finishes. Keep gradients limited to hero surfaces,
/// selected states and primary CTAs rather than every card.
abstract final class TradeXGradients {
  static const LinearGradient primaryGold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF9B7327),
      TradeXColors.gold,
      TradeXColors.goldBright,
      TradeXColors.gold,
    ],
    stops: [0.0, 0.33, 0.62, 1.0],
  );

  static const LinearGradient darkCard = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [TradeXColors.surfaceRaised, TradeXColors.surface],
  );

  static const LinearGradient selectedCard = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B2515), TradeXColors.surfaceRaised],
  );
}

/// Fixed tones for illustration, chart chrome and feature-specific accents.
/// Use the semantic light and dark palettes for ordinary app surfaces.
abstract final class TradeXColorTones {
  static const amber10 = Color(0xFFFFFEFB);
  static const amber100 = Color(0xFFF8EDD5);
  static const amber110 = Color(0xFFFFF1C7);
  static const amber120 = Color(0xFFFFEFC3);
  static const amber130 = Color(0xFFF5E7C8);
  static const amber160Alpha31 = Color(0x50F9E4B1);
  static const amber180 = Color(0xFFD6D3CA);
  static const amber190 = Color(0xFFFFE5A0);
  static const amber20 = Color(0xFFFFFCF5);
  static const amber200Variant1 = Color(0xFFE9DDAE);
  static const amber200Variant2 = Color(0xFFFFE39A);
  static const amber200Variant3 = Color(0xFFFFE69B);
  static const amber220 = Color(0xFFFFE58E);
  static const amber270 = Color(0xFFFFDE73);
  static const amber290Variant1 = Color(0xFFFFD66B);
  static const amber290Variant2 = Color(0xFFFFDA69);
  static const amber30 = Color(0xFFFFFBF2);
  static const amber300 = Color(0xFFFFDE67);
  static const amber310 = Color(0xFFE6C878);
  static const amber320Variant1 = Color(0xFFE8C574);
  static const amber320Variant2 = Color(0xFFFFD25A);
  static const amber320Variant3 = Color(0xFFFFD45B);
  static const amber320Variant4 = Color(0xFFFFD45C);
  static const amber320Variant5 = Color(0xFFFFD55C);
  static const amber350Variant1 = Color(0xFFE6BF66);
  static const amber350Variant2 = Color(0xFFFFD34D);
  static const amber360 = Color(0xFFE4BD61);
  static const amber370 = Color(0xFFF0BE50);
  static const amber380 = Color(0xFFD6B767);
  static const amber380Alpha10Variant1 = Color(0x19FFC83D);
  static const amber380Alpha10Variant2 = Color(0x1AFFC83D);
  static const amber380Alpha16 = Color(0x28FFC83D);
  static const amber390 = Color(0xFFE0BA59);
  static const amber390Alpha30 = Color(0x4CFFC638);
  static const amber40Variant1 = Color(0xFFFAF8F1);
  static const amber40Variant2 = Color(0xFFFBF6EE);
  static const amber40Variant3 = Color(0xFFFBF8F0);
  static const amber40Variant4 = Color(0xFFFFF9E9);
  static const amber400 = Color(0xFFFFCC35);
  static const amber410Variant1 = Color(0xFFD8B454);
  static const amber410Variant2 = Color(0xFFF7BE37);
  static const amber410Alpha0 = Color(0x00FFBD2E);
  static const amber420 = Color(0xFFFFA928);
  static const amber430 = Color(0xFFF6BD2C);
  static const amber430Alpha40 = Color(0x66D8AA4B);
  static const amber440Variant1 = Color(0xFFDAAA45);
  static const amber440Variant2 = Color(0xFFE0B540);
  static const amber440Variant3 = Color(0xFFE0B93F);
  static const amber440Variant4 = Color(0xFFE2B53A);
  static const amber460 = Color(0xFFFFB913);
  static const amber470 = Color(0xFFD6A23A);
  static const amber480 = Color(0xFFD4AF37);
  static const amber480Alpha0 = Color(0x00D4AF37);
  static const amber480Alpha33 = Color(0x55D4AF37);
  static const amber480Alpha40 = Color(0x66D4AF37);
  static const amber490 = Color(0xFFDDA726);
  static const amber50 = Color(0xFFFFF8E8);
  static const amber510 = Color(0xFFE0A51C);
  static const amber520Variant1 = Color(0xFFD39A20);
  static const amber520Variant2 = Color(0xFFD3A122);
  static const amber520Variant3 = Color(0xFFD6A721);
  static const amber520Variant4 = Color(0xFFD79D20);
  static const amber520Variant5 = Color(0xFFD7A11C);
  static const amber530 = Color(0xFFF0A900);
  static const amber540Variant1 = Color(0xFFD4A017);
  static const amber540Variant2 = Color(0xFFD5A017);
  static const amber540Variant3 = Color(0xFFE9A400);
  static const amber570Variant1 = Color(0xFFB98B20);
  static const amber570Variant2 = Color(0xFFC39319);
  static const amber580Variant1 = Color(0xFFB7831E);
  static const amber580Variant2 = Color(0xFFB98A1C);
  static const amber580Variant3 = Color(0xFFC28D12);
  static const amber580Variant4 = Color(0xFFD79500);
  static const amber580Variant5 = Color(0xFFD79B00);
  static const amber610 = Color(0xFFB77A10);
  static const amber630Variant1 = Color(0xFFB57A0A);
  static const amber630Variant2 = Color(0xFFB77805);
  static const amber630Variant3 = Color(0xFFB77A08);
  static const amber630Variant4 = Color(0xFFB87A05);
  static const amber640Variant1 = Color(0xFF9B681E);
  static const amber640Variant2 = Color(0xFFB77D00);
  static const amber670 = Color(0xFF9A7110);
  static const amber680Variant1 = Color(0xFF87601B);
  static const amber680Variant2 = Color(0xFF906411);
  static const amber680Variant3 = Color(0xFF9B6A09);
  static const amber690 = Color(0xFF8B5C12);
  static const amber700Variant1 = Color(0xFF8A6711);
  static const amber700Variant2 = Color(0xFF8E620D);
  static const amber720 = Color(0xFF916100);
  static const amber730Variant1 = Color(0xFF8A6200);
  static const amber730Variant2 = Color(0xFF8B5C00);
  static const amber750 = Color(0xFF7A5905);
  static const amber850Variant1 = Color(0xFF352A15);
  static const amber850Variant2 = Color(0xFF362B16);
  static const amber860 = Color(0xFF292720);
  static const amber860Alpha69 = Color(0xB13B270A);
  static const amber890Variant1 = Color(0xFF2A210C);
  static const amber890Variant2 = Color(0xFF2D230B);
  static const amber890Variant3 = Color(0xFF30240A);
  static const amber900 = Color(0xFF2D2108);
  static const amber920Alpha90 = Color(0xE6221805);
  static const amber940Variant1 = Color(0xFF171308);
  static const amber940Variant2 = Color(0xFF17130A);
  static const amber950 = Color(0xFF171004);
  static const blue110 = Color(0xFFD9E4EF);
  static const blue190 = Color(0xFFA8C7F7);
  static const blue20 = Color(0xFFF9FAFC);
  static const blue240 = Color(0xFFAFC0D5);
  static const blue260 = Color(0xFF7CB9FF);
  static const blue330 = Color(0xFF58A6FF);
  static const blue350Variant1 = Color(0xFF4EA4FF);
  static const blue350Variant2 = Color(0xFF514BFF);
  static const blue370 = Color(0xFF437BFF);
  static const blue390 = Color(0xFF4285F4);
  static const blue410 = Color(0xFF2E8BFF);
  static const blue430Variant1 = Color(0xFF248EFF);
  static const blue430Variant2 = Color(0xFF2499FF);
  static const blue440Alpha21 = Color(0x351E88FF);
  static const blue540 = Color(0xFF175CD3);
  static const blue610Alpha0 = Color(0x001262B6);
  static const blue750 = Color(0xFF2A4054);
  static const blue790 = Color(0xFF213149);
  static const blue810Variant1 = Color(0xFF172E49);
  static const blue810Variant2 = Color(0xFF1D3042);
  static const blue830 = Color(0xFF1B2D3E);
  static const blue840 = Color(0xFF18213A);
  static const blue860Variant1 = Color(0xFF09213E);
  static const blue860Variant2 = Color(0xFF182230);
  static const blue870Variant1 = Color(0xFF0A2038);
  static const blue870Variant2 = Color(0xFF0B2236);
  static const blue870Alpha9 = Color(0x160E1B32);
  static const blue890Variant1 = Color(0xFF101827);
  static const blue890Variant2 = Color(0xFF111827);
  static const blue90Variant1 = Color(0xFFDCE8F2);
  static const blue90Variant2 = Color(0xFFDCE8F5);
  static const blue900Variant1 = Color(0xFF0A192A);
  static const blue900Variant2 = Color(0xFF101925);
  static const blue900Variant3 = Color(0xFF111B23);
  static const blue910Variant1 = Color(0xFF06182A);
  static const blue910Variant2 = Color(0xFF091726);
  static const blue910Variant3 = Color(0xFF0C1420);
  static const blue920Variant1 = Color(0xFF031225);
  static const blue920Variant2 = Color(0xFF071321);
  static const blue920Variant3 = Color(0xFF071421);
  static const blue920Variant4 = Color(0xFF091522);
  static const blue930Variant1 = Color(0xFF06111D);
  static const blue930Variant2 = Color(0xFF0B1017);
  static const blue930Alpha95 = Color(0xF208111A);
  static const blue940Variant1 = Color(0xFF090F14);
  static const blue940Variant2 = Color(0xFF0A1015);
  static const blue940Alpha84 = Color(0xD50A1116);
  static const blue960 = Color(0xFF020A12);
  static const cyan390 = Color(0xFF39B9FF);
  static const cyan510 = Color(0xFF229ED9);
  static const cyan520Variant1 = Color(0xFF00DDF3);
  static const cyan520Variant2 = Color(0xFF18CEDC);
  static const green510 = Color(0xFF25D366);
  static const neutral0Alpha33 = Color(0x55FFFFFF);
  static const neutral0Alpha75 = Color(0xBFFFFFFF);
  static const neutral0Alpha94 = Color(0xEFFFFFFF);
  static const neutral0Alpha97 = Color(0xF7FFFFFF);
  static const neutral1000Alpha16 = Color(0x29000000);
  static const neutral1000Alpha20 = Color(0x33000000);
  static const neutral1000Alpha40 = Color(0x66000000);
  static const neutral1000Alpha85 = Color(0xD9000000);
  static const neutral250 = Color(0xFFBDC4B9);
  static const neutral540 = Color(0xFF6B7280);
  static const neutral550 = Color(0xFF747474);
  static const neutral570 = Color(0xFF6E6E6E);
  static const neutral590Variant1 = Color(0xFF5F6870);
  static const neutral590Variant2 = Color(0xFF686868);
  static const neutral750 = Color(0xFF3B3D42);
  static const neutral800 = Color(0xFF303238);
  static const neutral820 = Color(0xFF2B332F);
  static const neutral90 = Color(0xFFE8E8E8);
  static const neutral910 = Color(0xFF171717);
  static const neutral970Alpha94 = Color(0xF0080909);
  static const orange500 = Color(0xFFFF7A00);
  static const red190 = Color(0xFFFF9DA8);
  static const red260 = Color(0xFFFF7A7A);
  static const red270Variant1 = Color(0xFFFF7474);
  static const red270Variant2 = Color(0xFFFF7575);
  static const red270Alpha13 = Color(0x22FF7575);
  static const red270Alpha20 = Color(0x33FF7575);
  static const red280 = Color(0xFFFF7272);
  static const red310Variant1 = Color(0xFFFF626B);
  static const red310Variant2 = Color(0xFFFF6374);
  static const red320 = Color(0xFFFF5D5D);
  static const red330 = Color(0xFFFF5575);
  static const red340Variant1 = Color(0xFFFF535D);
  static const red340Variant2 = Color(0xFFFF5A54);
  static const red350 = Color(0xFFFF4D58);
  static const red360 = Color(0xFFFF4869);
  static const red430 = Color(0xFFE63F65);
  static const red450 = Color(0xFFE53935);
  static const red490 = Color(0xFFD32F2F);
  static const red570 = Color(0xFFBC2026);
  static const red670 = Color(0xFF8B1E2D);
  static const red700 = Color(0xFF7A2034);
  static const red810 = Color(0xFF402123);
  static const slate170 = Color(0xFFC7D1DF);
  static const slate220 = Color(0xFFB8C7D8);
  static const slate270 = Color(0xFFAAB6CA);
  static const slate290 = Color(0xFFA9B3C2);
  static const slate340 = Color(0xFF9BA8B8);
  static const slate350Variant1 = Color(0xFF8FA5BA);
  static const slate350Variant2 = Color(0xFF98A2B3);
  static const slate370 = Color(0xFF8BA1B6);
  static const slate40Variant1 = Color(0xFFF2F4F8);
  static const slate40Variant2 = Color(0xFFF4F6F8);
  static const slate400 = Color(0xFF8B96A6);
  static const slate420 = Color(0xFF8491A3);
  static const slate460 = Color(0xFF6F84A3);
  static const slate530 = Color(0xFF6C7482);
  static const slate540 = Color(0xFF667085);
  static const slate550 = Color(0xFF68717F);
  static const slate570 = Color(0xFF587083);
  static const slate660 = Color(0xFF4B5261);
  static const slate690 = Color(0xFF395064);
  static const slate730Variant1 = Color(0xFF334957);
  static const slate730Variant2 = Color(0xFF344054);
  static const slate750 = Color(0xFF383E49);
  static const slate790 = Color(0xFF293342);
  static const slate80 = Color(0xFFE7E9EE);
  static const slate850 = Color(0xFF1B2633);
  static const slate860Alpha90 = Color(0xE61B242B);
  static const slate880 = Color(0xFF151D27);
  static const slate900 = Color(0xFF111820);
  static const slate910 = Color(0xFF11151B);
  static const slate920Variant1 = Color(0xFF0F1915);
  static const slate920Variant2 = Color(0xFF111614);
  static const slate920Alpha50 = Color(0x80101818);
  static const slate920Alpha70 = Color(0xB3111615);
  static const slate920Alpha87 = Color(0xDD111614);
  static const slate930Alpha83 = Color(0xD3111515);
  static const slate940 = Color(0xFF0D1110);
  static const slate950 = Color(0xFF0A100E);
  static const slate960 = Color(0xFF080B0A);
  static const teal230 = Color(0xFF8CFFE1);
  static const teal310 = Color(0xFF76E8B9);
  static const teal380 = Color(0xFF5CE2AE);
  static const teal440 = Color(0xFF49D6A2);
  static const teal440Alpha27 = Color(0x4449D6A2);
  static const teal440Alpha7 = Color(0x1149D6A2);
  static const teal450Variant1 = Color(0xFF42D7A4);
  static const teal450Variant2 = Color(0xFF45D6A8);
  static const teal480Variant1 = Color(0xFF35D39A);
  static const teal480Variant2 = Color(0xFF35D49A);
  static const teal510Variant1 = Color(0xFF20D889);
  static const teal510Variant2 = Color(0xFF20D8A0);
  static const teal530Variant1 = Color(0xFF18D77A);
  static const teal530Variant2 = Color(0xFF19D6A3);
  static const teal540 = Color(0xFF08E493);
  static const teal550Variant1 = Color(0xFF00E6A5);
  static const teal550Variant2 = Color(0xFF20C7A1);
  static const teal580 = Color(0xFF20B486);
  static const teal640 = Color(0xFF00B985);
  static const teal700 = Color(0xFF16834A);
  static const teal720 = Color(0xFF167A4A);
  static const teal740 = Color(0xFF087E62);
  static const teal790 = Color(0xFF234A37);
  static const teal850 = Color(0xFF103A2D);
  static const teal860 = Color(0xFF12372C);
  static const teal910 = Color(0xFF131A16);
  static const teal980Variant1 = Color(0xFF020806);
  static const teal980Variant2 = Color(0xFF050706);
  static const violet230Variant1 = Color(0xFFB98CFF);
  static const violet230Variant2 = Color(0xFFC98CFF);
  static const violet240 = Color(0xFFE186FF);
  static const violet290 = Color(0xFF9B6BFF);
  static const violet350Variant1 = Color(0xFFA94BFF);
  static const violet350Variant2 = Color(0xFFC34DFF);
  static const violet430 = Color(0xFF7624FF);
  static const violet800 = Color(0xFF342044);
  static const violet850 = Color(0xFF2B1733);
  static const yellow10 = Color(0xFFFFFEFA);
  static const yellow160 = Color(0xFFFFF1AD);
  static const yellow290 = Color(0xFFFFE26B);
  static const yellow30 = Color(0xFFFAF9F5);
  static const yellow950 = Color(0xFF11100B);
  static const yellow960 = Color(0xFF0B0B08);
}
