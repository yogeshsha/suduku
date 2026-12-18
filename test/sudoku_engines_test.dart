import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:suduko/features/sudoku/data/sudoku_six_engine.dart';
import 'package:suduko/features/sudoku/domain/game_difficulty.dart';
import 'package:suduko/features/sudoku/domain/sudoku_logic.dart';

int countClues(List<List<int>> grid) {
  var n = 0;
  for (final row in grid) {
    for (final v in row) {
      if (v != 0) n++;
    }
  }
  return n;
}

void main() {
  test('6x6 custom clue target keeps a unique valid solution', () {
    final bundle = SudokuSixBundle.generate(
      GameDifficulty.easy,
      clueTarget: 18,
    );
    expect(bundle.grid.length, 6);
    expect(bundle.solution.length, 6);
    expect(
      SudokuSixBundle.gridSolvedAndValid(
        bundle.solution.map((r) => List<int>.from(r)).toList(),
      ),
      isTrue,
    );
    // Every given must match the solution.
    for (var r = 0; r < 6; r++) {
      for (var c = 0; c < 6; c++) {
        if (bundle.grid[r][c] != 0) {
          expect(bundle.grid[r][c], bundle.solution[r][c]);
        }
      }
    }
    expect(countClues(bundle.grid), lessThanOrEqualTo(18));
    expect(SudokuSixBundle.solutionCount(bundle.grid, 2, Random(1)), 1);
  });

  test('hint engine supports 6x6 shape and matches the solution', () {
    final bundle = SudokuSixBundle.generate(GameDifficulty.medium);
    final hint = SudokuLogic.findNextHint(
      bundle.grid,
      boxRows: SudokuSixBundle.boxRows,
      boxCols: SudokuSixBundle.boxCols,
    );
    if (hint != null && hint.isPlacement) {
      final target = hint.target!;
      expect(hint.value, bundle.solution[target.row][target.col]);
    }
  });
}
