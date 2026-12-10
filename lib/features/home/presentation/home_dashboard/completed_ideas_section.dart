part of '../home_dashboard_screen.dart';

class _CompletedIdeasSection extends StatefulWidget {
  const _CompletedIdeasSection({required this.apiClient});

  final ApiGateway apiClient;

  @override
  State<_CompletedIdeasSection> createState() => _CompletedIdeasSectionState();
}

class _CompletedIdeasSectionState extends State<_CompletedIdeasSection> {
  late var _results = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final response = await widget.apiClient.getJson(
      '/api/public/trade-results',
    );
    final data = response['data'];
    if (data is! List) throw const FormatException('Invalid trade results');
    return data
        .whereType<Map<String, dynamic>>()
        .take(20)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Completed Ideas', style: context.sectionHeading),
      const SizedBox(height: 10),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _results,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final results = snapshot.data ?? const [];
          if (results.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: context.cardDecoration(),
              child: Column(
                children: [
                  Text(
                    snapshot.hasError
                        ? 'Completed ideas are temporarily unavailable.'
                        : 'No completed ideas have been published yet.',
                    textAlign: TextAlign.center,
                    style: context.pageSubheading,
                  ),
                  if (snapshot.hasError)
                    TextButton(
                      onPressed: () => setState(() => _results = _load()),
                      child: const Text('Try again'),
                    ),
                ],
              ),
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              key: const ValueKey('completed-ideas-carousel'),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < results.length; index++) ...[
                    if (index > 0) const SizedBox(width: 12),
                    SizedBox(
                      width: constraints.maxWidth,
                      child: _CompletedIdeaCard(result: results[index]),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ],
  );
}

class _CompletedIdeaCard extends StatelessWidget {
  const _CompletedIdeaCard({required this.result});

  final Map<String, dynamic> result;

  String _text(String field) => result[field]?.toString().trim() ?? '';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final symbol = _text('symbol');
    final title = _text('title');
    final outcome = _text('outcome');
    final actualEntry = _text('entry_price_actual');
    final entry = actualEntry.isNotEmpty
        ? actualEntry
        : [
            _text('entry_price_low'),
            _text('entry_price_high'),
          ].where((value) => value.isNotEmpty).toSet().join(' – ');
    final outcomeColor = switch (outcome) {
      'WIN' => palette.success,
      'LOSS' => Theme.of(context).colorScheme.error,
      _ => palette.gold,
    };
    final closedAt = DateTime.tryParse(_text('closed_at'))?.toLocal();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: context.cardDecoration(accent: palette.gold),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        _text('category'),
                        _text('timeframe'),
                      ].where((value) => value.isNotEmpty).join(' · '),
                      style: context.pageSubheading,
                    ),
                    Text(
                      '$symbol ${_text('direction')}'.trim(),
                      style: context.sectionHeading,
                    ),
                  ],
                ),
              ),
              if (outcome.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: outcomeColor.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    outcome == 'BREAKEVEN' ? 'Breakeven' : outcome,
                    style: TextStyle(
                      color: outcomeColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CompletedIdeaChart(
                  label: 'Before',
                  symbol: symbol,
                  source: _text('before_image_url'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompletedIdeaChart(
                  label: 'After',
                  symbol: symbol,
                  source: _text('after_image_url'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, value) in [
                ('Entry', entry),
                ('Stop', _text('stop_loss')),
                ('Close', _text('close_price')),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: context.pageSubheading),
                        Text(
                          value.isEmpty
                              ? '—'
                              : value.replaceFirstMapped(
                                  RegExp(r'(\.\d*?[1-9])0+$|\.0+$'),
                                  (match) => match.group(1) ?? '',
                                ),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (title.isNotEmpty && title != '$symbol ${_text('direction')}') ...[
            const SizedBox(height: 10),
            Text(title, style: Theme.of(context).textTheme.titleSmall),
          ],
          if (_text('result_note').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_text('result_note'), style: context.pageSubheading),
          ],
          if (closedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              MaterialLocalizations.of(context).formatMediumDate(closedAt),
              style: context.pageSubheading,
            ),
          ],
        ],
      ),
    );
  }
}

class _CompletedIdeaChart extends StatelessWidget {
  const _CompletedIdeaChart({
    required this.label,
    required this.symbol,
    required this.source,
  });

  final String label;
  final String symbol;
  final String source;

  @override
  Widget build(BuildContext context) {
    final parsed = source.isEmpty ? null : Uri.tryParse(source);
    final url = parsed == null
        ? null
        : Uri.parse(TradeXApiConfig.baseUrl).resolveUri(parsed);
    final imageUrl =
        url != null && (url.scheme == 'https' || url.scheme == 'http')
        ? url.toString()
        : null;
    final image = imageUrl == null
        ? const Icon(Icons.image_not_supported_outlined)
        : Image.network(
            imageUrl,
            fit: BoxFit.contain,
            semanticLabel: '$symbol $label chart',
            errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.image_not_supported_outlined),
          );

    return Material(
      color: context.palette.surfaceRaised,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: imageUrl == null
            ? null
            : () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => _CompletedIdeaChartViewer(
                    title: '$symbol $label chart',
                    imageUrl: imageUrl,
                  ),
                ),
              ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Center(child: image),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: context.pageSubheading),
                  if (imageUrl != null) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.zoom_in, size: 16),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletedIdeaChartViewer extends StatelessWidget {
  const _CompletedIdeaChartViewer({
    required this.title,
    required this.imageUrl,
  });

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      leading: IconButton(
        tooltip: 'Close chart',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close),
      ),
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, viewport) => InteractiveViewer(
          constrained: false,
          minScale: 1,
          maxScale: 5,
          child: SizedBox(
            width: viewport.maxWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: viewport.maxHeight),
              child: Center(
                child: Image.network(
                  imageUrl,
                  width: viewport.maxWidth,
                  fit: BoxFit.fitWidth,
                  semanticLabel: title,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const CircularProgressIndicator(),
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('Chart could not be loaded.'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
