import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suduko/features/sudoku/data/game_save_repository.dart';
import 'package:suduko/features/sudoku/data/win_history_repository.dart';
import 'package:suduko/features/sudoku/domain/sudoku_saved_game.dart';
import 'package:suduko/features/sudoku/domain/sudoku_win_record.dart';

import 'support/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saved game serializes notes and remains backward compatible', () {
    final notes = List.generate(4, (r) => List.generate(4, (c) => <int>[]));
    notes[0][1] = [2, 3];
    final game = SudokuSavedGame(
      dimension: 4,
      difficultyKey: 'easy',
      mistakes: 1,
      hintsUsed: 2,
      elapsedMs: 5000,
      selectedRow: 0,
      selectedCol: 1,
      highlightDigit: 2,
      givensGrid: copyGrid(givens4),
      currentGrid: copyGrid(givens4),
      solutionGrid: copyGrid(solution4),
      savedAtEpochMs: 42,
      notesGrid: notes,
    );
    final json = game.toJson();
    final restored = SudokuSavedGame.fromJson(json);
    expect(restored.notesGrid[0][1], [2, 3]);
    expect(restored.elapsedMs, 5000);
    expect(restored.difficultyKey, 'easy');

    // Legacy saves have no notesGrid key.
    final legacy = Map<String, dynamic>.from(json)..remove('notesGrid');
    final legacyRestored = SudokuSavedGame.fromJson(legacy);
    expect(legacyRestored.notesGrid, isEmpty);
    expect(legacyRestored.givensGrid, copyGrid(givens4));
  });

  test(
    'game save repository stores and clears a single local snapshot',
    () async {
      final repo = await GameSaveRepository.instance();
      await repo.clear();
      expect(repo.readSync(), isNull);
      final saved = savedGame4();
      await repo.save(saved);
      final read = repo.readSync();
      expect(read, isNotNull);
      expect(read!.dimension, 4);
      expect(read.currentGrid, copyGrid(givens4));
      await repo.clear();
      expect(repo.readSync(), isNull);
    },
  );

  test(
    'win history repository adds, deletes and clears offline records',
    () async {
      final repo = await WinHistoryRepository.instance();
      await repo.clearAll();
      expect(repo.readAllSync(), isEmpty);
      final r1 = SudokuWinRecord.capture(
        difficulty: savedGame4().difficulty,
        elapsed: const Duration(seconds: 12),
        mistakes: 0,
        hintsUsed: 0,
        dimension: 4,
      );
      final r2 = SudokuWinRecord.captureLoss(
        difficulty: savedGame4().difficulty,
        elapsed: const Duration(seconds: 20),
        mistakes: 3,
        hintsUsed: 1,
        dimension: 4,
      );
      await repo.addRecord(r1);
      await repo.addRecord(r2);
      final records = repo.readAllSync();
      expect(records.length, 2);
      expect(records.first.id, r2.id);
      expect(records.last.id, r1.id);
      await repo.deleteById(r2.id);
      expect(repo.readAllSync().map((e) => e.id), [r1.id]);
      await repo.clearAll();
      expect(repo.readAllSync(), isEmpty);
    },
  );
}
