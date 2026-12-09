part of '../crypto_market_screen.dart';

class _ScreenerInstrumentAvatar extends StatelessWidget {
  const _ScreenerInstrumentAvatar({required this.market, required this.quote});

  final String market;
  final MarketScreenerQuote quote;
  static const _size = 42.0;

  @override
  Widget build(BuildContext context) {
    if (market == 'FOREX') {
      final symbol = quote.symbol.split(':').last;
      final pair = symbol.startsWith('FRX') ? symbol.substring(3) : symbol;
      final parts = RegExp(r'^([A-Z]{3})[/_-]?([A-Z]{3})(?:$|[._-])')
          .firstMatch(pair);
      final currencyCode = RegExp(r'^[A-Z]{3}$');
      final base = currencyCode.hasMatch(quote.baseCurrency)
          ? quote.baseCurrency
          : parts?.group(1) ?? '';
      final counter = currencyCode.hasMatch(quote.quoteCurrency)
          ? quote.quoteCurrency
          : parts?.group(2) ?? '';
      if (base.isNotEmpty && counter.isNotEmpty) {
        return Semantics(
          image: true,
          label: '$base and $counter currency flags',
          child: SizedBox.square(
            dimension: _size,
            child: Stack(
              children: [
                Positioned(top: 0, right: 0, child: _FxFlagBadge(counter)),
                Positioned(bottom: 0, left: 0, child: _FxFlagBadge(base)),
              ],
            ),
          ),
        );
      }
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
      symbol: quote.symbol,
      remoteUrl: quote.logoUrl,
      size: _size,
      fallback: Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.palette.surfaceMuted,
        ),
        alignment: Alignment.center,
        child: quote.symbol.startsWith('XAU')
            ? ClipOval(
                child: Image.asset(
                  'assets/market_assets/instruments/gold_xau_bullion.png',
                  width: _size,
                  height: _size,
                  fit: BoxFit.cover,
                ),
              )
            : Icon(icon, color: context.palette.goldText, size: 22),
      ),
    );
  }
}

class _FxFlagBadge extends StatelessWidget {
  const _FxFlagBadge(this.currency);

  final String currency;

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
      width: 30,
      height: 30,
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
