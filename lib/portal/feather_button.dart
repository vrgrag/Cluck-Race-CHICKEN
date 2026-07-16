import 'package:flutter/material.dart';

/// Primary pill button used across the shell screens (Retry / Accept /
/// Skip). Wooden farm palette so it sits inside the Cluck Race artwork
/// naturally — golden mustard face, sun-shadow drop, warm brown border.
///
/// The label has `height: 1.0` and forced `CrossAxisAlignment.center` to
/// avoid the baseline drift that plagues bespoke buttons in landscape.
class FeatherButton extends StatefulWidget {
  const FeatherButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
    this.tone = FeatherTone.gold,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;
  final FeatherTone tone;

  @override
  State<FeatherButton> createState() => _FeatherButtonState();
}

enum FeatherTone { gold, coop }

class _FeatherButtonState extends State<FeatherButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final List<Color> face = widget.tone == FeatherTone.gold
        ? const <Color>[Color(0xFFFFE066), Color(0xFFF29B1E)]
        : const <Color>[Color(0xFFB4E6A2), Color(0xFF3E9E4A)];
    final Color rim = widget.tone == FeatherTone.gold
        ? const Color(0xFF7A4B12)
        : const Color(0xFF1F5824);
    final Color shadow = widget.tone == FeatherTone.gold
        ? const Color(0xFFB86B1B)
        : const Color(0xFF204F27);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 24,
            vertical: widget.compact ? 12 : 16,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: face,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: shadow.withValues(alpha: 0.85),
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                offset: const Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.compact ? 17 : 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                  height: 1.0,
                  shadows: <Shadow>[
                    Shadow(
                      color: rim.withValues(alpha: 0.85),
                      offset: const Offset(0, 2),
                      blurRadius: 3,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
