import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../kinds/run_mode.dart';

/// Persistent state for the shell — plain flags in SharedPreferences,
/// URLs in encrypted secure storage. Keys are deliberately terse so a
/// prefs dump doesn't reveal intent.
class Locker {
  Locker({FlutterSecureStorage? crypt})
      : _crypt = crypt ?? const FlutterSecureStorage();

  static const String _kMode = 'rm_v1';
  static const String _kCachedTarget = 'ct_bin';
  static const String _kTargetTtl = 'ct_ttl';
  static const String _kNudgeUntil = 'ng_until';
  static const String _kNudgeGranted = 'ng_ok';
  static const String _kNudgeOsHalted = 'ng_os_off';
  static const String _kPendingTarget = 'pt_bin';

  late final SharedPreferences _flat;
  final FlutterSecureStorage _crypt;

  Future<void> hydrate() async {
    _flat = await SharedPreferences.getInstance();
  }

  // ── Mode ────────────────────────────────────────────────
  RunMode currentMode() => RunMode.fromToken(_flat.getString(_kMode));

  Future<void> stampMode(RunMode mode) =>
      _flat.setString(_kMode, mode.toToken());

  // ── Cached content link (secure) ────────────────────────
  Future<String?> loadCachedTarget() => _crypt.read(key: _kCachedTarget);

  Future<void> saveCachedTarget(String link) =>
      _crypt.write(key: _kCachedTarget, value: link);

  // ── Cached link TTL (unix seconds) ──────────────────────
  int? loadTargetTtl() => _flat.getInt(_kTargetTtl);

  Future<void> saveTargetTtl(int unixSeconds) =>
      _flat.setInt(_kTargetTtl, unixSeconds);

  bool isTargetExpired() {
    final int? ttl = loadTargetTtl();
    if (ttl == null) return true;
    return _clock() >= ttl;
  }

  // ── Push permission state ───────────────────────────────
  bool isNudgeGranted() => _flat.getBool(_kNudgeGranted) ?? false;
  Future<void> markNudgeGranted(bool granted) =>
      _flat.setBool(_kNudgeGranted, granted);

  bool isNudgeHaltedByOs() => _flat.getBool(_kNudgeOsHalted) ?? false;
  Future<void> markNudgeHaltedByOs() =>
      _flat.setBool(_kNudgeOsHalted, true);

  int? loadNudgeCooldown() => _flat.getInt(_kNudgeUntil);
  Future<void> saveNudgeCooldown(int unixSeconds) =>
      _flat.setInt(_kNudgeUntil, unixSeconds);

  /// Whether to show the push-invite promo before the WebView.
  bool shouldNudge() {
    if (isNudgeGranted()) return false;
    if (isNudgeHaltedByOs()) return false;
    final int? until = loadNudgeCooldown();
    if (until == null) return true;
    return _clock() >= until;
  }

  // ── One-time push landing target (secure) ───────────────
  Future<void> stashPendingTarget(String? link) async {
    if (link == null) {
      await _crypt.delete(key: _kPendingTarget);
    } else {
      await _crypt.write(key: _kPendingTarget, value: link);
    }
  }

  Future<String?> claimPendingTarget() async {
    final String? link = await _crypt.read(key: _kPendingTarget);
    if (link != null) await _crypt.delete(key: _kPendingTarget);
    return link;
  }

  static int _clock() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
