/// Pure Dart Sudoku reasoning helpers shared by the hint system, notes,
/// mistake analysis and error highlighting.
///
/// All grids are square `List<List<int>>` boards where `0` is empty. The
/// helpers support every board shape the app ships: 4×4 (2×2 boxes), 6×6
/// (2×3), 9×9 (3×3) and 12×12 (3×4).
library;

/// A logical solving technique that can explain a hint.
enum SudokuTechnique {
  nakedSingle,
  hiddenSingleRow,
  hiddenSingleColumn,
  hiddenSingleBox,
  nakedPair,
  hiddenPair,
  nakedTriple,
  pointingPair,
  boxLineReduction,
  xWing,
  solutionReveal,
}

extension SudokuTechniqueX on SudokuTechnique {
  String get label => switch (this) {
    SudokuTechnique.nakedSingle => 'Naked single',
    SudokuTechnique.hiddenSingleRow => 'Hidden single · row',
    SudokuTechnique.hiddenSingleColumn => 'Hidden single · column',
    SudokuTechnique.hiddenSingleBox => 'Hidden single · box',
    SudokuTechnique.nakedPair => 'Naked pair',
    SudokuTechnique.hiddenPair => 'Hidden pair',
    SudokuTechnique.nakedTriple => 'Naked triple',
    SudokuTechnique.pointingPair => 'Pointing pair/triple',
    SudokuTechnique.boxLineReduction => 'Box-line reduction',
    SudokuTechnique.xWing => 'X-Wing',
    SudokuTechnique.solutionReveal => 'Solution reveal',
  };

  /// True when the technique places a digit; false when it only eliminates
  /// candidates.
  bool get isPlacementTechnique => switch (this) {
    SudokuTechnique.nakedSingle ||
    SudokuTechnique.hiddenSingleRow ||
    SudokuTechnique.hiddenSingleColumn ||
    SudokuTechnique.hiddenSingleBox ||
    SudokuTechnique.solutionReveal => true,
    _ => false,
  };
}

/// Zero-based cell coordinate with value equality.
class SudokuCellRef {
  const SudokuCellRef(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is SudokuCellRef && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'R${row + 1}C${col + 1}';
}

/// Candidates removed from [cell] by a hint.
class SudokuElimination {
  const SudokuElimination({required this.cell, required this.digits});

  final SudokuCellRef cell;
  final List<int> digits;

  @override
  String toString() => '$cell: ${digits.join(', ')}';
}

/// A single explainable hint produced by [SudokuLogic.findNextHint].
class SudokuHint {
  const SudokuHint({
    required this.technique,
    required this.title,
    required this.explanation,
    required this.steps,
    this.target,
    this.value,
    this.highlightCells = const [],
    this.unitCells = const [],
    this.eliminations = const [],
  });

  final SudokuTechnique technique;
  final String title;
  final String explanation;
  final List<String> steps;

  /// Cell that receives [value] for placement hints.
  final SudokuCellRef? target;
  final int? value;

  /// Primary cells the hint talks about (target or pattern cells).
  final List<SudokuCellRef> highlightCells;

  /// Related unit cells for soft highlighting.
  final List<SudokuCellRef> unitCells;

  /// Candidate removals for elimination hints.
  final List<SudokuElimination> eliminations;

  bool get isPlacement => target != null && value != null;

  bool get isElimination => eliminations.isNotEmpty;

  @override
  String toString() => 'SudokuHint(${technique.name}, $title)';
}

enum SudokuConflictKind { row, column, box }

class SudokuConflict {
  const SudokuConflict({required this.cell, required this.kind});

  /// The existing cell that already holds the clashing digit.
  final SudokuCellRef cell;
  final SudokuConflictKind kind;

  @override
  bool operator ==(Object other) =>
      other is SudokuConflict && other.cell == cell && other.kind == kind;

  @override
  int get hashCode => Object.hash(cell, kind);
}

/// Explanation of why a digit was rejected at a cell.
class SudokuMistakeAnalysis {
  const SudokuMistakeAnalysis({
    required this.row,
    required this.col,
    required this.digit,
    required this.conflicts,
  });

  final int row;
  final int col;
  final int digit;
  final List<SudokuConflict> conflicts;

  SudokuCellRef get cell => SudokuCellRef(row, col);

  bool get hasConflicts => conflicts.isNotEmpty;

  /// Human-readable explanation of every conflict found.
  String get explanation {
    if (conflicts.isEmpty) {
      return 'Digit $digit fits the local row, column and box rules, but it is '
          'not the correct value for $cell.';
    }
    final parts = <String>[];
    for (final kind in SudokuConflictKind.values) {
      final matches = conflicts.where((c) => c.kind == kind).toList();
      if (matches.isEmpty) continue;
      final where = switch (kind) {
        SudokuConflictKind.row => 'row ${row + 1}',
        SudokuConflictKind.column => 'column ${col + 1}',
        SudokuConflictKind.box => 'this box',
      };
      final cells = matches.map((m) => m.cell.toString()).join(', ');
      parts.add('digit $digit already appears in $where at $cells');
    }
    return 'That move breaks the rules: ${parts.join('; ')}.';
  }
}

/// Pure logic for candidates, conflicts, mistake analysis and hints.
class SudokuLogic {
  const SudokuLogic._();

  /// All candidates for every cell; filled cells get an empty set.
  static List<List<Set<int>>> computeCandidates(
    List<List<int>> grid, {
    required int boxRows,
    required int boxCols,
  }) {
    final dim = grid.length;
    final candidates = List.generate(
      dim,
      (_) => List.generate(dim, (_) => <int>{}),
    );
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (grid[r][c] != 0) continue;
        final used = <int>{};
        for (var i = 0; i < dim; i++) {
          final rowValue = grid[r][i];
          if (rowValue != 0) used.add(rowValue);
          final colValue = grid[i][c];
          if (colValue != 0) used.add(colValue);
        }
        final boxRowStart = (r ~/ boxRows) * boxRows;
        final boxColStart = (c ~/ boxCols) * boxCols;
        for (var i = boxRowStart; i < boxRowStart + boxRows; i++) {
          for (var j = boxColStart; j < boxColStart + boxCols; j++) {
            final v = grid[i][j];
            if (v != 0) used.add(v);
          }
        }
        for (var d = 1; d <= dim; d++) {
          if (!used.contains(d)) candidates[r][c].add(d);
        }
      }
    }
    return candidates;
  }

  /// Candidates for a single empty cell.
  static Set<int> candidatesFor(
    List<List<int>> grid,
    int row,
    int col, {
    required int boxRows,
    required int boxCols,
  }) {
    final dim = grid.length;
    if (grid[row][col] != 0) return <int>{};
    final used = <int>{};
    for (var i = 0; i < dim; i++) {
      if (grid[row][i] != 0) used.add(grid[row][i]);
      if (grid[i][col] != 0) used.add(grid[i][col]);
    }
    final boxRowStart = (row ~/ boxRows) * boxRows;
    final boxColStart = (col ~/ boxCols) * boxCols;
    for (var i = boxRowStart; i < boxRowStart + boxRows; i++) {
      for (var j = boxColStart; j < boxColStart + boxCols; j++) {
        if (grid[i][j] != 0) used.add(grid[i][j]);
      }
    }
    return {
      for (var d = 1; d <= dim; d++)
        if (!used.contains(d)) d,
    };
  }

  /// Existing peers that already contain [value].
  static List<SudokuConflict> conflictsFor(
    List<List<int>> grid,
    int row,
    int col,
    int value, {
    required int boxRows,
    required int boxCols,
  }) {
    final dim = grid.length;
    final conflicts = <SudokuConflict>[];
    if (value < 1 || value > dim) return conflicts;
    for (var c = 0; c < dim; c++) {
      if (c != col && grid[row][c] == value) {
        conflicts.add(
          SudokuConflict(
            cell: SudokuCellRef(row, c),
            kind: SudokuConflictKind.row,
          ),
        );
      }
    }
    for (var r = 0; r < dim; r++) {
      if (r != row && grid[r][col] == value) {
        conflicts.add(
          SudokuConflict(
            cell: SudokuCellRef(r, col),
            kind: SudokuConflictKind.column,
          ),
        );
      }
    }
    final boxRowStart = (row ~/ boxRows) * boxRows;
    final boxColStart = (col ~/ boxCols) * boxCols;
    for (var r = boxRowStart; r < boxRowStart + boxRows; r++) {
      for (var c = boxColStart; c < boxColStart + boxCols; c++) {
        if (r == row || c == col) continue;
        if (grid[r][c] == value) {
          conflicts.add(
            SudokuConflict(
              cell: SudokuCellRef(r, c),
              kind: SudokuConflictKind.box,
            ),
          );
        }
      }
    }
    return conflicts;
  }

  static SudokuMistakeAnalysis analyzeMistake(
    List<List<int>> grid,
    int row,
    int col,
    int digit, {
    required int boxRows,
    required int boxCols,
  }) {
    return SudokuMistakeAnalysis(
      row: row,
      col: col,
      digit: digit,
      conflicts: conflictsFor(
        grid,
        row,
        col,
        digit,
        boxRows: boxRows,
        boxCols: boxCols,
      ),
    );
  }

  /// Cell indexes (`row * dim + col`) that currently violate a row, column
  /// or box constraint.
  static Set<int> conflictingCellIndexes(
    List<List<int>> grid, {
    required int boxRows,
    required int boxCols,
  }) {
    final dim = grid.length;
    final conflicts = <int>{};
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        final v = grid[r][c];
        if (v == 0) continue;
        for (var i = 0; i < dim; i++) {
          if (i != c && grid[r][i] == v) {
            conflicts.add(r * dim + c);
            conflicts.add(r * dim + i);
          }
          if (i != r && grid[i][c] == v) {
            conflicts.add(r * dim + c);
            conflicts.add(i * dim + c);
          }
        }
        final br = (r ~/ boxRows) * boxRows;
        final bc = (c ~/ boxCols) * boxCols;
        for (var i = br; i < br + boxRows; i++) {
          for (var j = bc; j < bc + boxCols; j++) {
            if ((i != r || j != c) && grid[i][j] == v) {
              conflicts.add(r * dim + c);
              conflicts.add(i * dim + j);
            }
          }
        }
      }
    }
    return conflicts;
  }

  /// Finds the next explainable hint.
  ///
  /// Placement techniques are preferred. When [preferredCell] is supplied the
  /// search first tries to find a hint that directly involves that cell, then
  /// falls back to recommending the easiest next move anywhere on the board.
  /// Returns `null` when the board already has conflicts or no listed
  /// technique can make progress.
  static SudokuHint? findNextHint(
    List<List<int>> grid, {
    required int boxRows,
    required int boxCols,
    SudokuCellRef? preferredCell,
  }) {
    final dim = grid.length;
    if (dim == 0 || grid.any((row) => row.length != dim)) return null;
    if (conflictingCellIndexes(
      grid,
      boxRows: boxRows,
      boxCols: boxCols,
    ).isNotEmpty) {
      return null;
    }
    final candidates = computeCandidates(
      grid,
      boxRows: boxRows,
      boxCols: boxCols,
    );
    final units = _buildUnits(dim, boxRows, boxCols);
    final placements = _findPlacementHints(
      grid,
      candidates,
      dim,
      boxRows,
      boxCols,
      units,
    );

    if (preferredCell != null) {
      for (final hint in placements) {
        if (hint.target == preferredCell) return hint;
      }
    }

    final eliminations = _findEliminationHints(
      grid,
      candidates,
      dim,
      boxRows,
      boxCols,
      units,
    );
    if (preferredCell != null) {
      for (final hint in eliminations) {
        if (_hintTouchesCell(hint, preferredCell)) return hint;
      }
    }
    if (placements.isNotEmpty) return placements.first;
    if (eliminations.isNotEmpty) return eliminations.first;
    return null;
  }

  /// Returns the requested technique's hint when available, useful for tests
  /// and diagnostics.
  static List<SudokuHint> findHints(
    List<List<int>> grid, {
    required int boxRows,
    required int boxCols,
  }) {
    final dim = grid.length;
    if (dim == 0) return const [];
    final candidates = computeCandidates(
      grid,
      boxRows: boxRows,
      boxCols: boxCols,
    );
    final units = _buildUnits(dim, boxRows, boxCols);
    return [
      ..._findPlacementHints(grid, candidates, dim, boxRows, boxCols, units),
      ..._findEliminationHints(grid, candidates, dim, boxRows, boxCols, units),
    ];
  }

  static bool _hintTouchesCell(SudokuHint hint, SudokuCellRef cell) {
    if (hint.target == cell) return true;
    if (hint.highlightCells.contains(cell)) return true;
    return hint.eliminations.any((e) => e.cell == cell);
  }

  static List<SudokuHint> _findPlacementHints(
    List<List<int>> grid,
    List<List<Set<int>>> candidates,
    int dim,
    int boxRows,
    int boxCols,
    List<_Unit> units,
  ) {
    final hints = <SudokuHint>[];

    // 1. Naked singles.
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (grid[r][c] != 0) continue;
        final cand = candidates[r][c];
        if (cand.length != 1) continue;
        final value = cand.first;
        final target = SudokuCellRef(r, c);
        final peers = peersOf(target, dim, boxRows, boxCols);
        hints.add(
          SudokuHint(
            technique: SudokuTechnique.nakedSingle,
            title: SudokuTechnique.nakedSingle.label,
            explanation:
                '$target has only one possible digit left: $value. Every other '
                'digit already appears in its row, column or box.',
            steps: [
              'Look at $target.',
              'Its row, column and box together already contain every digit '
                  'except $value.',
              'Only $value can go there.',
            ],
            target: target,
            value: value,
            highlightCells: [target],
            unitCells: peers,
          ),
        );
      }
    }

    // 2. Hidden singles in rows, columns and boxes.
    for (final unit in units) {
      if (unit.kind == _UnitKind.box) continue;
      final empties = unit.cells
          .where((cell) => grid[cell.row][cell.col] == 0)
          .toList();
      if (empties.isEmpty) continue;
      for (var d = 1; d <= dim; d++) {
        final matches = empties
            .where((cell) => candidates[cell.row][cell.col].contains(d))
            .toList();
        if (matches.length != 1) continue;
        final target = matches.first;
        // A naked single already explains this cell more directly.
        if (candidates[target.row][target.col].length == 1) continue;
        final technique = unit.kind == _UnitKind.row
            ? SudokuTechnique.hiddenSingleRow
            : SudokuTechnique.hiddenSingleColumn;
        hints.add(
          SudokuHint(
            technique: technique,
            title: technique.label,
            explanation:
                'In ${unit.label}, digit $d can only go in $target. Every '
                'other empty cell in the ${unit.kind == _UnitKind.row ? 'row' : 'column'} '
                'already sees a $d in its column, row or box.',
            steps: [
              'Scan ${unit.label} for the digit $d.',
              'All other empty cells in ${unit.label} cannot hold $d.',
              'Place $d in $target.',
            ],
            target: target,
            value: d,
            highlightCells: [target],
            unitCells: unit.cells.where((cell) => cell != target).toList(),
          ),
        );
      }
    }

    // Hidden singles in boxes.
    for (final unit in units.where((u) => u.kind == _UnitKind.box)) {
      final empties = unit.cells
          .where((cell) => grid[cell.row][cell.col] == 0)
          .toList();
      if (empties.isEmpty) continue;
      for (var d = 1; d <= dim; d++) {
        final matches = empties
            .where((cell) => candidates[cell.row][cell.col].contains(d))
            .toList();
        if (matches.length != 1) continue;
        final target = matches.first;
        if (candidates[target.row][target.col].length == 1) continue;
        hints.add(
          SudokuHint(
            technique: SudokuTechnique.hiddenSingleBox,
            title: SudokuTechnique.hiddenSingleBox.label,
            explanation:
                'In ${unit.label}, digit $d can only go in $target. The other '
                'cells in the box already see $d somewhere else.',
            steps: [
              'Scan ${unit.label} for the digit $d.',
              '$d is ruled out of every other empty cell in the box.',
              'Place $d in $target.',
            ],
            target: target,
            value: d,
            highlightCells: [target],
            unitCells: unit.cells.where((cell) => cell != target).toList(),
          ),
        );
      }
    }

    return hints;
  }

  static List<SudokuHint> _findEliminationHints(
    List<List<int>> grid,
    List<List<Set<int>>> candidates,
    int dim,
    int boxRows,
    int boxCols,
    List<_Unit> units,
  ) {
    final hints = <SudokuHint>[];

    // Naked pairs.
    for (final unit in units) {
      final empties = unit.cells
          .where((cell) => grid[cell.row][cell.col] == 0)
          .toList();
      for (var i = 0; i < empties.length; i++) {
        final a = empties[i];
        final candA = candidates[a.row][a.col];
        if (candA.length != 2) continue;
        for (var j = i + 1; j < empties.length; j++) {
          final b = empties[j];
          final candB = candidates[b.row][b.col];
          if (candB.length != 2 || !_sameIntSet(candA, candB)) continue;
          final digits = candA.toList()..sort();
          final eliminations = <SudokuElimination>[];
          for (final other in empties) {
            if (other == a || other == b) continue;
            final hit =
                candidates[other.row][other.col].intersection(candA).toList()
                  ..sort();
            if (hit.isNotEmpty) {
              eliminations.add(SudokuElimination(cell: other, digits: hit));
            }
          }
          if (eliminations.isEmpty) continue;
          final digitLabel = digits.join(' and ');
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.nakedPair,
              title: SudokuTechnique.nakedPair.label,
              explanation:
                  'In ${unit.label}, $a and $b can only contain $digitLabel. '
                  'Those two digits must take those two cells, so they can be '
                  'removed from every other cell in ${unit.label}.',
              steps: [
                'Find $a and $b in ${unit.label}.',
                'Both cells have exactly the candidates $digitLabel.',
                'Remove $digitLabel from the other empty cells in ${unit.label}.',
              ],
              highlightCells: [a, b],
              unitCells: unit.cells
                  .where((cell) => cell != a && cell != b)
                  .toList(),
              eliminations: eliminations,
            ),
          );
        }
      }
    }

    // Hidden pairs.
    for (final unit in units) {
      final empties = unit.cells
          .where((cell) => grid[cell.row][cell.col] == 0)
          .toList();
      for (var d1 = 1; d1 <= dim; d1++) {
        for (var d2 = d1 + 1; d2 <= dim; d2++) {
          final cells = empties
              .where(
                (cell) =>
                    candidates[cell.row][cell.col].contains(d1) ||
                    candidates[cell.row][cell.col].contains(d2),
              )
              .toList();
          if (cells.length != 2) continue;
          final a = cells[0];
          final b = cells[1];
          final candA = candidates[a.row][a.col];
          final candB = candidates[b.row][b.col];
          if (!candA.containsAll({d1, d2}) || !candB.containsAll({d1, d2})) {
            continue;
          }
          final eliminations = <SudokuElimination>[];
          for (final cell in cells) {
            final extra = candidates[cell.row][cell.col].difference({
              d1,
              d2,
            }).toList()..sort();
            if (extra.isNotEmpty) {
              eliminations.add(SudokuElimination(cell: cell, digits: extra));
            }
          }
          if (eliminations.isEmpty) continue;
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.hiddenPair,
              title: SudokuTechnique.hiddenPair.label,
              explanation:
                  'In ${unit.label}, digits $d1 and $d2 can only appear in $a '
                  'and $b. They form a hidden pair, so all other candidates can '
                  'be removed from those two cells.',
              steps: [
                'Check where $d1 and $d2 can go in ${unit.label}.',
                'Only $a and $b are possible for both digits.',
                'Remove every other candidate from $a and $b.',
              ],
              highlightCells: cells,
              unitCells: unit.cells
                  .where((cell) => !cells.contains(cell))
                  .toList(),
              eliminations: eliminations,
            ),
          );
        }
      }
    }

    // Naked triples.
    for (final unit in units) {
      final empties = unit.cells
          .where((cell) => grid[cell.row][cell.col] == 0)
          .toList();
      final candidatesCells = empties.where((cell) {
        final len = candidates[cell.row][cell.col].length;
        return len >= 2 && len <= 3;
      }).toList();
      for (var i = 0; i < candidatesCells.length; i++) {
        for (var j = i + 1; j < candidatesCells.length; j++) {
          for (var k = j + 1; k < candidatesCells.length; k++) {
            final a = candidatesCells[i];
            final b = candidatesCells[j];
            final c = candidatesCells[k];
            final union = <int>{
              ...candidates[a.row][a.col],
              ...candidates[b.row][b.col],
              ...candidates[c.row][c.col],
            };
            if (union.length != 3) continue;
            final patternCells = {a, b, c};
            final eliminations = <SudokuElimination>[];
            for (final other in empties) {
              if (patternCells.contains(other)) continue;
              final hit =
                  candidates[other.row][other.col].intersection(union).toList()
                    ..sort();
              if (hit.isNotEmpty) {
                eliminations.add(SudokuElimination(cell: other, digits: hit));
              }
            }
            if (eliminations.isEmpty) continue;
            final digits = union.toList()..sort();
            hints.add(
              SudokuHint(
                technique: SudokuTechnique.nakedTriple,
                title: SudokuTechnique.nakedTriple.label,
                explanation:
                    'In ${unit.label}, $a, $b and $c share only the candidates '
                    '${digits.join(', ')}. Those three digits are locked into '
                    'these three cells.',
                steps: [
                  'Find $a, $b and $c in ${unit.label}.',
                  'Across the three cells, only ${digits.join(', ')} appear.',
                  'Remove those digits from the rest of ${unit.label}.',
                ],
                highlightCells: [a, b, c],
                unitCells: unit.cells
                    .where((cell) => !patternCells.contains(cell))
                    .toList(),
                eliminations: eliminations,
              ),
            );
          }
        }
      }
    }

    // Pointing pairs/triples (box -> line).
    for (final box in units.where((u) => u.kind == _UnitKind.box)) {
      for (var d = 1; d <= dim; d++) {
        final cells = box.cells
            .where(
              (cell) =>
                  grid[cell.row][cell.col] == 0 &&
                  candidates[cell.row][cell.col].contains(d),
            )
            .toList();
        if (cells.length < 2) continue;
        final sameRow = cells.every((cell) => cell.row == cells.first.row);
        final sameCol = cells.every((cell) => cell.col == cells.first.col);
        if (sameRow) {
          final row = cells.first.row;
          final boxColStart = (cells.first.col ~/ boxCols) * boxCols;
          final eliminations = <SudokuElimination>[];
          for (var c = 0; c < dim; c++) {
            if (c >= boxColStart && c < boxColStart + boxCols) continue;
            if (grid[row][c] == 0 && candidates[row][c].contains(d)) {
              eliminations.add(
                SudokuElimination(cell: SudokuCellRef(row, c), digits: [d]),
              );
            }
          }
          if (eliminations.isEmpty) continue;
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.pointingPair,
              title: SudokuTechnique.pointingPair.label,
              explanation:
                  'In ${box.label}, digit $d can only appear in row ${row + 1} '
                  '(${cells.join(', ')}). Other cells in row ${row + 1} outside '
                  'the box cannot contain $d.',
              steps: [
                'Look at where $d can go inside ${box.label}.',
                'Every option sits in row ${row + 1}.',
                'Remove $d from row ${row + 1} outside the box.',
              ],
              highlightCells: cells,
              unitCells: box.cells
                  .where((cell) => !cells.contains(cell))
                  .toList(),
              eliminations: eliminations,
            ),
          );
        }
        if (sameCol) {
          final col = cells.first.col;
          final boxRowStart = (cells.first.row ~/ boxRows) * boxRows;
          final eliminations = <SudokuElimination>[];
          for (var r = 0; r < dim; r++) {
            if (r >= boxRowStart && r < boxRowStart + boxRows) continue;
            if (grid[r][col] == 0 && candidates[r][col].contains(d)) {
              eliminations.add(
                SudokuElimination(cell: SudokuCellRef(r, col), digits: [d]),
              );
            }
          }
          if (eliminations.isEmpty) continue;
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.pointingPair,
              title: SudokuTechnique.pointingPair.label,
              explanation:
                  'In ${box.label}, digit $d can only appear in column '
                  '${col + 1} (${cells.join(', ')}). Other cells in column '
                  '${col + 1} outside the box cannot contain $d.',
              steps: [
                'Look at where $d can go inside ${box.label}.',
                'Every option sits in column ${col + 1}.',
                'Remove $d from column ${col + 1} outside the box.',
              ],
              highlightCells: cells,
              unitCells: box.cells
                  .where((cell) => !cells.contains(cell))
                  .toList(),
              eliminations: eliminations,
            ),
          );
        }
      }
    }

    // Box-line reduction (line -> box).
    for (var row = 0; row < dim; row++) {
      for (var d = 1; d <= dim; d++) {
        final cells = <SudokuCellRef>[
          for (var c = 0; c < dim; c++)
            if (grid[row][c] == 0 && candidates[row][c].contains(d))
              SudokuCellRef(row, c),
        ];
        if (cells.length < 2) continue;
        final boxColumns = cells.map((cell) => cell.col ~/ boxCols).toSet();
        if (boxColumns.length != 1) continue;
        final boxColStart = boxColumns.first * boxCols;
        final boxRowStart = (row ~/ boxRows) * boxRows;
        final eliminations = <SudokuElimination>[];
        for (var r = boxRowStart; r < boxRowStart + boxRows; r++) {
          if (r == row) continue;
          for (var c = boxColStart; c < boxColStart + boxCols; c++) {
            if (grid[r][c] == 0 && candidates[r][c].contains(d)) {
              eliminations.add(
                SudokuElimination(cell: SudokuCellRef(r, c), digits: [d]),
              );
            }
          }
        }
        if (eliminations.isEmpty) continue;
        final boxNumber =
            (row ~/ boxRows) * (dim ~/ boxCols) + boxColumns.first + 1;
        hints.add(
          SudokuHint(
            technique: SudokuTechnique.boxLineReduction,
            title: SudokuTechnique.boxLineReduction.label,
            explanation:
                'In row ${row + 1}, digit $d can only go inside box '
                '$boxNumber. That lets you remove $d from the other cells of '
                'box $boxNumber.',
            steps: [
              'Look at digit $d along row ${row + 1}.',
              'Every possible cell is inside box $boxNumber.',
              'Remove $d from the rest of box $boxNumber.',
            ],
            highlightCells: cells,
            unitCells: [
              for (var r = boxRowStart; r < boxRowStart + boxRows; r++)
                for (var c = boxColStart; c < boxColStart + boxCols; c++)
                  if (grid[r][c] == 0 && !cells.contains(SudokuCellRef(r, c)))
                    SudokuCellRef(r, c),
            ],
            eliminations: eliminations,
          ),
        );
      }
    }
    for (var col = 0; col < dim; col++) {
      for (var d = 1; d <= dim; d++) {
        final cells = <SudokuCellRef>[
          for (var r = 0; r < dim; r++)
            if (grid[r][col] == 0 && candidates[r][col].contains(d))
              SudokuCellRef(r, col),
        ];
        if (cells.length < 2) continue;
        final boxRowsUsed = cells.map((cell) => cell.row ~/ boxRows).toSet();
        if (boxRowsUsed.length != 1) continue;
        final boxRowStart = boxRowsUsed.first * boxRows;
        final boxColStart = (col ~/ boxCols) * boxCols;
        final eliminations = <SudokuElimination>[];
        for (var r = boxRowStart; r < boxRowStart + boxRows; r++) {
          for (var c = boxColStart; c < boxColStart + boxCols; c++) {
            if (c == col) continue;
            if (grid[r][c] == 0 && candidates[r][c].contains(d)) {
              eliminations.add(
                SudokuElimination(cell: SudokuCellRef(r, c), digits: [d]),
              );
            }
          }
        }
        if (eliminations.isEmpty) continue;
        final boxNumber =
            boxRowsUsed.first * (dim ~/ boxCols) + (col ~/ boxCols) + 1;
        hints.add(
          SudokuHint(
            technique: SudokuTechnique.boxLineReduction,
            title: SudokuTechnique.boxLineReduction.label,
            explanation:
                'In column ${col + 1}, digit $d can only go inside box '
                '$boxNumber. That lets you remove $d from the other cells of '
                'box $boxNumber.',
            steps: [
              'Look at digit $d down column ${col + 1}.',
              'Every possible cell is inside box $boxNumber.',
              'Remove $d from the rest of box $boxNumber.',
            ],
            highlightCells: cells,
            unitCells: [
              for (var r = boxRowStart; r < boxRowStart + boxRows; r++)
                for (var c = boxColStart; c < boxColStart + boxCols; c++)
                  if (grid[r][c] == 0 && !cells.contains(SudokuCellRef(r, c)))
                    SudokuCellRef(r, c),
            ],
            eliminations: eliminations,
          ),
        );
      }
    }

    // X-Wing.
    for (var d = 1; d <= dim; d++) {
      final rowCandidates = <int, List<int>>{};
      for (var r = 0; r < dim; r++) {
        final cols = <int>[
          for (var c = 0; c < dim; c++)
            if (grid[r][c] == 0 && candidates[r][c].contains(d)) c,
        ];
        if (cols.length == 2) rowCandidates[r] = cols;
      }
      final rowsWithPairs = rowCandidates.keys.toList()..sort();
      for (var i = 0; i < rowsWithPairs.length; i++) {
        for (var j = i + 1; j < rowsWithPairs.length; j++) {
          final r1 = rowsWithPairs[i];
          final r2 = rowsWithPairs[j];
          final c1 = rowCandidates[r1]!;
          final c2 = rowCandidates[r2]!;
          if (!_sameIntSet(c1.toSet(), c2.toSet())) continue;
          final cols = c1..sort();
          final eliminations = <SudokuElimination>[];
          for (var r = 0; r < dim; r++) {
            if (r == r1 || r == r2) continue;
            for (final c in cols) {
              if (grid[r][c] == 0 && candidates[r][c].contains(d)) {
                eliminations.add(
                  SudokuElimination(cell: SudokuCellRef(r, c), digits: [d]),
                );
              }
            }
          }
          if (eliminations.isEmpty) continue;
          final corners = [
            SudokuCellRef(r1, cols[0]),
            SudokuCellRef(r1, cols[1]),
            SudokuCellRef(r2, cols[0]),
            SudokuCellRef(r2, cols[1]),
          ];
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.xWing,
              title: SudokuTechnique.xWing.label,
              explanation:
                  'Digit $d forms an X-Wing in rows ${r1 + 1} and ${r2 + 1}: '
                  'it can only appear in columns ${cols[0] + 1} and '
                  '${cols[1] + 1}. Remove $d from those columns elsewhere.',
              steps: [
                'Find digit $d in rows ${r1 + 1} and ${r2 + 1}.',
                'Each row allows $d only in columns ${cols[0] + 1} and '
                    '${cols[1] + 1}.',
                'In those two columns, $d can be removed from other rows.',
              ],
              highlightCells: corners,
              eliminations: eliminations,
            ),
          );
        }
      }

      final colCandidates = <int, List<int>>{};
      for (var c = 0; c < dim; c++) {
        final rows = <int>[
          for (var r = 0; r < dim; r++)
            if (grid[r][c] == 0 && candidates[r][c].contains(d)) r,
        ];
        if (rows.length == 2) colCandidates[c] = rows;
      }
      final colsWithPairs = colCandidates.keys.toList()..sort();
      for (var i = 0; i < colsWithPairs.length; i++) {
        for (var j = i + 1; j < colsWithPairs.length; j++) {
          final c1 = colsWithPairs[i];
          final c2 = colsWithPairs[j];
          final r1 = colCandidates[c1]!;
          final r2 = colCandidates[c2]!;
          if (!_sameIntSet(r1.toSet(), r2.toSet())) continue;
          final rows = r1..sort();
          final eliminations = <SudokuElimination>[];
          for (var c = 0; c < dim; c++) {
            if (c == c1 || c == c2) continue;
            for (final r in rows) {
              if (grid[r][c] == 0 && candidates[r][c].contains(d)) {
                eliminations.add(
                  SudokuElimination(cell: SudokuCellRef(r, c), digits: [d]),
                );
              }
            }
          }
          if (eliminations.isEmpty) continue;
          final corners = [
            SudokuCellRef(rows[0], c1),
            SudokuCellRef(rows[1], c1),
            SudokuCellRef(rows[0], c2),
            SudokuCellRef(rows[1], c2),
          ];
          hints.add(
            SudokuHint(
              technique: SudokuTechnique.xWing,
              title: SudokuTechnique.xWing.label,
              explanation:
                  'Digit $d forms an X-Wing in columns ${c1 + 1} and '
                  '${c2 + 1}: it can only appear in rows ${rows[0] + 1} and '
                  '${rows[1] + 1}. Remove $d from those rows elsewhere.',
              steps: [
                'Find digit $d in columns ${c1 + 1} and ${c2 + 1}.',
                'Each column allows $d only in rows ${rows[0] + 1} and '
                    '${rows[1] + 1}.',
                'In those two rows, $d can be removed from other columns.',
              ],
              highlightCells: corners,
              eliminations: eliminations,
            ),
          );
        }
      }
    }

    return hints;
  }

  static bool _sameIntSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  /// All cells sharing a row, column or box with [cell], excluding [cell].
  static List<SudokuCellRef> peersOf(
    SudokuCellRef cell,
    int dim,
    int boxRows,
    int boxCols,
  ) {
    final peers = <SudokuCellRef>{};
    for (var c = 0; c < dim; c++) {
      if (c != cell.col) peers.add(SudokuCellRef(cell.row, c));
    }
    for (var r = 0; r < dim; r++) {
      if (r != cell.row) peers.add(SudokuCellRef(r, cell.col));
    }
    final br = (cell.row ~/ boxRows) * boxRows;
    final bc = (cell.col ~/ boxCols) * boxCols;
    for (var r = br; r < br + boxRows; r++) {
      for (var c = bc; c < bc + boxCols; c++) {
        if (r != cell.row || c != cell.col) {
          peers.add(SudokuCellRef(r, c));
        }
      }
    }
    return peers.toList()
      ..sort((a, b) => a.row == b.row ? a.col - b.col : a.row - b.row);
  }

  static List<_Unit> _buildUnits(int dim, int boxRows, int boxCols) {
    final units = <_Unit>[];
    for (var r = 0; r < dim; r++) {
      units.add(
        _Unit(
          kind: _UnitKind.row,
          label: 'row ${r + 1}',
          cells: [for (var c = 0; c < dim; c++) SudokuCellRef(r, c)],
        ),
      );
    }
    for (var c = 0; c < dim; c++) {
      units.add(
        _Unit(
          kind: _UnitKind.column,
          label: 'column ${c + 1}',
          cells: [for (var r = 0; r < dim; r++) SudokuCellRef(r, c)],
        ),
      );
    }
    var boxNumber = 1;
    for (var br = 0; br < dim; br += boxRows) {
      for (var bc = 0; bc < dim; bc += boxCols) {
        final cells = <SudokuCellRef>[];
        for (var r = br; r < br + boxRows; r++) {
          for (var c = bc; c < bc + boxCols; c++) {
            cells.add(SudokuCellRef(r, c));
          }
        }
        units.add(
          _Unit(kind: _UnitKind.box, label: 'box $boxNumber', cells: cells),
        );
        boxNumber++;
      }
    }
    return units;
  }
}

enum _UnitKind { row, column, box }

class _Unit {
  const _Unit({required this.kind, required this.label, required this.cells});

  final _UnitKind kind;
  final String label;
  final List<SudokuCellRef> cells;
}
