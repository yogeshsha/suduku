import 'package:flutter_test/flutter_test.dart';
import 'package:suduko/features/sudoku/domain/sudoku_stats.dart';
import 'package:suduko/features/sudoku/domain/sudoku_win_record.dart';

SudokuWinRecord record({
  required String id,
  required bool win,
  required int durationSeconds,
  required String difficulty,
  required int dimension,
  int mistakes = 0,
  int hints = 0,
}) {
  return SudokuWinRecord(
    id: id,
    completedAtEpochMs: 1000,
    durationMs: durationSeconds * 1000,
    difficultyKey: difficulty,
    mistakes: mistakes,
    hintsUsed: hints,
    outcomeKey: win ? 'win' : 'lost',
    dimension: dimension,
  );
}

void main() {
  test('computes totals, win rate, streaks and times', () {
    // Newest first, matching WinHistoryRepository order.
    final records = [
      record(
        id: '1',
        win: true,
        durationSeconds: 90,
        difficulty: 'medium',
        dimension: 9,
      ),
      record(
        id: '2',
        win: true,
        durationSeconds: 60,
        difficulty: 'medium',
        dimension: 9,
        mistakes: 1,
        hints: 2,
      ),
      record(
        id: '3',
        win: false,
        durationSeconds: 30,
        difficulty: 'easy',
        dimension: 4,
        mistakes: 3,
      ),
      record(
        id: '4',
        win: true,
        durationSeconds: 45,
        difficulty: 'easy',
        dimension: 4,
      ),
    ];

    final summary = SudokuStatsCalculator.compute(records);
    expect(summary.totalGames, 4);
    expect(summary.wins, 3);
    expect(summary.losses, 1);
    expect(summary.winRate, closeTo(0.75, 1e-9));
    expect(summary.winRatePercent, closeTo(75, 1e-9));
    expect(summary.currentWinStreak, 2);
    expect(summary.bestWinStreak, 2);
    expect(summary.totalPlayTime, const Duration(seconds: 225));
    expect(summary.bestWinTime, const Duration(seconds: 45));
    expect(summary.averageWinTime, const Duration(seconds: 65));
    expect(summary.totalHints, 2);
    expect(summary.totalMistakes, 4);
    expect(summary.averageHintsPerGame, closeTo(0.5, 1e-9));
    expect(summary.averageMistakesPerGame, closeTo(1.0, 1e-9));
    expect(summary.isEmpty, isFalse);

    expect(summary.byDifficulty.map((g) => g.key), ['easy', 'medium']);
    final easy = summary.byDifficulty.firstWhere((g) => g.key == 'easy');
    expect(easy.totalGames, 2);
    expect(easy.wins, 1);
    expect(easy.losses, 1);
    expect(easy.bestWinTime, const Duration(seconds: 45));
    expect(easy.averageWinTime, const Duration(seconds: 45));
    final medium = summary.byDifficulty.firstWhere((g) => g.key == 'medium');
    expect(medium.wins, 2);
    expect(medium.bestWinTime, const Duration(seconds: 60));
    expect(medium.averageWinTime, const Duration(seconds: 75));

    expect(summary.byDimension.map((g) => g.key), ['4', '9']);
    final dim4 = summary.byDimension.firstWhere((g) => g.key == '4');
    expect(dim4.totalGames, 2);
    expect(dim4.winRate, closeTo(0.5, 1e-9));
  });

  test('handles an empty history and all-loss history', () {
    final empty = SudokuStatsCalculator.compute(const []);
    expect(empty.isEmpty, isTrue);
    expect(empty.winRate, 0);
    expect(empty.bestWinTime, isNull);
    expect(empty.averageWinTime, isNull);
    expect(empty.currentWinStreak, 0);
    expect(empty.bestWinStreak, 0);

    final losses = SudokuStatsCalculator.compute([
      record(
        id: 'a',
        win: false,
        durationSeconds: 20,
        difficulty: 'easy',
        dimension: 4,
        mistakes: 3,
      ),
    ]);
    expect(losses.wins, 0);
    expect(losses.losses, 1);
    expect(losses.winRate, 0);
    expect(losses.bestWinTime, isNull);
    expect(losses.currentWinStreak, 0);
    expect(losses.bestWinStreak, 0);
  });

  test('best streak is tracked across separate winning runs', () {
    final records = [
      record(
        id: '1',
        win: true,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
      record(
        id: '2',
        win: false,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
      record(
        id: '3',
        win: true,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
      record(
        id: '4',
        win: true,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
      record(
        id: '5',
        win: true,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
      record(
        id: '6',
        win: false,
        durationSeconds: 10,
        difficulty: 'easy',
        dimension: 4,
      ),
    ];
    final summary = SudokuStatsCalculator.compute(records);
    expect(summary.currentWinStreak, 1);
    expect(summary.bestWinStreak, 3);
  });
}
