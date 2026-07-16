import 'policy_links.dart';
import 'veiled_strings.dart';

/// Single access point for app-wide identity + timing constants.
///
/// Identity strings are plaintext; endpoint / credential lookups
/// resolve lazily through the keystream so plaintext never lands
/// in the binary's string table.
class RunProfile {
  const RunProfile._();

  // ── Identity ─────────────────────────────────────────────
  //
  // Android applicationId + namespace + Kotlin folder path all pin
  // to this value; a mismatch causes launcher / notification
  // channel drift so keep them in lock-step.
  static const String packageId = 'com.cluckrace.cluckracegame';
  static const String marketId = 'com.cluckrace.cluckracegame';
  static const String displayName = 'Cluck Race';

  /// iOS App Store numeric id — unused for the Android-only build.
  static const String storeNumericId = '';

  // ── Resolved endpoints / credentials ─────────────────────
  static String get gateEndpoint => liftGateEndpoint();
  static String get attributionKey => liftAttributionKey();
  static String get messagingProject => liftMessagingProject();

  // ── Public links ─────────────────────────────────────────
  static const String privacyUrl = kPrivacyPolicyPage;
  static const String helpUrl = kSupportPage;
  static const String homeUrl = kSiteHome;

  // ── Timing ───────────────────────────────────────────────
  /// Push-invite re-prompt window after a Skip. Three days per TZ.
  static const int nudgeCooldownSeconds = 3 * 24 * 60 * 60;

  /// Delay before requerying attribution when the first callback
  /// reports a suspicious Organic status.
  static const int organicRecheckDelay = 5;
}
