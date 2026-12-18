import 'package:suduko/features/sudoku/domain/sudoku_saved_game.dart';

List<List<int>> parseGrid(String raw) {
  final lines = raw
      .trim()
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return [
    for (final line in lines)
      [
        for (final ch in line.split(''))
          ch == '.' || ch == '0' ? 0 : int.parse(ch),
      ],
  ];
}

List<List<int>> copyGrid(List<List<int>> grid) => [
  for (final row in grid) List<int>.from(row),
];

const solution4Raw = '''
1234
3412
2143
4321
''';

final solution4 = parseGrid(solution4Raw);

final givens4 = parseGrid('''
1..4
.4.2
2.4.
4..1
''');

const puzzle9Raw = '''
530070000
600195000
098000060
800060003
400803001
700020006
060000280
000419005
000080079
''';

const solution9Raw = '''
534678912
672195348
198342567
859761423
426853791
713924856
961537284
287419635
345286179
''';

final puzzle9 = parseGrid(puzzle9Raw);
final solution9 = parseGrid(solution9Raw);

/// Partial board derived from [solution9] that exhibits every elimination
/// technique the engine supports (verified by `SudokuLogic.findHints`).
final eliminationGrid = parseGrid('''
5...789..
67.1..3..
1.8...567
859..14..
42..5..9.
.....485.
....3.284
.....963.
3452861..
''');

SudokuSavedGame savedGame4({
  List<List<int>>? currentGrid,
  List<List<int>>? givensGrid,
  List<List<List<int>>> notesGrid = const [],
  String difficultyKey = 'easy',
  int mistakes = 0,
  int hintsUsed = 0,
}) {
  return SudokuSavedGame(
    dimension: 4,
    difficultyKey: difficultyKey,
    mistakes: mistakes,
    hintsUsed: hintsUsed,
    elapsedMs: 0,
    selectedRow: null,
    selectedCol: null,
    highlightDigit: null,
    givensGrid: copyGrid(givensGrid ?? givens4),
    currentGrid: copyGrid(currentGrid ?? givensGrid ?? givens4),
    solutionGrid: copyGrid(solution4),
    savedAtEpochMs: 1,
    notesGrid: notesGrid,
  );
}
