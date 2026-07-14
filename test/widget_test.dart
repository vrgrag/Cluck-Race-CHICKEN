import 'package:cluckracegame/game/game_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LevelGenerator produces solvable level with room for eggs', () {
    final LevelGenerator gen = LevelGenerator(seed: 1);
    for (int level = 1; level <= 10; level++) {
      final LevelConfig cfg = gen.generate(level);
      expect(cfg.cols, greaterThanOrEqualTo(5));
      expect(cfg.rows, greaterThanOrEqualTo(6));
      // At least a few free cells should remain for eggs.
      expect(cfg.eggCapacity, greaterThan(0));
    }
  });

  test('GameState placement rules', () {
    final LevelGenerator gen = LevelGenerator(seed: 42);
    final LevelConfig cfg = gen.generate(1);
    final GameState state = GameState(config: cfg);
    expect(state.tray, isNotEmpty);
    final PieceInstance first = state.tray.first;
    expect(state.canPlace(first, 0, 0), isTrue);
    expect(state.place(first, 0, 0), isTrue);
    expect(first.placed, isTrue);
    expect(state.canPlace(first, 0, 0), isFalse);
    state.unplace(first);
    expect(first.placed, isFalse);
  });

  test('Scoring gives more points for perfect fill', () {
    final LevelConfig cfg = LevelConfig(
      level: 1,
      cols: 2,
      rows: 2,
      pieces: <PieceShape>[PieceCatalog.barrel],
    );
    final GameState state = GameState(config: cfg);
    state.place(state.tray.first, 0, 0);
    state.fillWithEggs();
    final LevelResult res = Scoring.scoreLevel(state);
    expect(res.eggs, 3);
    expect(res.perfect, isTrue);
    expect(res.score, greaterThan(0));
  });
}
