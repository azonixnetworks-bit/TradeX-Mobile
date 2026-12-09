import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tradex_design_system.dart';
import 'market_asset_widget.dart';

class ScreenerInstrumentAvatar extends StatelessWidget {
  const ScreenerInstrumentAvatar({
    super.key,
    required this.market,
    required this.symbol,
    this.baseCurrency = '',
    this.quoteCurrency = '',
    this.logoUrl = '',
    this.size = 42,
  });

  final String market;
  final String symbol;
  final String baseCurrency;
  final String quoteCurrency;
  final String logoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (market == 'FOREX') {
      final pairSymbol = symbol.split(':').last;
      final pair = pairSymbol.startsWith('FRX')
          ? pairSymbol.substring(3)
          : pairSymbol;
      final parts = RegExp(r'^([A-Z]{3})[/_-]?([A-Z]{3})(?:$|[._-])')
          .firstMatch(pair);
      final currencyCode = RegExp(r'^[A-Z]{3}$');
      final base = currencyCode.hasMatch(baseCurrency)
          ? baseCurrency
          : parts?.group(1) ?? '';
      final counter = currencyCode.hasMatch(quoteCurrency)
          ? quoteCurrency
          : parts?.group(2) ?? '';
      if (base.isNotEmpty && counter.isNotEmpty) {
        return Semantics(
          image: true,
          label: '$base and $counter currency flags',
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  right: 0,
                  child: _FxFlagBadge(counter, size: size * 30 / 42),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  child: _FxFlagBadge(base, size: size * 30 / 42),
                ),
              ],
            ),
          ),
        );
      }
    }

    if (market == 'CRYPTO') {
      return MarketInstrumentAvatar(
        market: market,
        symbol: symbol,
        baseCurrency: baseCurrency,
        remoteUrl: logoUrl,
        size: size,
      );
    }

    final icon = switch (market) {
      'STOCKS' => Icons.apartment_rounded,
      'DERIV' => Icons.candlestick_chart_rounded,
      'COMMODITY' => Icons.inventory_2_outlined,
      'INDICES' => Icons.stacked_line_chart_rounded,
      _ => Icons.currency_exchange_rounded,
    };
    return MarketInstrumentAvatar(
      market: market,
      symbol: symbol,
      remoteUrl: logoUrl,
      size: size,
      fallback: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.palette.surfaceMuted,
        ),
        alignment: Alignment.center,
        child: symbol.startsWith('XAU')
            ? ClipOval(
                child: Image.asset(
                  'assets/market_assets/instruments/gold_xau_bullion.png',
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                ),
              )
            : Icon(icon, color: context.palette.goldText, size: size * 22 / 42),
      ),
    );
  }
}

class _FxFlagBadge extends StatelessWidget {
  const _FxFlagBadge(this.currency, {required this.size});

  final String currency;
  final double size;

  @override
  Widget build(BuildContext context) {
    // ISO currency prefixes identify the issuing territory for national
    // currencies. The euro has its own flag, and shared X-currencies use text.
    final country = switch (currency) {
      'EUR' => 'eu',
      _ when RegExp(r'^[A-WYZ][A-Z]{2}$').hasMatch(currency) =>
        currency.substring(0, 2).toLowerCase(),
      _ => '',
    };
    final fallback = Center(
      child: Text(
        currency,
        style: TextStyle(
          color: context.palette.primaryText,
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.palette.surfaceRaised,
        border: Border.all(color: context.palette.border),
      ),
      child: ClipOval(
        child: country.isEmpty
            ? fallback
            : SvgPicture.asset(
                'assets/market_assets/forex_flags/$country.svg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
