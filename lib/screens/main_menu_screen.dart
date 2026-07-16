import 'package:flutter/material.dart';

import '../game/assets.dart';
import '../game/player_stats.dart';
import '../lanes/trace.dart';
import 'game_screen.dart';
import 'webview_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  PlayerStats? _stats;

  @override
  void initState() {
    super.initState();
    Trace.screen('menu');
    _loadStats();
  }

  Future<void> _loadStats() async {
    final PlayerStats s = await PlayerStats.load();
    if (!mounted) return;
    setState(() => _stats = s);
  }

  Future<void> _openGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(startingLevel: _stats?.highestLevel ?? 1),
      ),
    );
    // Refresh stats when the player returns.
    _loadStats();
  }

  void _openWebView(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AppWebView(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            GameAssets.bg1,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFFF4C542)),
          ),
          Container(color: Colors.black.withValues(alpha: 0.15)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 12),
                  _TopStatsBar(stats: _stats),
                  const SizedBox(height: 12),
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Image.asset(
                        GameAssets.gameName,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Text(
                            'CLUCK RACE',
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        _MenuButton(
                          label: 'PLAY',
                          color: const Color(0xFF2E9E4A),
                          onTap: _openGame,
                        ),
                        const SizedBox(height: 14),
                        _MenuButton(
                          label: 'PRIVACY POLICY',
                          color: const Color(0xFF5C8CFF),
                          onTap: () => _openWebView(
                            'Privacy Policy',
                            'https://cluckrace.com/privacy-policy.html',
                          ),
                        ),
                        const SizedBox(height: 14),
                        _MenuButton(
                          label: 'SUPPORT',
                          color: const Color(0xFFF08A2B),
                          onTap: () => _openWebView(
                            'Support',
                            'https://cluckrace.com/support.html',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '© Cluck Race',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      shadows: <Shadow>[
                        Shadow(color: Colors.black45, blurRadius: 3),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopStatsBar extends StatelessWidget {
  const _TopStatsBar({required this.stats});
  final PlayerStats? stats;

  @override
  Widget build(BuildContext context) {
    final PlayerStats? s = stats;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _StatChip(
            icon: Image.asset(GameAssets.egg1, width: 22, height: 22),
            label: '${s?.totalEggs ?? 0}',
          ),
          _StatChip(
            icon: Image.asset(GameAssets.coin, width: 22, height: 22),
            label: '${s?.totalCoins ?? 0}',
          ),
          _StatChip(
            icon: const Icon(Icons.emoji_events,
                color: Color(0xFFFFD54F), size: 22),
            label: 'Best ${s?.bestScore ?? 0}',
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});
  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        icon,
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ],
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Colors.white, width: 2.5),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            letterSpacing: 1.5,
            shadows: <Shadow>[
              Shadow(color: Colors.black45, blurRadius: 4, offset: Offset(1, 1)),
            ],
          ),
        ),
      ),
    );
  }
}
