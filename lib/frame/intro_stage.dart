import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../coop_assets.dart';
import '../kinds/run_mode.dart';
import '../kinds/signal_reply.dart';
import '../lanes/beacon_relay.dart';
import '../lanes/locker.dart';
import '../lanes/pulse_guard.dart';
import '../lanes/signal_desk.dart';
import '../lanes/trace.dart';
import '../lanes/trail_scout.dart';
import '../portal/lost_signal_stage.dart';
import '../portal/nudge_prompt_stage.dart';
import '../portal/portal_stage.dart';
import '../screens/main_menu_screen.dart';

/// Loading screen + gray/native decision engine.
///
/// Implements the state machine documented in
/// `.cursor/rules/android_gray_guide.md` — every branch is intentional,
/// including the first-launch offline invariant (No-Wi-Fi on frame one,
/// never persist `garden` mode from a mere connectivity failure).
class IntroStage extends StatefulWidget {
  const IntroStage({
    super.key,
    required this.locker,
    required this.pulse,
    required this.scout,
    required this.desk,
    required this.relay,
  });

  final Locker locker;
  final PulseGuard pulse;
  final TrailScout scout;
  final SignalDesk desk;
  final BeaconRelay relay;

  @override
  State<IntroStage> createState() => _IntroStageState();
}

class _IntroStageState extends State<IntroStage>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    Trace.screen('loading');
    widget.relay.onTokenTurned = _rePostToken;
    _drive();
  }

  @override
  void dispose() {
    widget.relay.onTokenTurned = null;
    _dots.dispose();
    super.dispose();
  }

  void _bump(double value) {
    if (mounted) setState(() => _progress = value);
  }

  Future<void> _drive() async {
    await widget.relay.kindle();
    _bump(0.2);

    switch (widget.locker.currentMode()) {
      case RunMode.garden:
        await _intoGarden(initialLift: 0.4);
        break;
      case RunMode.portal:
        await _resumePortal();
        break;
      case RunMode.drifting:
        await _firstLaunch();
        break;
    }
  }

  Future<void> _firstLaunch() async {
    if (!await widget.pulse.canReach()) {
      _intoOffline();
      return;
    }
    _bump(0.4);

    await widget.scout.wind();
    await Future.wait<void>(<Future<void>>[
      widget.scout.awaitInstallPayload(),
      widget.scout.awaitDeepLink(),
    ]);
    _bump(0.7);

    final SignalReply reply = await _consultGate();
    if (reply.approved && reply.hasDestination) {
      await widget.locker.stampMode(RunMode.portal);
      _bump(1.0);
      await _settle();
      _intoPortal(reply.destination!);
    } else {
      // Backend committed us to the native path — remember this for
      // every future launch (no further gate requests will be issued).
      await widget.locker.stampMode(RunMode.garden);
      await _intoGarden(initialLift: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.pulse.canReach()) {
      _bump(1.0);
      _intoOffline();
      return;
    }
    _bump(0.4);

    // A pending push landing beats everything else.
    final String? pending = await widget.locker.claimPendingTarget();
    if (pending != null) {
      Trace.event('route_push_link');
      _bump(1.0);
      await _settle();
      _intoPortal(pending);
      return;
    }

    final String? cached = await widget.locker.loadCachedTarget();

    await widget.scout.wind();
    await Future.wait<void>(<Future<void>>[
      widget.scout.awaitInstallPayload(seconds: 10),
      widget.scout.awaitDeepLink(),
    ]);
    _bump(0.7);

    final SignalReply reply = await _consultGate();
    _bump(1.0);
    await _settle();

    if (reply.approved && reply.hasDestination) {
      _intoPortal(reply.destination!);
    } else if (cached != null) {
      Trace.event('route_cached_link');
      _intoPortal(cached);
    } else {
      _intoOffline();
    }
  }

  Future<SignalReply> _consultGate() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.scout.weaveGateBody(
      locale: locale,
      pushToken: widget.relay.token,
    );
    // Identify the session by AppsFlyer id right after the body is
    // assembled — af_id is guaranteed non-null here (weaveGateBody
    // resolves sniffUid() before returning). Empty ids are a no-op so
    // an SDK miss cannot wipe a good user id.
    Trace.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.desk.query(body);
  }

  void _rePostToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.scout.weaveGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.desk.query(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  // ── Routing ─────────────────────────────────────────────

  Future<void> _intoGarden({required double initialLift}) async {
    Trace.tag('run_mode', 'native');
    Trace.event('route_native');
    _bump(initialLift);
    // Native game locks to portrait.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await _warmGardenArt();
    _bump(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MainMenuScreen()),
    );
  }

  Future<void> _warmGardenArt() async {
    for (final String path in CoopAssets.gardenAll) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _intoPortal(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    Trace.tag('run_mode', 'web');
    Trace.event('route_web');
    if (widget.locker.shouldNudge()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NudgePromptStage(
            locker: widget.locker,
            relay: widget.relay,
            pulse: widget.pulse,
            destinationLink: link,
          ),
        ),
      );
    } else {
      // Returning users skip the invite — classify permission state so
      // the `notif_permission` tag is never blank.
      Trace.tag(
        'notif_permission',
        widget.locker.isNudgeGranted()
            ? 'granted'
            : widget.locker.isNudgeHaltedByOs()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalStage(
            link: link,
            locker: widget.locker,
            relay: widget.relay,
            pulse: widget.pulse,
          ),
        ),
      );
    }
  }

  void _intoOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Trace.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LostSignalStage(
          onRetryBuild: (_) => IntroStage(
            locker: widget.locker,
            pulse: widget.pulse,
            scout: widget.scout,
            desk: widget.desk,
            relay: widget.relay,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final String bg = landscape
        ? CoopAssets.horizontalLoading
        : CoopAssets.verticalLoading;

    return Scaffold(
      backgroundColor: const Color(0xFFF4C542),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFFF4C542)),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x66000000)],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: landscape ? 96 : 40,
                vertical: 46,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _dots,
                    builder: (BuildContext _, __) {
                      final int n = (_dots.value * 4).floor() % 4;
                      return Text(
                        'Loading${'.' * n}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          height: 1.0,
                          shadows: <Shadow>[
                            Shadow(
                              color: Color(0xAA000000),
                              offset: Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _ProgressPill(value: _progress),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressPill extends StatelessWidget {
  const _ProgressPill({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        return Container(
          height: 22,
          decoration: BoxDecoration(
            color: const Color(0x55000000),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFFFFE066), Color(0xFFF29B1E)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      },
    );
  }
}
