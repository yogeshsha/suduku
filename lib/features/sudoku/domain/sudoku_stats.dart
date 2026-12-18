import 'game_difficulty.dart';
import 'sudoku_win_record.dart';

/// Aggregated stats for one grouping (difficulty or board size).
class SudokuStatsGroup {
  const SudokuStatsGroup({
    required this.key,
    required this.label,
    required this.totalGames,
    required this.wins,
    required this.losses,
    required this.bestWinTime,
    required this.averageWinTime,
    required this.totalHints,
    required this.totalMistakes,
  });

  final String key;
  final String label;
  final int totalGames;
  final int wins;
  final int losses;
  final Duration? bestWinTime;
  final Duration? averageWinTime;
  final int totalHints;
  final int totalMistakes;

  double get winRate => totalGames == 0 ? 0 : wins / totalGames;
}

/// Advanced statistics calculated from the locally stored game history.
class SudokuStatsSummary {
  const SudokuStatsSummary({
    required this.totalGames,
    required this.wins,
    required this.losses,
    required this.currentWinStreak,
    required this.bestWinStreak,
    required this.totalPlayTime,
    required this.bestWinTime,
    required this.averageWinTime,
    required this.totalHints,
    required this.totalMistakes,
    required this.byDifficulty,
    required this.byDimension,
  });

  final int totalGames;
  final int wins;
  final int losses;
  final int currentWinStreak;
  final int bestWinStreak;
  final Duration totalPlayTime;
  final Duration? bestWinTime;
  final Duration? averageWinTime;
  final int totalHints;
  final int totalMistakes;
  final List<SudokuStatsGroup> byDifficulty;
  final List<SudokuStatsGroup> byDimension;

  bool get isEmpty => totalGames == 0;

  double get winRate => totalGames == 0 ? 0 : wins / totalGames;

  double get winRatePercent => winRate * 100;

  double get averageHintsPerGame =>
      totalGames == 0 ? 0 : totalHints / totalGames;

  double get averageMistakesPerGame =>
      totalGames == 0 ? 0 : totalMistakes / totalGames;
}

class SudokuStatsCalculator {
  const SudokuStatsCalculator._();

  static SudokuStatsSummary compute(List<SudokuWinRecord> records) {
    final totalGames = records.length;
    var wins = 0;
    var losses = 0;
    var totalHints = 0;
    var totalMistakes = 0;
    var totalPlayTime = Duration.zero;
    Duration? bestWinTime;
    var winDurationSumUs = 0;

    for (final r in records) {
      totalPlayTime += r.duration;
      totalHints += r.hintsUsed;
      totalMistakes += r.mistakes;
      if (r.isWin) {
        wins++;
        winDurationSumUs += r.duration.inMicroseconds;
        if (bestWinTime == null || r.duration < bestWinTime) {
          bestWinTime = r.duration;
        }
      } else {
        losses++;
      }
    }

    // Records are stored newest first.
    var currentStreak = 0;
    for (final r in records) {
      if (!r.isWin) break;
      currentStreak++;
    }
    var bestStreak = 0;
    var runningStreak = 0;
    for (final r in records.reversed) {
      if (r.isWin) {
        runningStreak++;
        if (runningStreak > bestStreak) bestStreak = runningStreak;
      } else {
        runningStreak = 0;
      }
    }

    final byDifficulty = <SudokuStatsGroup>[];
    for (final difficulty in GameDifficulty.values) {
      final group = records
          .where((r) => r.difficultyKey == difficulty.name)
          .toList();
      if (group.isEmpty) continue;
      byDifficulty.add(
        _group(key: difficulty.name, label: difficulty.title, records: group),
      );
    }

    final dimensions = records.map((r) => r.dimension).toSet().toList()..sort();
    final byDimension = <SudokuStatsGroup>[
      for (final dim in dimensions)
        _group(
          key: '$dim',
          label: '$dim×$dim',
          records: records.where((r) => r.dimension == dim).toList(),
        ),
    ];

    return SudokuStatsSummary(
      totalGames: totalGames,
      wins: wins,
      losses: losses,
      currentWinStreak: currentStreak,
      bestWinStreak: bestStreak,
      totalPlayTime: totalPlayTime,
      bestWinTime: bestWinTime,
      averageWinTime: wins == 0
          ? null
          : Duration(microseconds: winDurationSumUs ~/ wins),
      totalHints: totalHints,
      totalMistakes: totalMistakes,
      byDifficulty: byDifficulty,
      byDimension: byDimension,
    );
  }

  static SudokuStatsGroup _group({
    required String key,
    required String label,
    required List<SudokuWinRecord> records,
  }) {
    var wins = 0;
    var losses = 0;
    var hints = 0;
    var mistakes = 0;
    Duration? best;
    var winSumUs = 0;
    for (final r in records) {
      hints += r.hintsUsed;
      mistakes += r.mistakes;
      if (r.isWin) {
        wins++;
        winSumUs += r.duration.inMicroseconds;
        if (best == null || r.duration < best) best = r.duration;
      } else {
        losses++;
      }
    }
    return SudokuStatsGroup(
      key: key,
      label: label,
      totalGames: records.length,
      wins: wins,
      losses: losses,
      bestWinTime: best,
      averageWinTime: wins == 0
          ? null
          : Duration(microseconds: winSumUs ~/ wins),
      totalHints: hints,
      totalMistakes: mistakes,
    );
  }
}
