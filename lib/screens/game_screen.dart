import 'package:flutter/material.dart';

import '../game/assets.dart';
import '../game/game_engine.dart';
import '../game/player_stats.dart';
import '../lanes/trace.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.startingLevel = 1});
  final int startingLevel;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final LevelGenerator _generator = LevelGenerator();
  late int _level;
  late GameState _state;
  int _currentScore = 0;
  int _sessionEggs = 0;
  int _sessionCoins = 0;
  PlayerStats? _stats;

  final GlobalKey _gridKey = GlobalKey();

  // Track hover position for drag preview.
  int? _hoverCol;
  int? _hoverRow;
  PieceInstance? _draggingPiece;
  bool _hoverValid = false;

  @override
  void initState() {
    super.initState();
    _level = widget.startingLevel;
    _state = GameState(config: _generator.generate(_level));
    Trace.screen('game');
    Trace.tag('level', '$_level');
    _loadStats();
  }

  Future<void> _loadStats() async {
    final PlayerStats s = await PlayerStats.load();
    if (!mounted) return;
    setState(() => _stats = s);
  }

  void _resetLevel() {
    setState(() {
      _state = GameState(config: _generator.generate(_level));
      _hoverCol = null;
      _hoverRow = null;
      _draggingPiece = null;
    });
  }

  void _nextLevel() {
    Trace.event('game_next_level');
    setState(() {
      _level += 1;
      _state = GameState(config: _generator.generate(_level));
      Trace.tag('level', '$_level');
      _hoverCol = null;
      _hoverRow = null;
      _draggingPiece = null;
    });
  }

  Future<void> _completeLevel() async {
    if (!_state.allPlaced) return;
    _state.fillWithEggs();
    setState(() {});
    final LevelResult res = Scoring.scoreLevel(_state);
    _currentScore += res.score;
    _sessionEggs += res.eggs;
    _sessionCoins += res.coins;
    // Persist to player stats.
    final PlayerStats stats = _stats ?? await PlayerStats.load();
    stats.applyResult(
      score: _currentScore,
      eggs: res.eggs,
      coins: res.coins,
      level: _level,
    );
    await stats.save();
    if (!mounted) return;
    setState(() => _stats = stats);
    _showResultDialog(res);
  }

  void _showResultDialog(LevelResult res) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFF4C542), width: 3),
          ),
          title: Text(
            res.perfect ? 'Perfect Level!' : 'Level Complete',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _ResultRow(
                icon: Image.asset(GameAssets.egg1, width: 26, height: 26),
                label: 'Eggs Placed',
                value: '${res.eggs}',
              ),
              _ResultRow(
                icon: const Icon(Icons.stars,
                    color: Color(0xFFF4A62A), size: 26),
                label: 'Score',
                value: '${res.score}',
              ),
              _ResultRow(
                icon: Image.asset(GameAssets.coin, width: 26, height: 26),
                label: 'Coins',
                value: '+${res.coins}',
              ),
              if (res.perfect) ...<Widget>[
                const SizedBox(height: 8),
                const Text(
                  'Perfect Fill Bonus!',
                  style: TextStyle(
                    color: Color(0xFF2E9E4A),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Menu'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E9E4A),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _nextLevel();
              },
              child: const Text('Next Level'),
            ),
          ],
        );
      },
    );
  }

  void _showFailDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE24C4C), width: 3),
          ),
          title: const Text(
            'No Space Left',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          content: const Text(
            'The remaining pieces cannot fit on the board.\n'
            'Try a different arrangement!',
            textAlign: TextAlign.center,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Menu'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE24C4C),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _resetLevel();
              },
              child: const Text('Retry'),
            ),
          ],
        );
      },
    );
  }

  void _checkFailState() {
    if (!_state.allPlaced && !_state.hasAnyValidPlacement()) {
      // Give the UI a beat to show the last placement, then show fail dialog.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showFailDialog();
      });
    }
  }

  /// Converts a global pointer offset to a grid (col,row), or null if outside.
  (int, int)? _pointerToCell(Offset global) {
    final RenderBox? box =
        _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final Offset local = box.globalToLocal(global);
    final Size size = box.size;
    final double cell = size.width / _state.config.cols;
    if (local.dx < 0 || local.dy < 0 || local.dx >= size.width) return null;
    final int col = (local.dx / cell).floor();
    final int row = (local.dy / cell).floor();
    if (col < 0 || col >= _state.config.cols) return null;
    if (row < 0 || row >= _state.config.rows) return null;
    return (col, row);
  }

  void _updateHover(PieceInstance piece, Offset global) {
    final (int, int)? cell = _pointerToCell(global);
    if (cell == null) {
      if (_hoverCol != null || _hoverRow != null) {
        setState(() {
          _hoverCol = null;
          _hoverRow = null;
          _draggingPiece = piece;
          _hoverValid = false;
        });
      }
      return;
    }
    // Attempt to center the shape under the finger.
    final int col = (cell.$1 - (piece.shape.width - 1) ~/ 2)
        .clamp(0, _state.config.cols - piece.shape.width);
    final int row = (cell.$2 - (piece.shape.height - 1) ~/ 2)
        .clamp(0, _state.config.rows - piece.shape.height);
    final bool valid = _state.canPlace(piece, col, row);
    if (col != _hoverCol || row != _hoverRow || _draggingPiece != piece) {
      setState(() {
        _hoverCol = col;
        _hoverRow = row;
        _draggingPiece = piece;
        _hoverValid = valid;
      });
    }
  }

  void _clearHover() {
    if (_hoverCol != null || _hoverRow != null || _draggingPiece != null) {
      setState(() {
        _hoverCol = null;
        _hoverRow = null;
        _draggingPiece = null;
        _hoverValid = false;
      });
    }
  }

  bool _dropPiece(PieceInstance piece) {
    final int? col = _hoverCol;
    final int? row = _hoverRow;
    _clearHover();
    if (col == null || row == null) return false;
    if (!_state.canPlace(piece, col, row)) return false;
    setState(() => _state.place(piece, col, row));
    if (_state.allPlaced) {
      _completeLevel();
    } else {
      _checkFailState();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    return PopScope(
      canPop: true,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              _backgroundForLevel(),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFFF4C542)),
            ),
            Container(color: Colors.black.withValues(alpha: 0.2)),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: mq.size.height < 700 ? 6 : 12,
                ),
                child: Column(
                  children: <Widget>[
                    _TopBar(
                      level: _level,
                      score: _currentScore,
                      bestScore: _stats?.bestScore ?? 0,
                      eggs: _sessionEggs,
                      coins: _sessionCoins,
                      onBack: () => Navigator.of(context).maybePop(),
                      onReset: _resetLevel,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Center(
                        child: LayoutBuilder(
                          builder: (BuildContext ctx, BoxConstraints c) {
                            final double maxW = c.maxWidth;
                            final double maxH = c.maxHeight;
                            final int cols = _state.config.cols;
                            final int rows = _state.config.rows;
                            final double cellSize = _fitCellSize(
                                maxW, maxH, cols, rows);
                            final double gridW = cellSize * cols;
                            final double gridH = cellSize * rows;
                            return SizedBox(
                              width: gridW,
                              height: gridH,
                              child: _GameBoard(
                                key: _gridKey,
                                state: _state,
                                cellSize: cellSize,
                                hoverCol: _hoverCol,
                                hoverRow: _hoverRow,
                                hoverPiece: _draggingPiece,
                                hoverValid: _hoverValid,
                                onUnplace: (PieceInstance p) {
                                  setState(() => _state.unplace(p));
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _PieceTray(
                      state: _state,
                      onDragUpdate: _updateHover,
                      onDragEnd: (PieceInstance p, bool wasAccepted) {
                        if (!wasAccepted) _clearHover();
                      },
                      onDropAttempt: _dropPiece,
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _backgroundForLevel() {
    switch (_level % 3) {
      case 1:
        return GameAssets.bg1;
      case 2:
        return GameAssets.bg2;
      default:
        return GameAssets.bg3;
    }
  }

  double _fitCellSize(double maxW, double maxH, int cols, int rows) {
    final double byW = maxW / cols;
    final double byH = maxH / rows;
    return byW < byH ? byW : byH;
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.level,
    required this.score,
    required this.bestScore,
    required this.eggs,
    required this.coins,
    required this.onBack,
    required this.onReset,
  });

  final int level;
  final int score;
  final int bestScore;
  final int eggs;
  final int coins;
  final VoidCallback onBack;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          _RoundIcon(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onTap: onBack),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: <Widget>[
                _StatMini(label: 'LVL', value: '$level'),
                _StatMini(label: 'SCORE', value: '$score'),
                _StatMini(label: 'BEST', value: '$bestScore'),
                _StatMini(
                  label: '',
                  value: '$eggs',
                  leading:
                      Image.asset(GameAssets.egg1, width: 18, height: 18),
                ),
                _StatMini(
                  label: '',
                  value: '$coins',
                  leading:
                      Image.asset(GameAssets.coin, width: 18, height: 18),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _RoundIcon(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onTap: onReset),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({required this.label, required this.value, this.leading});
  final String label;
  final String value;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (leading != null) ...<Widget>[
          leading!,
          const SizedBox(width: 4),
        ],
        if (label.isNotEmpty) ...<Widget>[
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 4),
        ],
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 24,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white54),
        ),
        alignment: Alignment.center,
        child: icon,
      ),
    );
  }
}

class _GameBoard extends StatelessWidget {
  const _GameBoard({
    super.key,
    required this.state,
    required this.cellSize,
    required this.hoverCol,
    required this.hoverRow,
    required this.hoverPiece,
    required this.hoverValid,
    required this.onUnplace,
  });

  final GameState state;
  final double cellSize;
  final int? hoverCol;
  final int? hoverRow;
  final PieceInstance? hoverPiece;
  final bool hoverValid;
  final void Function(PieceInstance piece) onUnplace;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.brown.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      // The border is drawn as foregroundDecoration so it paints on top of
      // the grid without reserving space inside the container - otherwise the
      // grid children would overflow by (borderWidth * 2) pixels.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: Stack(
        children: <Widget>[
          // Cell grid background
          Column(
            children: List<Widget>.generate(state.config.rows, (int r) {
              return Row(
                children: List<Widget>.generate(state.config.cols, (int c) {
                  final String? v = state.grid[r][c];
                  return Container(
                    width: cellSize,
                    height: cellSize,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    child: v == 'egg'
                        ? Padding(
                            padding: EdgeInsets.all(cellSize * 0.12),
                            child: Image.asset(
                              (r + c) % 2 == 0
                                  ? GameAssets.egg1
                                  : GameAssets.egg2,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.circle,
                                      color: Colors.white),
                            ),
                          )
                        : null,
                  );
                }),
              );
            }),
          ),
          // Placed pieces
          ...state.tray.where((PieceInstance p) => p.placed).map(
            (PieceInstance p) {
              final int col = p.placedCol!;
              final int row = p.placedRow!;
              return Positioned(
                left: col * cellSize,
                top: row * cellSize,
                width: p.shape.width * cellSize,
                height: p.shape.height * cellSize,
                child: GestureDetector(
                  onTap: () => onUnplace(p),
                  child: Padding(
                    padding: EdgeInsets.all(cellSize * 0.06),
                    child: Image.asset(
                      p.shape.asset,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Container(
                        decoration: BoxDecoration(
                          color: Colors.brown.shade400,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          // Drag preview
          if (hoverPiece != null && hoverCol != null && hoverRow != null)
            Positioned(
              left: hoverCol! * cellSize,
              top: hoverRow! * cellSize,
              width: hoverPiece!.shape.width * cellSize,
              height: hoverPiece!.shape.height * cellSize,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: (hoverValid
                            ? Colors.greenAccent
                            : Colors.redAccent)
                        .withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: hoverValid
                          ? Colors.greenAccent.shade400
                          : Colors.redAccent.shade400,
                      width: 3,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(cellSize * 0.06),
                    child: Opacity(
                      opacity: 0.8,
                      child: Image.asset(
                        hoverPiece!.shape.asset,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PieceTray extends StatelessWidget {
  const _PieceTray({
    required this.state,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDropAttempt,
  });

  final GameState state;
  final void Function(PieceInstance piece, Offset globalPos) onDragUpdate;
  final void Function(PieceInstance piece, bool accepted) onDragEnd;
  final bool Function(PieceInstance piece) onDropAttempt;

  @override
  Widget build(BuildContext context) {
    final List<PieceInstance> remaining =
        state.tray.where((PieceInstance p) => !p.placed).toList();
    return Container(
      constraints: const BoxConstraints(minHeight: 92, maxHeight: 130),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: remaining.isEmpty
          ? const Center(
              child: Text(
                'All pieces placed! Level completing...',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: remaining.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (BuildContext ctx, int i) {
                final PieceInstance p = remaining[i];
                return _TrayPiece(
                  piece: p,
                  onDragUpdate: (Offset g) => onDragUpdate(p, g),
                  onDragEnd: (bool accepted) => onDragEnd(p, accepted),
                  onDropAttempt: () => onDropAttempt(p),
                );
              },
            ),
    );
  }
}

class _TrayPiece extends StatelessWidget {
  const _TrayPiece({
    required this.piece,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDropAttempt,
  });

  final PieceInstance piece;
  final void Function(Offset globalPos) onDragUpdate;
  final void Function(bool accepted) onDragEnd;
  final bool Function() onDropAttempt;

  @override
  Widget build(BuildContext context) {
    // Approx display cell size in the tray - keep it consistent with the
    // shape's aspect ratio.
    const double baseCell = 30;
    final double w = piece.shape.width * baseCell;
    final double h = piece.shape.height * baseCell;

    final Widget shapeImage = SizedBox(
      width: w,
      height: h,
      child: Image.asset(
        piece.shape.asset,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          decoration: BoxDecoration(
            color: Colors.brown.shade400,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
    );

    // Feedback shown attached to finger during drag.
    final Widget feedback = Material(
      color: Colors.transparent,
      child: Opacity(
        opacity: 0.85,
        child: SizedBox(
          width: w * 1.6,
          height: h * 1.6,
          child: Image.asset(
            piece.shape.asset,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ),
    );

    return Draggable<PieceInstance>(
      data: piece,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: feedback,
      childWhenDragging: Opacity(opacity: 0.35, child: shapeImage),
      onDragUpdate: (DragUpdateDetails d) => onDragUpdate(d.globalPosition),
      onDragEnd: (DraggableDetails d) {
        final bool placed = onDropAttempt();
        onDragEnd(placed);
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white38),
        ),
        alignment: Alignment.center,
        child: shapeImage,
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final Widget icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text(
            value,
            style: const TextStyle(
                fontWeight: FontWeight.w900, fontSize: 18),
          ),
        ],
      ),
    );
  }
}
