import 'package:flutter/material.dart';

import '../coop_assets.dart';
import '../lanes/trace.dart';
import 'feather_button.dart';

/// No-connection screen. Full-bleed artwork with a single Retry button
/// horizontally centered. Retry rebuilds whatever screen the caller
/// supplies via [onRetryBuild].
///
/// No `SafeArea` — same rationale as the nudge prompt: the button must
/// stay centered on the horizontal axis regardless of camera cutouts,
/// and the artwork already keeps content inside a painted frame.
class LostSignalStage extends StatefulWidget {
  const LostSignalStage({super.key, required this.onRetryBuild});

  final WidgetBuilder onRetryBuild;

  @override
  State<LostSignalStage> createState() => _LostSignalStageState();
}

class _LostSignalStageState extends State<LostSignalStage> {
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    Trace.screen('offline');
  }

  Future<void> _retry() async {
    if (_pending) return;
    Trace.event('offline_retry');
    setState(() => _pending = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.onRetryBuild),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? CoopAssets.horizontalNoWifi
        : CoopAssets.verticalNoWifi;

    // Portrait button ≈ 70% width, landscape ≈ 35% width — matches the
    // proportions in pitfalls §18 so nothing overlaps the painted icon.
    final double buttonWidth =
        landscape ? size.width * 0.35 : size.width * 0.7;

    return Scaffold(
      backgroundColor: const Color(0xFFF4C542),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFFF4C542)),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.09 : 0.08),
            child: Center(
              child: _pending
                  ? const SizedBox(
                      width: 44,
                      height: 44,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFFF29B1E),
                        ),
                      ),
                    )
                  : FeatherButton(
                      label: 'RETRY',
                      width: buttonWidth,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
