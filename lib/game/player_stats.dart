import 'package:shared_preferences/shared_preferences.dart';

/// Persistent player statistics. All I/O goes through this class so failures
/// are handled centrally and the rest of the codebase can treat it as pure
/// synchronous state after [load].
class PlayerStats {
  PlayerStats._({
    required this.bestScore,
    required this.totalEggs,
    required this.totalCoins,
    required this.highestLevel,
  });

  int bestScore;
  int totalEggs;
  int totalCoins;
  int highestLevel;

  static const String _kBest = 'best_score';
  static const String _kEggs = 'total_eggs';
  static const String _kCoins = 'total_coins';
  static const String _kLevel = 'highest_level';

  static Future<PlayerStats> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return PlayerStats._(
        bestScore: prefs.getInt(_kBest) ?? 0,
        totalEggs: prefs.getInt(_kEggs) ?? 0,
        totalCoins: prefs.getInt(_kCoins) ?? 0,
        highestLevel: prefs.getInt(_kLevel) ?? 1,
      );
    } catch (_) {
      // If storage is unavailable we just start fresh; this keeps the game
      // usable even on locked-down test devices.
      return PlayerStats._(
        bestScore: 0,
        totalEggs: 0,
        totalCoins: 0,
        highestLevel: 1,
      );
    }
  }

  Future<void> save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kBest, bestScore);
      await prefs.setInt(_kEggs, totalEggs);
      await prefs.setInt(_kCoins, totalCoins);
      await prefs.setInt(_kLevel, highestLevel);
    } catch (_) {
      // Silently ignore persistence errors.
    }
  }

  void applyResult({
    required int score,
    required int eggs,
    required int coins,
    required int level,
  }) {
    if (score > bestScore) bestScore = score;
    totalEggs += eggs;
    totalCoins += coins;
    if (level + 1 > highestLevel) highestLevel = level + 1;
  }
}
