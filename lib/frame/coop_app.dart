import 'package:flutter/material.dart';

import '../lanes/beacon_relay.dart';
import '../lanes/locker.dart';
import '../lanes/pulse_guard.dart';
import '../lanes/signal_desk.dart';
import '../lanes/trail_scout.dart';
import '../setup/run_profile.dart';
import 'intro_stage.dart';

/// Root MaterialApp. Owns every long-lived bridge and hands them to the
/// intro stage. `MaterialApp.title` is sourced from `RunProfile` so it
/// stays in lock-step with the store listing name.
class CoopApp extends StatelessWidget {
  const CoopApp({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: RunProfile.displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF4C542),
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: const Color(0xFFFFF5D6),
      ),
      home: IntroStage(
        locker: locker,
        pulse: pulse,
        scout: scout,
        desk: desk,
        relay: relay,
      ),
      builder: (BuildContext context, Widget? child) {
        // Keep system text scale from breaking the tightly-packed layouts
        // (loading progress bar + native menu buttons).
        final MediaQueryData mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: const TextScaler.linear(1.0)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
