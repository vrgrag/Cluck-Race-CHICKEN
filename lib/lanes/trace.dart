import 'package:clarity_flutter/clarity_flutter.dart';

import '../setup/insight_env.dart';

/// Crash-safe facade over Microsoft Clarity. Session replay captures the
/// native surface (loading / nudge / no-wifi / menu / game and the WebView
/// container). The DOM inside the WebView is invisible to replay — those
/// funnel signals come from custom events emitted from an injected JS
/// probe (see PortalStage).
///
/// Every call is guarded so a Clarity failure can never bubble into the
/// gray flow. Renamed away from the sibling template's `Insight` for
/// fingerprint diversification.
class Trace {
  const Trace._();

  static ClarityConfig get config => ClarityConfig(
        projectId: kClarityProjectId,
        // LogLevel.Verbose while wiring; LogLevel.None for release.
        logLevel: LogLevel.None,
      );

  /// Group the session by AppsFlyer id + attach attribution tags.
  /// No-op on empty id so a missing af_id never wipes a good user id.
  static void identify(String? aid, {Map<String, String> tags = const {}}) {
    if (aid != null && aid.isNotEmpty) {
      _guard(() => Clarity.setCustomUserId(_clip(aid, 255)));
      tag('aid', aid);
    }
    tags.forEach(tag);
  }

  /// Native screen: sets the label AND emits a stable per-screen event.
  static void screen(String name) {
    screenName(name);
    event('screen_$name');
  }

  /// Sets the current screen label + mirrors it into the persistent
  /// `last_screen` tag so filtering shows the exact drop-off screen.
  static void screenName(String name) => _guard(() {
        Clarity.setCurrentScreenName(_clip(name, 255));
        Clarity.setCustomTag('last_screen', _clip(name, 255));
      });

  static void event(String name) =>
      _guard(() => Clarity.sendCustomEvent(_clip(name, 254)));

  static void tag(String key, String value) {
    if (value.isEmpty) return;
    _guard(() => Clarity.setCustomTag(key, _clip(value, 255)));
  }

  static String _clip(String v, int max) =>
      v.length <= max ? v : v.substring(0, max);

  static void _guard(void Function() body) {
    try {
      body();
    } catch (_) {}
  }
}
