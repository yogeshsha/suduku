import '../game_difficulty.dart';

/// Compact, non-sensitive snapshot of the current game handed to Jev.
///
/// Deliberately does not include the board, the solution, or any cell
/// values — Jev only ever reasons about gameplay *behavior*, never about
/// Sudoku content. Field set is adapted from the original spec to what
/// [SudokuGameController] actually tracks today; there is no undo/redo or
/// per-move timing in this engine, so those signals are omitted rather than
/// faked.
class SudokuAiState {
  const SudokuAiState({
    required this.difficulty,
    required this.boardDimension,
    required this.maxMistakes,
    required this.mistakes,
    required this.hintsUsed,
    required this.cellsRemaining,
    required this.totalCells,
    required this.elapsedSeconds,
    required this.recentlyMadeMistake,
    required this.recentlyUsedHint,
  });

  final GameDifficulty difficulty;
  final int boardDimension;
  final int maxMistakes;
  final int mistakes;
  final int hintsUsed;
  final int cellsRemaining;
  final int totalCells;
  final int elapsedSeconds;
  final bool recentlyMadeMistake;
  final bool recentlyUsedHint;

  /// Sent as the `state` value of a Jev request. Kept as a plain JSON-safe
  /// map (the TypeSafe API accepts an object for `state`).
  Map<String, dynamic> toJson() => {
    'difficulty': difficulty.name,
    'boardDimension': boardDimension,
    'maxMistakes': maxMistakes,
    'mistakes': mistakes,
    'hintsUsed': hintsUsed,
    'cellsRemaining': cellsRemaining,
    'totalCells': totalCells,
    'progressRatio': totalCells == 0
        ? 0.0
        : ((totalCells - cellsRemaining) / totalCells),
    'elapsedSeconds': elapsedSeconds,
    'recentlyMadeMistake': recentlyMadeMistake,
    'recentlyUsedHint': recentlyUsedHint,
  };
}
