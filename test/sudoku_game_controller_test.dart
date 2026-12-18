import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suduko/features/sudoku/application/sudoku_game_controller.dart';
import 'package:suduko/features/sudoku/domain/game_difficulty.dart';
import 'package:suduko/features/sudoku/domain/sudoku_board_size.dart';
import 'package:suduko/features/sudoku/domain/sudoku_logic.dart';
import 'package:suduko/features/sudoku/domain/sudoku_saved_game.dart';

import 'support/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<SudokuGameController> resume(
    SudokuSavedGame saved, {
    SudokuBoardSize boardSize = SudokuBoardSize.dim4,
  }) async {
    final controller = SudokuGameController(boardSize: boardSize);
    addTearDown(controller.dispose);
    await controller.resumeGame(saved);
    return controller;
  }

  group('undo and redo', () {
    test('restores placements and clears redo after a new move', () async {
      final controller = await resume(savedGame4());
      controller.setDifficulty(GameDifficulty.easy);
      controller.selectCell(0, 1);
      controller.inputDigit(2);
      expect(controller.cellAt(0, 1), 2);
      expect(controller.canUndo, isTrue);
      expect(controller.canRedo, isFalse);

      controller.undo();
      expect(controller.cellAt(0, 1), 0);
      expect(controller.canUndo, isFalse);
      expect(controller.canRedo, isTrue);

      controller.redo();
      expect(controller.cellAt(0, 1), 2);
      expect(controller.canUndo, isTrue);

      controller.undo();
      controller.selectCell(0, 1);
      controller.inputDigit(2);
      expect(controller.cellAt(0, 1), 2);
      expect(controller.canRedo, isFalse);
    });

    test('checkpoint returns to the saved position in one step', () async {
      final controller = await resume(savedGame4());
      controller.selectCell(0, 1);
      controller.inputDigit(2);
      expect(controller.hasCheckpoint, isFalse);
      controller.setCheckpoint();
      expect(controller.hasCheckpoint, isTrue);
      expect(controller.canUndoToCheckpoint, isTrue);

      controller.selectCell(0, 2);
      controller.inputDigit(3);
      controller.selectCell(2, 1);
      controller.inputDigit(1);
      expect(controller.cellAt(0, 1), 2);
      expect(controller.cellAt(0, 2), 3);
      expect(controller.cellAt(2, 1), 1);

      controller.undoToCheckpoint();
      expect(controller.cellAt(0, 1), 2);
      expect(controller.cellAt(0, 2), 0);
      expect(controller.cellAt(2, 1), 0);
      expect(controller.hasCheckpoint, isTrue);
      expect(controller.canPlay, isTrue);
      expect(controller.canUndo, isTrue);
    });

    test('undoes erases and notes changes', () async {
      final controller = await resume(savedGame4());
      controller.selectCell(0, 1);
      controller.toggleNotesMode();
      controller.inputDigit(2);
      expect(controller.notesAt(0, 1), {2});
      controller.inputDigit(3);
      expect(controller.notesAt(0, 1), {2, 3});
      controller.undo();
      expect(controller.notesAt(0, 1), {2});
      controller.undo();
      expect(controller.notesAt(0, 1), isEmpty);

      controller.toggleNotesMode();
      controller.selectCell(0, 1);
      controller.inputDigit(2);
      controller.clearCell();
      expect(controller.cellAt(0, 1), 0);
      controller.undo();
      expect(controller.cellAt(0, 1), 2);
    });
  });

  group('notes', () {
    test(
      'toggles manual pencil marks and places digits when notes is off',
      () async {
        final controller = await resume(savedGame4());
        controller.selectCell(0, 1);
        controller.toggleNotesMode();
        expect(controller.notesMode, isTrue);
        controller.inputDigit(2);
        expect(controller.cellAt(0, 1), 0);
        expect(controller.notesAt(0, 1), {2});
        controller.inputDigit(2);
        expect(controller.notesAt(0, 1), isEmpty);
        controller.inputDigit(3);
        expect(controller.notesAt(0, 1), {3});
        controller.toggleNotesMode();
        controller.inputDigit(2);
        expect(controller.cellAt(0, 1), 2);
        expect(controller.notesAt(0, 1), isEmpty);
      },
    );

    test(
      'automatic notes keep candidates current and persist in snapshots',
      () async {
        final controller = await resume(savedGame4());
        controller.configureGameplay(
          autoNotes: true,
          errorHighlighting: true,
          strictMistakes: false,
        );
        expect(controller.autoNotes, isTrue);
        expect(controller.notesAt(0, 1), {2, 3});
        controller.selectCell(0, 1);
        controller.inputDigit(2);
        expect(controller.notesAt(0, 1), isEmpty);
        expect(controller.notesAt(0, 2), {3});
        expect(controller.notesAt(2, 3), {3});
      },
    );

    test('restores notes saved in a game snapshot', () async {
      final notes = List.generate(4, (r) => List.generate(4, (c) => <int>[]));
      notes[0][1] = [2, 3];
      notes[2][3] = [1];
      final controller = await resume(savedGame4(notesGrid: notes));
      expect(controller.notesAt(0, 1), {2, 3});
      expect(controller.notesAt(2, 3), {1});
      expect(controller.notesAt(1, 0), isEmpty);
    });
  });

  group('mistakes and error feedback', () {
    test('analyzes conflicts and highlights conflicting cells', () async {
      final controller = await resume(savedGame4());
      controller.selectCell(0, 1);
      controller.inputDigit(1); // 1 already in row 1 at R1C1
      expect(controller.cellAt(0, 1), 0);
      expect(controller.mistakes, 1);
      expect(controller.pendingMistakeAck, 1);
      final analysis = controller.lastMistakeAnalysis;
      expect(analysis, isNotNull);
      expect(analysis!.conflicts, isNotEmpty);
      expect(
        analysis.conflicts.any((c) => c.kind == SudokuConflictKind.row),
        isTrue,
      );
      expect(controller.conflictCellIndexes, contains(0)); // R1C1
      expect(controller.conflictCellIndexes, contains(1)); // R1C2
      expect(controller.lastMistakeAnalysis!.explanation, contains('row 1'));
    });

    test(
      'strict mistake mode rejects locally valid wrong digits by default',
      () async {
        final controller = await resume(savedGame4());
        expect(controller.strictMistakes, isTrue);
        controller.selectCell(0, 1);
        controller.inputDigit(3); // locally valid, but solution is 2
        expect(controller.cellAt(0, 1), 0);
        expect(controller.mistakes, 1);
        expect(controller.lastMistakeAnalysis, isNotNull);
        expect(controller.lastMistakeAnalysis!.hasConflicts, isFalse);
      },
    );

    test(
      'opting out of strict checking allows locally legal wrong digits',
      () async {
        final controller = await resume(savedGame4());
        controller.configureGameplay(
          autoNotes: false,
          errorHighlighting: true,
          strictMistakes: false,
        );
        controller.selectCell(0, 1);
        controller.inputDigit(3); // locally legal, not the solution
        expect(controller.cellAt(0, 1), 3);
        expect(controller.mistakes, 0);
      },
    );

    test('losing all hearts ends the game', () async {
      final controller = await resume(savedGame4(mistakes: 2));
      controller.selectCell(0, 1);
      controller.inputDigit(1);
      expect(controller.mistakes, 3);
      expect(controller.isGameOver, isTrue);
      expect(controller.pendingOutcome, SudokuGameOutcome.lost);
    });
  });

  group('hints', () {
    test('smart hint uses logic first and applies correctly', () async {
      final controller = await resume(savedGame4());
      controller.configureGameplay(
        autoNotes: true,
        errorHighlighting: true,
        strictMistakes: false,
      );
      controller.selectCell(0, 1);
      final hint = controller.computeSmartHint();
      expect(hint, isNotNull);
      expect(controller.activeHint, hint);
      expect(controller.hintCardVisible, isTrue);
      expect(hint!.isPlacement, isTrue);
      expect(hint.value, solution4[hint.target!.row][hint.target!.col]);
      expect(controller.applySmartHint(), isTrue);
      expect(controller.hintsUsed, 1);
      expect(controller.activeHint, isNull);
      final target = hint.target!;
      expect(controller.cellAt(target.row, target.col), hint.value);
      expect(controller.canUndo, isTrue);
    });

    test('applies elimination hints to pencil marks', () async {
      final saved = SudokuSavedGame(
        dimension: 9,
        difficultyKey: 'medium',
        mistakes: 0,
        hintsUsed: 0,
        elapsedMs: 0,
        selectedRow: null,
        selectedCol: null,
        highlightDigit: null,
        givensGrid: copyGrid(eliminationGrid),
        currentGrid: copyGrid(eliminationGrid),
        solutionGrid: copyGrid(solution9),
        savedAtEpochMs: 1,
      );
      final controller = await resume(saved, boardSize: SudokuBoardSize.dim9);
      controller.configureGameplay(
        autoNotes: true,
        errorHighlighting: true,
        strictMistakes: false,
      );
      // R7C2 is involved in an elimination technique but not a placement.
      controller.selectCell(6, 1);
      final hint = controller.computeSmartHint();
      expect(hint, isNotNull);
      expect(hint!.isElimination, isTrue);
      final before = controller.notesAt(6, 1).toSet();
      expect(before, isNotEmpty);
      expect(controller.applySmartHint(), isTrue);
      expect(controller.hintsUsed, 1);
      for (final elimination in hint.eliminations) {
        final remaining = controller.notesAt(
          elimination.cell.row,
          elimination.cell.col,
        );
        for (final digit in elimination.digits) {
          expect(remaining.contains(digit), isFalse);
        }
      }
      // Board digits are unchanged by a pure elimination hint.
      expect(controller.cellAt(6, 1), 0);
    });

    test(
      'peekSolutionValue reads the solution without mutating the board',
      () async {
        final controller = await resume(savedGame4());
        expect(controller.peekSolutionValue(0, 1), 2);
        expect(controller.peekSolutionValue(3, 3), 1);
        expect(controller.peekSolutionValue(-1, 0), isNull);
        expect(controller.cellAt(0, 1), 0);
        expect(controller.hintsUsed, 0);
        expect(controller.canUndo, isFalse);
      },
    );

    test('Cubby hint reveals the selected cell from the solution', () async {
      final controller = await resume(savedGame4());
      controller.selectCell(0, 1);
      controller.applyHint();
      expect(controller.cellAt(0, 1), 2);
      expect(controller.hintsUsed, 1);
      expect(controller.activeHint?.technique, SudokuTechnique.solutionReveal);
      expect(controller.hintCardVisible, isFalse);
      expect(controller.canUndo, isTrue);
    });

    test('winning via smart hint sets outcome and stops play', () async {
      final current = copyGrid(solution4);
      current[0][1] = 0;
      final controller = await resume(savedGame4(currentGrid: current));
      controller.selectCell(0, 1);
      final hint = controller.computeSmartHint();
      expect(hint, isNotNull);
      expect(hint!.technique, SudokuTechnique.nakedSingle);
      expect(hint.target, const SudokuCellRef(0, 1));
      expect(hint.value, 2);
      expect(controller.applySmartHint(), isTrue);
      expect(controller.isPuzzleComplete, isTrue);
      expect(controller.pendingOutcome, SudokuGameOutcome.won);
      expect(controller.canPlay, isFalse);
    });

    test('reveals the full solution and wins', () async {
      final controller = await resume(savedGame4());
      controller.revealFullSolution();
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 4; c++) {
          expect(controller.cellAt(r, c), solution4[r][c]);
        }
      }
      expect(controller.pendingOutcome, SudokuGameOutcome.won);
      expect(controller.hintsUsed, 8);
    });
  });

  group('winning', () {
    test('completes the puzzle with the final digit', () async {
      final current = copyGrid(solution4);
      current[0][1] = 0;
      final controller = await resume(savedGame4(currentGrid: current));
      controller.selectCell(0, 1);
      controller.inputDigit(2);
      expect(controller.cellAt(0, 1), 2);
      expect(controller.isPuzzleComplete, isTrue);
      expect(controller.pendingOutcome, SudokuGameOutcome.won);
      expect(controller.canPlay, isFalse);
      expect(controller.canUndo, isFalse);
    });
  });
}
