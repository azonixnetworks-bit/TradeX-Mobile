import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/domain/app_platform.dart';
import '../../../core/theme/tradex_colors.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../domain/replay_bundle_manifest.dart';
import '../domain/replay_terminal_event.dart';
import 'bloc/replay_terminal_cubit.dart';

/// Phase 05.6: an isolated, VISUAL-ONLY local replay terminal inside TradeX.
/// Full Python TradeSimulator execution parity and authorized broker history
/// are NOT integrated: no virtual or real orders may be submitted here.
class ReplayTerminalScreen extends StatefulWidget {
  const ReplayTerminalScreen({super.key});

  @override
  State<ReplayTerminalScreen> createState() => _ReplayTerminalScreenState();
}

class _ReplayTerminalScreenState extends State<ReplayTerminalScreen>
    with WidgetsBindingObserver {
  static const _assetDir = 'assets/replay_terminal';
  late final ReplayTerminalCubit _cubit;
  WebViewController? _controller;
  bool _landscape = false;

  @override
  void initState() {
    super.initState();
    _cubit = ReplayTerminalCubit();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      final manifestText = await rootBundle.loadString(
        '$_assetDir/bundle_manifest.json',
      );
      final manifest = ReplayBundleManifest.parse(manifestText);
      if (!manifest.built) {
        if (!_cubit.isClosed) _cubit.missingBundle();
        return;
      }
      for (final entry in manifest.files) {
        final bytes = await rootBundle.load('$_assetDir/${entry.name}');
        final data = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
        if (sha256.convert(data).toString() != entry.sha256) {
          throw const FormatException('Replay chart asset integrity mismatch');
        }
      }
      if (!mounted) return;

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(TradeXColorTones.teal980Variant2)
        ..addJavaScriptChannel(
          'TradeXReplayChannel',
          onMessageReceived: (message) {
            if (!_cubit.isClosed) _cubit.receiveMessage(message.message);
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              final uri = Uri.tryParse(request.url);
              if (uri != null &&
                  uri.scheme == 'https' &&
                  <String>{
                    'tradingview.com',
                    'www.tradingview.com',
                  }.contains(uri.host)) {
                unawaited(
                  AppPlatformRegistry.current.launchExternal(uri.toString()),
                );
                return NavigationDecision.prevent;
              }
              final trustedLocal =
                  uri != null &&
                  ((uri.scheme == 'about' && uri.path == 'blank') ||
                      (uri.scheme == 'file' &&
                          uri.path.contains('/replay_terminal/')) ||
                      (uri.scheme == 'https' &&
                          uri.host == 'appassets.androidplatform.net' &&
                          uri.path.contains('/replay_terminal/')));
              return trustedLocal
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent;
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && !_cubit.isClosed) {
                _cubit.failed('The local replay chart could not be opened.');
              }
            },
          ),
        );
      setState(() => _controller = controller);
      await controller.loadFlutterAsset('$_assetDir/index.html');
      // A missing/failed JS bundle must not leave a permanent spinner.
      unawaited(
        Future<void>.delayed(const Duration(seconds: 20)).then((_) {
          if (mounted &&
              !_cubit.isClosed &&
              _cubit.state.phase == ReplayTerminalPhase.loading) {
            _cubit.failed(
              'Replay terminal did not complete its versioned handshake.',
            );
          }
        }),
      );
    } catch (_) {
      if (!_cubit.isClosed) {
        _cubit.failed(
          'Replay assets failed integrity or loading checks. '
          'Rebuild the terminal bundle and reinstall the app.',
        );
      }
    }
  }

  Future<void> _command(String type) async {
    final controller = _controller;
    if (controller == null || _cubit.state.phase != ReplayTerminalPhase.ready) {
      return;
    }
    final payload = ReplayTerminalEvent.encodeCommand(_cubit.nextCommand(type));
    try {
      // Commands contain only fixed enum names and server-independent IDs.
      await controller.runJavaScript('''
        (() => {
          const result = window.TradeXReplayTerminal?.send($payload);
          if (result && !result.ok) {
            window.TradeXReplayChannel?.postMessage(JSON.stringify({
              version: 1, type: 'COMMAND_ERROR', payload: {
                message: String(result.error || 'Command rejected').slice(0, 150)
              }
            }));
          }
        })();
      ''');
    } catch (_) {
      if (!_cubit.isClosed) _cubit.failed('Replay WebView command failed.');
    }
  }

  Future<void> _toggleOrientation() async {
    if (!mounted) return;
    final next = !_landscape;
    try {
      await SystemChrome.setPreferredOrientations(
        next
            ? const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const [DeviceOrientation.portraitUp],
      );
      if (next) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
      if (mounted) setState(() => _landscape = next);
    } catch (_) {
      // Orientation changes can be restricted by the operating system.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_command('PAUSE'));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_command('PAUSE'));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]),
    );
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<ReplayTerminalCubit, ReplayTerminalState>(
      builder: (context, state) {
        final isLandscape =
            MediaQuery.orientationOf(context) == Orientation.landscape;
        return Scaffold(
          appBar: isLandscape
              ? null
              : AppBar(
                  title: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TradeX Replay',
                        style: TextStyle(
                          fontSize: 17 * TradeXTypography.scale,
                          fontWeight: TradeXTypography.bold,
                        ),
                      ),
                      Text(
                        'XAUUSD · Visual-only demo',
                        style: TextStyle(
                          fontSize: TradeXTypography.caption,
                          color: TradeXColorTones.amber480,
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Pause replay',
                      icon: const Icon(Icons.pause_rounded),
                      onPressed: state.phase == ReplayTerminalPhase.ready
                          ? () => _command('PAUSE')
                          : null,
                    ),
                    IconButton(
                      tooltip: 'Rotate fullscreen',
                      icon: const Icon(Icons.screen_rotation_rounded),
                      onPressed: _toggleOrientation,
                    ),
                  ],
                ),
          body: SafeArea(
            child: Stack(
              children: [
                if (_controller != null &&
                    (state.phase == ReplayTerminalPhase.loading ||
                        state.phase == ReplayTerminalPhase.ready))
                  WebViewWidget(controller: _controller!),
                if (state.phase == ReplayTerminalPhase.loading)
                  const Center(
                    child: CircularProgressIndicator(
                      color: TradeXColorTones.amber480,
                    ),
                  ),
                if (state.phase == ReplayTerminalPhase.unavailable ||
                    state.phase == ReplayTerminalPhase.error)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: Container(
                        margin: const EdgeInsets.all(24),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: TradeXColorTones.slate920Variant2,
                          borderRadius: TradeXRadii.card,
                          border: Border.all(
                            color: TradeXColorTones.amber480.withValues(
                              alpha: .35,
                            ),
                          ),
                          boxShadow: TradeXElevation.surface(
                            brightness: Brightness.dark,
                            palette: context.palette,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.layers_clear_rounded,
                              color: TradeXColorTones.amber480,
                              size: 46,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Replay Terminal Unavailable',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19 * TradeXTypography.scale,
                                fontWeight: TradeXTypography.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.message ?? 'Chart assets are unavailable.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: TradeXColorTones.neutral250,
                                fontSize: 13 * TradeXTypography.scale,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No broker trades or virtual positions were changed.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: TradeXColorTones.amber390,
                                fontSize: TradeXTypography.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isLandscape)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: TradeXColorTones.slate920Alpha87,
                        borderRadius: BorderRadius.circular(TradeXRadii.xl),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Pause replay',
                            icon: const Icon(
                              Icons.pause_rounded,
                              color: TradeXColorTones.amber480,
                            ),
                            onPressed: state.phase == ReplayTerminalPhase.ready
                                ? () => _command('PAUSE')
                                : null,
                          ),
                          IconButton(
                            tooltip: 'Return to portrait',
                            icon: const Icon(
                              Icons.screen_rotation_rounded,
                              color: Colors.white,
                            ),
                            onPressed: _toggleOrientation,
                          ),
                          IconButton(
                            tooltip: 'Exit replay',
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar:
              isLandscape || state.phase != ReplayTerminalPhase.ready
              ? null
              : Container(
                  decoration: const BoxDecoration(
                    color: TradeXColorTones.slate940,
                    border: Border(
                      top: BorderSide(color: TradeXColorTones.neutral820),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.science_outlined,
                          color: TradeXColorTones.amber480,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            state.isSynthetic
                                ? 'SYNTHETIC DEMO · NO TRADES'
                                : 'UNVERIFIED DATA · NO TRADES',
                            style: const TextStyle(
                              color: TradeXColorTones.amber310,
                              fontSize: 10 * TradeXTypography.scale,
                            ),
                          ),
                        ),
                        Text(
                          state.timeframe,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: TradeXTypography.caption,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Step next M1 candle',
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            color: TradeXColorTones.amber480,
                          ),
                          onPressed: () => _command('STEP'),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    ),
  );
}
