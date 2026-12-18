import 'package:flutter_test/flutter_test.dart';
import 'package:suduko/features/sudoku/domain/sudoku_logic.dart';

import 'support/fixtures.dart';

void main() {
  group('candidates', () {
    test('computes candidates for a 4x4 cell from row, column and box', () {
      final grid = parseGrid('''
1.34
.412
2.43
43.1
''');
      final candidates = SudokuLogic.candidatesFor(
        grid,
        0,
        1,
        boxRows: 2,
        boxCols: 2,
      );
      expect(candidates, {2});
      expect(SudokuLogic.candidatesFor(grid, 2, 1, boxRows: 2, boxCols: 2), {
        1,
      });
      // Filled cells expose no candidates.
      expect(
        SudokuLogic.candidatesFor(grid, 0, 0, boxRows: 2, boxCols: 2),
        isEmpty,
      );
    });

    test('supports non-square boxes for 6x6 and 12x12', () {
      final empty6 = List.generate(6, (_) => List.filled(6, 0));
      final cand6 = SudokuLogic.computeCandidates(
        empty6,
        boxRows: 2,
        boxCols: 3,
      );
      expect(cand6[0][0], {1, 2, 3, 4, 5, 6});

      final grid = List.generate(6, (_) => List.filled(6, 0));
      grid[0][0] = 1;
      final after = SudokuLogic.computeCandidates(grid, boxRows: 2, boxCols: 3);
      expect(after[0][1].contains(1), isFalse);
      expect(after[1][2].contains(1), isFalse); // same 2x3 box
      expect(after[4][5].contains(1), isTrue); // different row/col/box
    });
  });

  group('hints', () {
    test('finds a naked single and explains it', () {
      final grid = copyGrid(solution4);
      grid[0][1] = 0;
      final hint = SudokuLogic.findNextHint(grid, boxRows: 2, boxCols: 2);
      expect(hint, isNotNull);
      expect(hint!.technique, SudokuTechnique.nakedSingle);
      expect(hint.target, const SudokuCellRef(0, 1));
      expect(hint.value, 2);
      expect(hint.isPlacement, isTrue);
      expect(hint.explanation, contains('R1C2'));
      expect(hint.steps, isNotEmpty);
    });

    test('finds a hidden single', () {
      final grid = parseGrid('''
12..
..12
2...
..21
''');
      final hint = SudokuLogic.findNextHint(grid, boxRows: 2, boxCols: 2);
      expect(hint, isNotNull);
      expect(hint!.technique, SudokuTechnique.hiddenSingleRow);
      expect(hint.target, const SudokuCellRef(2, 1));
      expect(hint.value, 1);
    });

    test('prefers a hint that resolves the selected cell', () {
      final grid = copyGrid(puzzle9);
      // R5C5 is a naked single in the opening position.
      final hint = SudokuLogic.findNextHint(
        grid,
        boxRows: 3,
        boxCols: 3,
        preferredCell: const SudokuCellRef(4, 4),
      );
      expect(hint, isNotNull);
      expect(hint!.isPlacement, isTrue);
      expect(hint.target, const SudokuCellRef(4, 4));
      expect(hint.value, solution9[4][4]);
    });

    test('solves the sample 9x9 puzzle using only logical placements', () {
      final grid = copyGrid(puzzle9);
      var placed = 0;
      for (var guard = 0; guard < 100; guard++) {
        final hint = SudokuLogic.findNextHint(grid, boxRows: 3, boxCols: 3);
        if (hint == null || !hint.isPlacement) break;
        final target = hint.target!;
        expect(grid[target.row][target.col], 0);
        expect(
          hint.value,
          solution9[target.row][target.col],
          reason: 'hint placed a wrong digit at $target',
        );
        grid[target.row][target.col] = hint.value!;
        placed++;
      }
      expect(placed, greaterThan(0));
      expect(
        grid.every((row) => row.every((v) => v != 0)),
        isTrue,
        reason: 'expected the easy sample puzzle to solve by singles',
      );
    });

    test(
      'detects every elimination technique and produces valid eliminations',
      () {
        final grid = eliminationGrid;
        final candidates = SudokuLogic.computeCandidates(
          grid,
          boxRows: 3,
          boxCols: 3,
        );
        final hints = SudokuLogic.findHints(grid, boxRows: 3, boxCols: 3);
        final techniques = hints.map((h) => h.technique).toSet();
        expect(
          techniques,
          containsAll(<SudokuTechnique>[
            SudokuTechnique.nakedPair,
            SudokuTechnique.hiddenPair,
            SudokuTechnique.nakedTriple,
            SudokuTechnique.pointingPair,
            SudokuTechnique.boxLineReduction,
            SudokuTechnique.xWing,
          ]),
        );
        for (final hint in hints.where((h) => !h.isPlacement)) {
          expect(hint.isElimination, isTrue);
          expect(hint.eliminations, isNotEmpty);
          for (final elimination in hint.eliminations) {
            final cell = elimination.cell;
            expect(grid[cell.row][cell.col], 0);
            for (final digit in elimination.digits) {
              expect(
                candidates[cell.row][cell.col],
                contains(digit),
                reason: '${hint.technique.name} removed a non-candidate',
              );
            }
          }
        }
      },
    );

    test('returns an elimination hint touching the preferred cell', () {
      final hint = SudokuLogic.findNextHint(
        eliminationGrid,
        boxRows: 3,
        boxCols: 3,
        preferredCell: const SudokuCellRef(6, 1),
      );
      expect(hint, isNotNull);
      expect(hint!.technique.isPlacementTechnique, isFalse);
      expect(
        hint.eliminations.any((e) => e.cell == const SudokuCellRef(6, 1)),
        isTrue,
      );
    });

    test('returns null for a solved or conflicting board', () {
      expect(
        SudokuLogic.findNextHint(solution9, boxRows: 3, boxCols: 3),
        isNull,
      );
      final invalid = copyGrid(solution9);
      invalid[0][1] = invalid[0][0];
      expect(SudokuLogic.findNextHint(invalid, boxRows: 3, boxCols: 3), isNull);
    });
  });

  group('mistakes and conflicts', () {
    test('analyzes row, column and box conflicts', () {
      final grid = parseGrid('''
5........
.........
.........
.........
.........
.........
.........
.........
.........
''');
      final boxConflict = SudokuLogic.analyzeMistake(
        grid,
        1,
        1,
        5,
        boxRows: 3,
        boxCols: 3,
      );
      expect(boxConflict.hasConflicts, isTrue);
      expect(boxConflict.conflicts.single.kind, SudokuConflictKind.box);
      expect(boxConflict.conflicts.single.cell, const SudokuCellRef(0, 0));
      expect(boxConflict.explanation, contains('box'));

      final rowConflict = SudokuLogic.analyzeMistake(
        grid,
        0,
        2,
        5,
        boxRows: 3,
        boxCols: 3,
      );
      expect(
        rowConflict.conflicts.any((c) => c.kind == SudokuConflictKind.row),
        isTrue,
      );
      expect(rowConflict.explanation, contains('row 1'));

      final colGrid = parseGrid('''
5........
.........
.........
.........
.........
.........
.........
.........
.........
''');
      final colConflict = SudokuLogic.analyzeMistake(
        colGrid,
        1,
        0,
        5,
        boxRows: 3,
        boxCols: 3,
      );
      expect(
        colConflict.conflicts.any((c) => c.kind == SudokuConflictKind.column),
        isTrue,
      );
    });

    test('reports a locally valid but wrong digit without conflicts', () {
      final analysis = SudokuLogic.analyzeMistake(
        givens4,
        0,
        1,
        3,
        boxRows: 2,
        boxCols: 2,
      );
      expect(analysis.hasConflicts, isFalse);
      expect(analysis.explanation, contains('not the correct value'));
    });

    test('marks conflicting cells for error highlighting', () {
      expect(
        SudokuLogic.conflictingCellIndexes(givens4, boxRows: 2, boxCols: 2),
        isEmpty,
      );
      final bad = copyGrid(solution4);
      bad[0][1] = 1; // duplicates the 1 in R1C1
      final conflicts = SudokuLogic.conflictingCellIndexes(
        bad,
        boxRows: 2,
        boxCols: 2,
      );
      expect(conflicts, containsAll(<int>[0, 1]));
    });
  });
}
