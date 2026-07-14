import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/assets.dart';
import 'main_menu_screen.dart';

/// Splash screen that supports both portrait and landscape orientations and
/// visualises the real asset-loading / engine initialisation progress via
/// a left-to-right progress bar plus an animated "Loading..." caption.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  double _progress = 0.0;
  int _dotCount = 1;
  Timer? _dotTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _dotTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (!mounted) return;
      setState(() {
        _dotCount = _dotCount % 3 + 1;
      });
    });
    // Kick off after first frame so we can safely call precacheImage.
    WidgetsBinding.instance.addPostFrameCallback((_) => _runInit());
  }

  Future<void> _runInit() async {
    final List<String> assets = GameAssets.allImages;
    // Reserve two "virtual" steps for post-load work + minimum splash time.
    final int totalSteps = assets.length + 2;
    int done = 0;

    void bump() {
      done += 1;
      if (!mounted) return;
      setState(() {
        _progress = done / totalSteps;
      });
    }

    // Precache each image. Errors here shouldn't crash the app - they'll be
    // handled gracefully by placeholder logic later.
    for (final String path in assets) {
      if (!mounted) return;
      try {
        // ignore: use_build_context_synchronously
        await precacheImage(AssetImage(path), context);
      } catch (_) {
        // Ignore individual asset failures; the game will draw placeholders.
      }
      // Small delay so the bar is smooth even on very fast devices.
      await Future<void>.delayed(const Duration(milliseconds: 40));
      bump();
    }

    // Wait for the framework to be fully idle (a proxy for "engine ready").
    await WidgetsBinding.instance.endOfFrame;
    bump();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    bump();

    if (!mounted || _navigated) return;
    _navigated = true;
    // Now that the game is fully ready we can lock to portrait for gameplay.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const MainMenuScreen(),
        transitionsBuilder: (_, Animation<double> anim, __, Widget child) {
          return FadeTransition(opacity: anim, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _dotTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool isPortrait = orientation == Orientation.portrait;
          final String bg = isPortrait
              ? GameAssets.verticalLoading
              : GameAssets.horizontalLoading;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                bg,
                fit: BoxFit.cover,
                errorBuilder:
                    (BuildContext context, Object error, StackTrace? stack) {
                  return Container(color: const Color(0xFFF4C542));
                },
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: isPortrait ? 80 : 32,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LoadingCaption(dotCount: _dotCount),
                    const SizedBox(height: 14),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isPortrait ? 48 : 120,
                      ),
                      child: _ProgressBar(progress: _progress),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${(_progress * 100).clamp(0, 100).toInt()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        shadows: <Shadow>[
                          Shadow(
                            color: Colors.black54,
                            blurRadius: 4,
                            offset: Offset(1, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingCaption extends StatelessWidget {
  const _LoadingCaption({required this.dotCount});
  final int dotCount;

  @override
  Widget build(BuildContext context) {
    final String dots = '.' * dotCount;
    return Text(
      'Loading$dots',
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: 22,
        letterSpacing: 1.1,
        shadows: <Shadow>[
          Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(2, 2)),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 22,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          border: Border.all(color: Colors.white, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: progress.clamp(0.0, 1.0),
            heightFactor: 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[
                    Color(0xFFFFE066),
                    Color(0xFFF4A62A),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
