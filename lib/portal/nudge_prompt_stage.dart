import 'package:flutter/material.dart';

import '../coop_assets.dart';
import '../lanes/beacon_relay.dart';
import '../lanes/locker.dart';
import '../lanes/pulse_guard.dart';
import '../lanes/trace.dart';
import '../setup/run_profile.dart';
import 'feather_button.dart';
import 'portal_stage.dart';

/// Push opt-in promo shown once before the WebView opens. Accept fires
/// the OS permission dialog; Skip arms a 3-day cooldown. Either way we
/// forward to the WebView.
///
/// NOTE: No `SafeArea` on this screen and the Accept / Skip buttons are
/// horizontally centered with a `Center` widget in a full-width row.
/// The artwork already accounts for camera cutouts, and centering the
/// buttons here matches the design so nothing looks skewed relative to
/// the illustrated sign in the background.
class NudgePromptStage extends StatefulWidget {
  const NudgePromptStage({
    super.key,
    required this.locker,
    required this.relay,
    required this.pulse,
    required this.destinationLink,
  });

  final Locker locker;
  final BeaconRelay relay;
  final PulseGuard pulse;
  final String destinationLink;

  @override
  State<NudgePromptStage> createState() => _NudgePromptStageState();
}

class _NudgePromptStageState extends State<NudgePromptStage> {
  @override
  void initState() {
    super.initState();
    Trace.screen('push_invite');
  }

  Future<void> _accept() async {
    Trace.event('push_invite_accept');
    final bool granted = await widget.relay.askPermission();
    // Report the REAL OS dialog result (do not re-read the locker — the
    // flag is only stamped after the callback resolves).
    Trace.tag('notif_permission', granted ? 'granted' : 'denied');
    Trace.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.locker.saveNudgeCooldown(_cooldownTarget());
    }
    if (mounted) _forward();
  }

  Future<void> _skip() async {
    Trace.event('push_invite_skip');
    Trace.tag('notif_permission', 'skipped');
    await widget.locker.saveNudgeCooldown(_cooldownTarget());
    if (mounted) _forward();
  }

  int _cooldownTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      RunProfile.nudgeCooldownSeconds;

  void _forward() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalStage(
          link: widget.destinationLink,
          locker: widget.locker,
          relay: widget.relay,
          pulse: widget.pulse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? CoopAssets.horizontalNotifications
        : CoopAssets.verticalNotifications;

    // Button geometry per orientation:
    //   Portrait  — Accept + Skip stacked, ~68% width each, sitting in the
    //               dark negative space below the chicken.
    //   Landscape — Accept + Skip side-by-side, ~24% width each, forming
    //               a compact toolbar centered on the horizontal axis.
    //               Keeps the pair off the chicken's silhouette.
    final Widget stack;
    if (landscape) {
      final double buttonWidth = size.width * 0.24;
      stack = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          FeatherButton(
            label: 'ACCEPT',
            compact: true,
            width: buttonWidth,
            onTap: _accept,
          ),
          const SizedBox(width: 18),
          FeatherButton(
            label: 'SKIP',
            compact: true,
            width: buttonWidth,
            tone: FeatherTone.coop,
            onTap: _skip,
          ),
        ],
      );
    } else {
      final double buttonWidth = size.width * 0.68;
      stack = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          FeatherButton(
            label: 'ACCEPT',
            width: buttonWidth,
            onTap: _accept,
          ),
          const SizedBox(height: 14),
          FeatherButton(
            label: 'SKIP',
            width: buttonWidth,
            tone: FeatherTone.coop,
            onTap: _skip,
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4C542),
      // No SafeArea — horizontal centering must survive landscape cutouts
      // untouched, and the artwork already keeps its content inside a
      // painted frame.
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
            bottom: size.height * (landscape ? 0.07 : 0.09),
            child: Center(child: stack),
          ),
        ],
      ),
    );
  }
}
