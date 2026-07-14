import 'dart:math';

import 'assets.dart';

/// A single shape (barrel, basket, cage, etc.) that the player can place on
/// the grid. Coordinates are relative to the shape's top-left cell.
class PieceShape {
  const PieceShape({
    required this.id,
    required this.name,
    required this.asset,
    required this.cells,
    required this.width,
    required this.height,
  });

  final String id;
  final String name;
  final String asset;

  /// Occupied cells, expressed as (col, row) offsets from the top-left of
  /// the shape's bounding rectangle.
  final List<Point<int>> cells;

  /// Bounding rectangle dimensions in cells.
  final int width;
  final int height;

  int get cellCount => cells.length;

  /// Factory helper for rectangular pieces.
  factory PieceShape.rect({
    required String id,
    required String name,
    required String asset,
    required int width,
    required int height,
  }) {
    final List<Point<int>> pts = <Point<int>>[];
    for (int x = 0; x < width; x++) {
      for (int y = 0; y < height; y++) {
        pts.add(Point<int>(x, y));
      }
    }
    return PieceShape(
      id: id,
      name: name,
      asset: asset,
      cells: pts,
      width: width,
      height: height,
    );
  }
}

/// Catalogue of piece shapes available in the game. Sizes are chosen so
/// they fit comfortably on the smaller starting boards.
class PieceCatalog {
  static final PieceShape barrel = PieceShape.rect(
    id: 'barrel',
    name: 'Barrel',
    asset: GameAssets.barrel,
    width: 1,
    height: 1,
  );

  static final PieceShape smallBasket = PieceShape.rect(
    id: 'small_basket',
    name: 'Small Basket',
    asset: GameAssets.smallBasket,
    width: 2,
    height: 1,
  );

  static final PieceShape bigBasket = PieceShape.rect(
    id: 'big_basket',
    name: 'Big Basket',
    asset: GameAssets.bigBasket,
    width: 2,
    height: 2,
  );

  static final PieceShape smallStorage = PieceShape.rect(
    id: 'small_storage',
    name: 'Small Storage',
    asset: GameAssets.smallStorage,
    width: 2,
    height: 2,
  );

  static final PieceShape bigStorage = PieceShape.rect(
    id: 'big_storage',
    name: 'Big Storage',
    asset: GameAssets.bigStorage,
    width: 3,
    height: 2,
  );

  static final PieceShape smallCage = PieceShape.rect(
    id: 'small_cage',
    name: 'Small Cage',
    asset: GameAssets.smallChickenCage,
    width: 2,
    height: 2,
  );

  static final PieceShape bigCage = PieceShape.rect(
    id: 'big_cage',
    name: 'Big Cage',
    asset: GameAssets.bigChickenCage,
    width: 3,
    height: 2,
  );

  static final PieceShape smallStraw = PieceShape.rect(
    id: 'small_straw',
    name: 'Small Straw',
    asset: GameAssets.smallStraw,
    width: 2,
    height: 1,
  );

  static final PieceShape bigStraw = PieceShape.rect(
    id: 'big_straw',
    name: 'Big Straw',
    asset: GameAssets.bigStraw,
    width: 3,
    height: 1,
  );

  static List<PieceShape> all = <PieceShape>[
    barrel,
    smallBasket,
    smallStraw,
    smallStorage,
    smallCage,
    bigBasket,
    bigStraw,
    bigCage,
    bigStorage,
  ];
}

/// An instance of a piece that lives in the current level's tray.
class PieceInstance {
  PieceInstance({required this.shape, required this.instanceId});
  final PieceShape shape;
  final String instanceId;
  bool placed = false;
  int? placedCol;
  int? placedRow;
}

/// Parameters describing a single level - grid size and available shapes.
class LevelConfig {
  const LevelConfig({
    required this.level,
    required this.cols,
    required this.rows,
    required this.pieces,
  });

  final int level;
  final int cols;
  final int rows;
  final List<PieceShape> pieces;

  int get totalCells => cols * rows;
  int get shapeCells =>
      pieces.fold<int>(0, (int sum, PieceShape p) => sum + p.cellCount);
  int get eggCapacity => totalCells - shapeCells;
}

/// Deterministic-ish level generator. The board grows and the mix of
/// shapes becomes more crowded as [level] increases, but we always leave
/// plenty of room for eggs so the level is solvable.
class LevelGenerator {
  LevelGenerator({int? seed}) : _rng = Random(seed);

  final Random _rng;

  LevelConfig generate(int level) {
    // Board scales with level, capped so it stays playable on phones.
    final int cols = (5 + (level ~/ 3)).clamp(5, 8);
    final int rows = (6 + (level ~/ 2)).clamp(6, 10);
    final int totalCells = cols * rows;

    // Aim to cover ~35-55% of the board with pieces, leaving the rest for eggs.
    final double coverageRatio = (0.35 + level * 0.015).clamp(0.35, 0.55);
    final int targetShapeCells = (totalCells * coverageRatio).round();

    final List<PieceShape> pool = List<PieceShape>.of(PieceCatalog.all);
    // Bias toward smaller shapes at low levels.
    final List<PieceShape> weighted = <PieceShape>[];
    for (final PieceShape p in pool) {
      final int weight = level < 3
          ? (p.cellCount <= 2 ? 4 : 1)
          : (level < 6 ? (p.cellCount <= 4 ? 3 : 2) : 2);
      for (int i = 0; i < weight; i++) {
        weighted.add(p);
      }
    }

    final List<PieceShape> chosen = <PieceShape>[];
    int accumulated = 0;
    int guard = 0;
    while (accumulated < targetShapeCells && guard < 200) {
      guard++;
      final PieceShape p = weighted[_rng.nextInt(weighted.length)];
      // Never pick a shape that alone can't fit the board.
      if (p.width > cols || p.height > rows) continue;
      if (accumulated + p.cellCount > totalCells - 3) break;
      chosen.add(p);
      accumulated += p.cellCount;
    }
    if (chosen.isEmpty) {
      chosen.add(PieceCatalog.barrel);
    }
    return LevelConfig(
      level: level,
      cols: cols,
      rows: rows,
      pieces: chosen,
    );
  }
}

/// Mutable game state for a single level.
class GameState {
  GameState({required this.config})
      : grid = List<List<String?>>.generate(
          config.rows,
          (_) => List<String?>.filled(config.cols, null),
        ),
        tray = config.pieces
            .asMap()
            .entries
            .map((MapEntry<int, PieceShape> e) => PieceInstance(
                  shape: e.value,
                  instanceId: '${e.value.id}#${e.key}',
                ))
            .toList();

  final LevelConfig config;

  /// `grid[row][col]` is either `null` (empty), `'egg'`, or the instance id
  /// of a placed piece.
  final List<List<String?>> grid;

  final List<PieceInstance> tray;

  bool get allPlaced => tray.every((PieceInstance p) => p.placed);

  /// Number of cells still empty (candidates for eggs).
  int get emptyCells {
    int n = 0;
    for (final List<String?> row in grid) {
      for (final String? v in row) {
        if (v == null) n++;
      }
    }
    return n;
  }

  /// Returns `true` if the given piece can be placed with its top-left cell
  /// at [col],[row].
  bool canPlace(PieceInstance piece, int col, int row) {
    for (final Point<int> off in piece.shape.cells) {
      final int c = col + off.x;
      final int r = row + off.y;
      if (c < 0 || r < 0 || c >= config.cols || r >= config.rows) {
        return false;
      }
      if (grid[r][c] != null) return false;
    }
    return true;
  }

  /// Places a piece; returns `true` on success.
  bool place(PieceInstance piece, int col, int row) {
    if (piece.placed) return false;
    if (!canPlace(piece, col, row)) return false;
    for (final Point<int> off in piece.shape.cells) {
      grid[row + off.y][col + off.x] = piece.instanceId;
    }
    piece.placed = true;
    piece.placedCol = col;
    piece.placedRow = row;
    return true;
  }

  /// Removes a placed piece from the board so it can be repositioned.
  void unplace(PieceInstance piece) {
    if (!piece.placed) return;
    for (int r = 0; r < config.rows; r++) {
      for (int c = 0; c < config.cols; c++) {
        if (grid[r][c] == piece.instanceId) grid[r][c] = null;
      }
    }
    piece.placed = false;
    piece.placedCol = null;
    piece.placedRow = null;
  }

  /// Fills all empty cells with eggs. Returns the number of eggs placed.
  int fillWithEggs() {
    int placed = 0;
    for (int r = 0; r < config.rows; r++) {
      for (int c = 0; c < config.cols; c++) {
        if (grid[r][c] == null) {
          grid[r][c] = 'egg';
          placed++;
        }
      }
    }
    return placed;
  }

  /// Returns true when any un-placed piece can still fit somewhere.
  bool hasAnyValidPlacement() {
    for (final PieceInstance piece in tray) {
      if (piece.placed) continue;
      for (int r = 0; r < config.rows; r++) {
        for (int c = 0; c < config.cols; c++) {
          if (canPlace(piece, c, r)) return true;
        }
      }
    }
    return false;
  }
}

/// Result of scoring a completed level.
class LevelResult {
  const LevelResult({
    required this.eggs,
    required this.score,
    required this.coins,
    required this.perfect,
  });
  final int eggs;
  final int score;
  final int coins;
  final bool perfect;
}

/// Simple scoring rules per the design doc: eggs give the base score plus
/// bonuses for perfect fills.
class Scoring {
  static LevelResult scoreLevel(GameState state) {
    final int eggs = state.grid
        .expand<String?>((List<String?> row) => row)
        .where((String? v) => v == 'egg')
        .length;
    final int coverage = state.config.totalCells - eggs;
    final int perfectBonus = eggs == state.config.eggCapacity ? 50 : 0;
    final bool perfect = perfectBonus > 0;
    final int score = eggs * 10 + coverage * 2 + perfectBonus;
    final int coins = (eggs / 5).floor() + (perfect ? 10 : 0);
    return LevelResult(
      eggs: eggs,
      score: score,
      coins: coins,
      perfect: perfect,
    );
  }
}
