import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'frame/coop_app.dart';
import 'lanes/beacon_relay.dart';
import 'lanes/locker.dart';
import 'lanes/masked_client.dart';
import 'lanes/pulse_guard.dart';
import 'lanes/signal_desk.dart';
import 'lanes/trace.dart';
import 'lanes/trail_scout.dart';

// Bootstrap sequence. The order here is load-bearing:
//   1. Bindings must be initialised before any plugin talks to the OS.
//   2. Firebase + AppCheck are optional until google-services.json lands;
//      failures are swallowed so a missing credentials file cannot block
//      the native (garden) path.
//   3. All four orientations are unlocked so the loading + shell
//      screens rotate freely; the native menu locks back to portrait
//      inside IntroStage._intoGarden.
//   4. Transparent status bar + light icons — the loading artwork
//      goes edge-to-edge under the notch.
//   5. Forged User-Agent has to be primed BEFORE any bridge does I/O;
//      SignalDesk reads it during its very first POST.
//   6. Locker warmup is synchronous so the first frame of IntroStage
//      can consult persisted state without an async gap.
//
// Renaming any single top-level class here in isolation will break the
// wiring — see .cursor/rules/android_gray_guide.md §"Code Mixing".

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase + App Check — optional until credentials land.
  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  } catch (_) {}

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));

  await coopHttp.prime();

  final Locker locker = Locker();
  await locker.hydrate();

  final PulseGuard pulse = PulseGuard();
  final TrailScout scout = TrailScout();
  final SignalDesk desk = SignalDesk(locker);
  final BeaconRelay relay = BeaconRelay(locker);

  // Clarity wraps the app root so session replay captures every native
  // frame from bootstrap onward. `Trace` is a crash-safe facade — a
  // Clarity outage inside the SDK never bubbles into the gray flow.
  runApp(ClarityWidget(
    clarityConfig: Trace.config,
    app: CoopApp(
      locker: locker,
      pulse: pulse,
      scout: scout,
      desk: desk,
      relay: relay,
    ),
  ));
}
