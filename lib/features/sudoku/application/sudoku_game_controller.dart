import 'dart:async';
import 'dart:isolate';

import 'package:fludoku/fludoku.dart';
import 'package:flutter/foundation.dart';

import '../data/game_save_repository.dart';
import '../data/sudoku_fludoku_isolate.dart';
import '../data/sudoku_six_engine.dart';
import '../data/sudoku_twelve_engine.dart';
import '../domain/game_difficulty.dart';
import '../domain/sudoku_board_size.dart';
import '../domain/sudoku_logic.dart';
import '../domain/sudoku_saved_game.dart';

enum SudokuGameOutcome { won, lost }

class _BoardSnapshot {
  const _BoardSnapshot({
    required this.grid,
    required this.notes,
    required this.selectedRow,
    required this.selectedCol,
    required this.highlightDigit,
  });

  final List<List<int>> grid;
  final List<Set<int>> notes;
  final int? selectedRow;
  final int? selectedCol;
  final int? highlightDigit;
}

/// Orchestrates puzzle generation, play state, notes, undo/redo, hints,
/// mistake analysis, and timing.
class SudokuGameController extends ChangeNotifier {
  SudokuGameController({
    this.maxMistakes = 3,
    SudokuBoardSize? boardSize,
    this.customClueTarget,
  }) : _boardSize = boardSize ?? SudokuBoardSize.dim9;

  final int maxMistakes;
  final SudokuBoardSize _boardSize;

  /// Optional clue-count override for custom difficulty on the 6×6 and 12×12
  /// engines. Fludoku-backed sizes use the three preset difficulties.
  final int? customClueTarget;

  Board? _board;
  SudokuSixBundle? _six;
  SudokuTwelveBundle? _twelve;
  List<List<int>>? _solutionValues;
  bool _loading = false;
  String? _error;
  int _mistakes = 0;
  int _hintsUsed = 0;
  int? _selectedRow;
  int? _selectedCol;
  GameDifficulty _difficulty = GameDifficulty.medium;
  SudokuGameOutcome? _pendingOutcome;
  int? _pendingMistakeAck;
  int? _highlightDigit;
  int _genToken = 0;

  Stopwatch? _gameClock;
  Timer? _tickTimer;
  Duration _elapsedOffset = Duration.zero;
  int _autosaveTicks = 0;

  // Notes / settings.
  bool _notesMode = false;
  bool _autoNotes = false;
  bool _errorHighlighting = true;

  /// On by default so every committed digit matches [_solutionValues].
  /// This keeps the live board consistent for hint previews and the Jev AI
  /// hint flow; it can be switched off in Settings for conflict-only play.
  bool _strictMistakes = true;
  final List<Set<int>> _notes = <Set<int>>[];

  // Undo / redo / checkpoint.
  final List<_BoardSnapshot> _undoStack = <_BoardSnapshot>[];
  final List<_BoardSnapshot> _redoStack = <_BoardSnapshot>[];
  _BoardSnapshot? _checkpoint;
  static const int _maxUndoDepth = 200;

  // Hint / mistake feedback.
  SudokuHint? _activeHint;
  bool _hintCardVisible = false;
  int _hintToken = 0;
  SudokuMistakeAnalysis? _lastMistakeAnalysis;
  final Set<int> _conflictCells = <int>{};

  /// Updated every second while the clock runs so the time stat can repaint
  /// without rebuilding the whole board (important for larger grids).
  final ValueNotifier<String> elapsedLabelNotifier = ValueNotifier<String>(
    '00:00',
  );

  Board? get board => _board;
  bool get loading => _loading;
  String? get error => _error;
  int get mistakes => _mistakes;
  int get hintsUsed => _hintsUsed;
  int? get selectedRow => _selectedRow;
  int? get selectedCol => _selectedCol;
  GameDifficulty get difficulty => _difficulty;
  SudokuGameOutcome? get pendingOutcome => _pendingOutcome;
  int? get pendingMistakeAck => _pendingMistakeAck;
  int? get highlightDigit => _highlightDigit;
  SudokuBoardSize get boardSize => _boardSize;

  bool get notesMode => _notesMode;
  bool get autoNotes => _autoNotes;
  bool get errorHighlighting => _errorHighlighting;
  bool get strictMistakes => _strictMistakes;

  /// Copy of the stored solution for read-only previews.
  List<List<int>>? get solutionGrid {
    final sol = _solutionValues;
    if (sol == null) return null;
    return [for (final row in sol) List<int>.unmodifiable(row)];
  }

  /// Read-only peek at the solution's value for a cell, for UI previews
  /// (e.g. a temporary "ghost digit" ahead of a full [applyHint]). Never
  /// writes to the board and never counts as a hint.
  int? peekSolutionValue(int row, int col) {
    final sol = _solutionValues;
    if (sol == null) return null;
    if (row < 0 || col < 0 || row >= sol.length || col >= sol[row].length) {
      return null;
    }
    return sol[row][col];
  }

  bool get canUndo => canPlay && _undoStack.isNotEmpty;
  bool get canRedo => canPlay && _redoStack.isNotEmpty;
  bool get hasCheckpoint => _checkpoint != null;
  bool get canUndoToCheckpoint => canPlay && _checkpoint != null;
  SudokuHint? get activeHint => _activeHint;
  bool get hintCardVisible => _hintCardVisible;
  int get hintToken => _hintToken;
  SudokuMistakeAnalysis? get lastMistakeAnalysis => _lastMistakeAnalysis;
  Set<int> get conflictCellIndexes =>
      _errorHighlighting ? _conflictCells : const <int>{};

  /// Read-only view of the candidates currently shown in notes for a cell.
  Set<int> notesAt(int row, int col) {
    final dim = puzzleDimension;
    if (row < 0 || col < 0 || row >= dim || col >= dim) return const <int>{};
    final idx = row * dim + col;
    if (idx >= _notes.length) return const <int>{};
    return _notes[idx];
  }

  Set<int> get hintTargetCells {
    final hint = _activeHint;
    if (hint == null) return const <int>{};
    final dim = puzzleDimension;
    final cells = <int>{};
    for (final c in hint.highlightCells) {
      cells.add(c.row * dim + c.col);
    }
    if (hint.target != null) {
      cells.add(hint.target!.row * dim + hint.target!.col);
    }
    return cells;
  }

  Set<int> get hintEliminationCells {
    final hint = _activeHint;
    if (hint == null) return const <int>{};
    final dim = puzzleDimension;
    return {for (final e in hint.eliminations) e.cell.row * dim + e.cell.col};
  }

  Set<int> get hintRelatedCells {
    final hint = _activeHint;
    if (hint == null) return const <int>{};
    final dim = puzzleDimension;
    final primary = {...hintTargetCells, ...hintEliminationCells};
    return {
      for (final c in hint.unitCells)
        if (!primary.contains(c.row * dim + c.col)) c.row * dim + c.col,
    };
  }

  Map<int, Set<int>> get hintEliminationDigits {
    final hint = _activeHint;
    if (hint == null) return const {};
    final dim = puzzleDimension;
    return {
      for (final e in hint.eliminations)
        e.cell.row * dim + e.cell.col: e.digits.toSet(),
    };
  }

  bool get _usesSix => _boardSize.usesCustomSixEngine;

  bool get _usesTwelve => _boardSize.usesCustomTwelveEngine;

  bool get hasPlayableGrid => _board != null || _six != null || _twelve != null;

  int get puzzleDimension {
    if (_board != null) return _board!.dimension;
    if (_six != null) return SudokuSixBundle.dimension;
    if (_twelve != null) return SudokuTwelveBundle.dimension;
    return _boardSize.dimension;
  }

  int get maxDigit {
    if (_board != null) return _board!.maxValue;
    if (_six != null) return SudokuSixBundle.dimension;
    if (_twelve != null) return SudokuTwelveBundle.dimension;
    return _boardSize.dimension;
  }

  static int _sqrtBoxSide(int dim) {
    var s = 1;
    while (s * s < dim) {
      s++;
    }
    return s * s == dim ? s : 3;
  }

  int get boxRowsResolved => _board != null
      ? _sqrtBoxSide(_board!.dimension)
      : _six != null
      ? SudokuSixBundle.boxRows
      : _twelve != null
      ? SudokuTwelveBundle.boxRows
      : _boardSize.boxRows;

  int get boxColsResolved => _board != null
      ? _sqrtBoxSide(_board!.dimension)
      : _six != null
      ? SudokuSixBundle.boxCols
      : _twelve != null
      ? SudokuTwelveBundle.boxCols
      : _boardSize.boxCols;

  Duration get elapsed =>
      _elapsedOffset + (_gameClock?.elapsed ?? Duration.zero);
  String get elapsedLabel => elapsedLabelNotifier.value;

  int cellAt(int row, int col) {
    final b = _board;
    if (b != null) return b.getAt(row: row, col: col);
    final s = _six;
    if (s != null) return s.grid[row][col];
    final t = _twelve;
    if (t != null) return t.grid[row][col];
    return 0;
  }

  List<List<int>> _currentGrid() {
    final dim = puzzleDimension;
    return List.generate(dim, (r) => List.generate(dim, (c) => cellAt(r, c)));
  }

  Set<int> get digitsFullyPlaced {
    final b = _board;
    if (b != null) {
      final dim = b.dimension;
      final out = <int>{};
      for (var d = 1; d <= b.maxValue; d++) {
        if (_countDigitFludoku(b, d) >= dim) out.add(d);
      }
      return out;
    }
    final s = _six;
    if (s != null) {
      final dim = SudokuSixBundle.dimension;
      final out = <int>{};
      for (var d = 1; d <= dim; d++) {
        if (_countDigitInGrid(s.grid, d) >= dim) out.add(d);
      }
      return out;
    }
    final t = _twelve;
    if (t != null) {
      final dim = SudokuTwelveBundle.dimension;
      final out = <int>{};
      for (var d = 1; d <= dim; d++) {
        if (_countDigitInGrid(t.grid, d) >= dim) out.add(d);
      }
      return out;
    }
    return const <int>{};
  }

  bool get canPlay =>
      hasPlayableGrid &&
      !_loading &&
      _pendingOutcome == null &&
      !isGameOver &&
      !isPuzzleComplete;

  bool get canHint {
    if (!canPlay) return false;
    final row = _selectedRow;
    final col = _selectedCol;
    if (row == null || col == null) return false;
    return !isGiven(row, col);
  }

  bool get isPuzzleComplete {
    final b = _board;
    if (b != null) return b.isComplete;
    final s = _six;
    if (s != null) return SudokuSixBundle.gridSolvedAndValid(s.grid);
    final t = _twelve;
    if (t != null) return SudokuTwelveBundle.gridSolvedAndValid(t.grid);
    return false;
  }

  bool get isGameOver => _mistakes >= maxMistakes;

  /// Applies persisted gameplay preferences to the active session.
  void configureGameplay({
    required bool autoNotes,
    required bool errorHighlighting,
    required bool strictMistakes,
  }) {
    var changed = false;
    if (_autoNotes != autoNotes) {
      _autoNotes = autoNotes;
      changed = true;
      if (_autoNotes && hasPlayableGrid) _recomputeAutoNotes();
    }
    if (_errorHighlighting != errorHighlighting) {
      _errorHighlighting = errorHighlighting;
      changed = true;
      if (!_errorHighlighting) _conflictCells.clear();
    }
    if (_strictMistakes != strictMistakes) {
      _strictMistakes = strictMistakes;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void toggleNotesMode() {
    if (!canPlay) return;
    _notesMode = !_notesMode;
    notifyListeners();
  }

  void setDifficulty(GameDifficulty value) {
    if (_difficulty == value) return;
    _difficulty = value;
    notifyListeners();
  }

  void consumeOutcome() {
    _pendingOutcome = null;
    notifyListeners();
  }

  void consumeMistakeAck() {
    if (_pendingMistakeAck == null) return;
    _pendingMistakeAck = null;
    notifyListeners();
  }

  void setHighlightDigit(int? digit) {
    final maxD = maxDigit;
    if (digit != null && (digit < 1 || digit > maxD)) return;
    if (_highlightDigit == digit) return;
    _highlightDigit = digit;
    notifyListeners();
  }

  void selectCell(int row, int col) {
    if (!hasPlayableGrid || _loading) return;
    if (_pendingOutcome != null) return;
    if (isPuzzleComplete) return;
    _selectedRow = row;
    _selectedCol = col;
    final v = cellAt(row, col);
    _highlightDigit = v != 0 ? v : null;
    if (_conflictCells.isNotEmpty) _conflictCells.clear();
    if (_activeHint != null && !_hintCardVisible) _activeHint = null;
    notifyListeners();
  }

  void numberPadDigit(int digit) {
    final maxD = maxDigit;
    if (digit < 1 || digit > maxD) return;
    _highlightDigit = digit;
    notifyListeners();
    inputDigit(digit);
  }

  Future<void> startNewGame() async {
    final genId = ++_genToken;
    _tickTimer?.cancel();
    _tickTimer = null;
    _gameClock?.stop();
    _gameClock = null;
    _highlightDigit = null;
    _loading = true;
    _error = null;
    _pendingOutcome = null;
    _pendingMistakeAck = null;
    _mistakes = 0;
    _hintsUsed = 0;
    _selectedRow = null;
    _selectedCol = null;
    _board = null;
    _six = null;
    _twelve = null;
    _solutionValues = null;
    _notesMode = false;
    _undoStack.clear();
    _redoStack.clear();
    _checkpoint = null;
    _activeHint = null;
    _hintCardVisible = false;
    _lastMistakeAnalysis = null;
    _conflictCells.clear();
    _notes.clear();
    elapsedLabelNotifier.value = '00:00';
    notifyListeners();
    unawaited(_clearSavedGame());

    try {
      if (_usesSix) {
        final bundle = SudokuSixBundle.generate(
          _difficulty,
          clueTarget: customClueTarget,
        );
        if (genId != _genToken) return;
        _six = bundle;
        _solutionValues = bundle.solution
            .map((r) => List<int>.from(r))
            .toList();
        _board = null;
        _twelve = null;
      } else if (_usesTwelve) {
        final diff = _difficulty;
        final clueTarget = customClueTarget;
        final grids = await Isolate.run(() {
          final b = SudokuTwelveBundle.generate(diff, clueTarget: clueTarget);
          return (
            puzzle: [for (final r in b.grid) List<int>.from(r)],
            solution: [for (final r in b.solution) List<int>.from(r)],
          );
        });
        if (genId != _genToken) return;
        _twelve = SudokuTwelveBundle.create(grids.puzzle, grids.solution);
        _solutionValues = grids.solution.map((r) => List<int>.from(r)).toList();
        _board = null;
        _six = null;
      } else {
        final dim = _boardSize.dimension;
        final ord = switch (_difficulty) {
          GameDifficulty.easy => 0,
          GameDifficulty.medium => 1,
          GameDifficulty.expert => 2,
        };
        final args = (
          dim: dim,
          timeout: _boardSize.generatorTimeoutSecs,
          difficultyOrdinal: ord,
        );
        final res = await Isolate.run(() => fludokuGenerateIsolate(args));
        if (genId != _genToken) return;
        if (res.err != null || res.puzzle == null || res.solution == null) {
          _error = res.err ?? 'Could not generate a puzzle. Try again.';
          _loading = false;
          notifyListeners();
          return;
        }
        _board = Board.withValues(res.puzzle!);
        _solutionValues = res.solution;
        _six = null;
        _twelve = null;
      }
    } catch (e) {
      if (genId != _genToken) return;
      _error = e.toString();
      _loading = false;
      notifyListeners();
      return;
    }

    if (genId != _genToken) return;
    _loading = false;
    _resetNotesForGrid();
    if (_autoNotes) _recomputeAutoNotes();
    _startClock();
    notifyListeners();
    unawaited(_persistSnapshot());
  }

  /// Restores a game previously captured by [_persistSnapshot], reconstructing
  /// whichever engine's board/bundle matches [SudokuSavedGame.dimension].
  Future<void> resumeGame(SudokuSavedGame saved) async {
    final genId = ++_genToken;
    _tickTimer?.cancel();
    _tickTimer = null;
    _gameClock?.stop();
    _gameClock = null;
    _loading = true;
    _error = null;
    _pendingOutcome = null;
    _pendingMistakeAck = null;
    _mistakes = saved.mistakes;
    _hintsUsed = saved.hintsUsed;
    _selectedRow = saved.selectedRow;
    _selectedCol = saved.selectedCol;
    _highlightDigit = saved.highlightDigit;
    _difficulty = saved.difficulty;
    _board = null;
    _six = null;
    _twelve = null;
    _solutionValues = null;
    _notesMode = false;
    _undoStack.clear();
    _redoStack.clear();
    _checkpoint = null;
    _activeHint = null;
    _hintCardVisible = false;
    _lastMistakeAnalysis = null;
    _conflictCells.clear();
    _notes.clear();
    elapsedLabelNotifier.value = _formatDuration(
      Duration(milliseconds: saved.elapsedMs),
    );
    notifyListeners();

    try {
      if (_usesSix) {
        final bundle = SudokuSixBundle.create(
          saved.givensGrid,
          saved.solutionGrid,
        );
        _copyGridInto(saved.currentGrid, bundle.grid);
        if (genId != _genToken) return;
        _six = bundle;
        _solutionValues = bundle.solution
            .map((r) => List<int>.from(r))
            .toList();
        _board = null;
        _twelve = null;
      } else if (_usesTwelve) {
        final bundle = SudokuTwelveBundle.create(
          saved.givensGrid,
          saved.solutionGrid,
        );
        _copyGridInto(saved.currentGrid, bundle.grid);
        if (genId != _genToken) return;
        _twelve = bundle;
        _solutionValues = bundle.solution
            .map((r) => List<int>.from(r))
            .toList();
        _board = null;
        _six = null;
      } else {
        final board = Board.withValues(saved.givensGrid);
        for (var r = 0; r < saved.dimension; r++) {
          for (var c = 0; c < saved.dimension; c++) {
            final given = saved.givensGrid[r][c] != 0;
            final value = saved.currentGrid[r][c];
            if (!given && value != 0) {
              board.setAt(row: r, col: c, value: value);
            }
          }
        }
        if (genId != _genToken) return;
        _board = board;
        _solutionValues = saved.solutionGrid
            .map((r) => List<int>.from(r))
            .toList();
        _six = null;
        _twelve = null;
      }
    } catch (e) {
      if (genId != _genToken) return;
      _error = 'Could not resume your saved game. Start a new one.';
      _loading = false;
      _board = null;
      _six = null;
      _twelve = null;
      notifyListeners();
      unawaited(_clearSavedGame());
      return;
    }

    if (genId != _genToken) return;
    _loading = false;
    _resetNotesForGrid();
    final dim = puzzleDimension;
    final restoredNotes = saved.notesGrid;
    final hasSavedNotes =
        restoredNotes.length == dim &&
        restoredNotes.every((row) => row.length == dim);
    if (hasSavedNotes) {
      for (var r = 0; r < dim; r++) {
        for (var c = 0; c < dim; c++) {
          _notes[r * dim + c] = restoredNotes[r][c].toSet();
        }
      }
    } else if (_autoNotes) {
      _recomputeAutoNotes();
    }
    _startClock(initialOffset: Duration(milliseconds: saved.elapsedMs));
    notifyListeners();
  }

  static void _copyGridInto(List<List<int>> src, List<List<int>> dst) {
    for (var r = 0; r < src.length; r++) {
      for (var c = 0; c < src[r].length; c++) {
        dst[r][c] = src[r][c];
      }
    }
  }

  bool isGiven(int row, int col) {
    final b = _board;
    if (b != null) {
      return b.readOnlyPositions.contains((row: row, col: col));
    }
    final s = _six;
    if (s != null) {
      return s.readOnlyKeys.contains('$row,$col');
    }
    final t = _twelve;
    if (t != null) {
      return t.readOnlyKeys.contains('$row,$col');
    }
    return false;
  }

  void inputDigit(int digit) {
    if (!canPlay) return;
    final row = _selectedRow;
    final col = _selectedCol;
    if (row == null || col == null) return;
    if (isGiven(row, col)) return;

    final dim = puzzleDimension;

    if (_notesMode) {
      if (cellAt(row, col) != 0) return;
      if (digit < 1 || digit > maxDigit) return;
      _ensureNotesSize();
      _pushUndo();
      final notes = _notes[row * dim + col];
      if (!notes.add(digit)) notes.remove(digit);
      _conflictCells.clear();
      _lastMistakeAnalysis = null;
      if (_activeHint != null && !_hintCardVisible) _activeHint = null;
      notifyListeners();
      unawaited(_persistSnapshot());
      return;
    }

    if (digit < 1 || digit > maxDigit) return;
    final grid = _currentGrid();
    final sol = _solutionValues;
    if (sol == null) return;

    // Validate committed digits against the puzzle solution, not only local
    // row/column/box legality. A locally legal but wrong digit would let the
    // live board drift away from `_solutionValues`, which hint previews and
    // `applyHint()` rely on. Notes mode is handled above and is never treated
    // as a committed answer.
    if (_strictMistakes && digit != sol[row][col]) {
      _registerMistake(row: row, col: col, digit: digit, grid: grid);
      return;
    }
    final conflicts = SudokuLogic.conflictsFor(
      grid,
      row,
      col,
      digit,
      boxRows: boxRowsResolved,
      boxCols: boxColsResolved,
    );
    if (conflicts.isNotEmpty) {
      _registerMistake(row: row, col: col, digit: digit, grid: grid);
      return;
    }

    _pushUndo();
    final applied = _setCellDirect(row, col, digit);
    if (!applied) {
      _undoStack.removeLast();
      _registerMistake(row: row, col: col, digit: digit, grid: grid);
      return;
    }
    _error = null;
    _onCellFilledCommon(row, col, digit);
  }

  bool _setCellDirect(int row, int col, int value) {
    final b = _board;
    if (b != null) {
      try {
        b.setAt(row: row, col: col, value: value);
        return true;
      } on ArgumentError {
        return false;
      }
    }
    final s = _six;
    if (s != null) {
      s.grid[row][col] = value;
      return true;
    }
    final t = _twelve;
    if (t != null) {
      t.grid[row][col] = value;
      return true;
    }
    return false;
  }

  void _onCellFilledCommon(int row, int col, int digit) {
    final dim = puzzleDimension;
    _ensureNotesSize();
    _notes[row * dim + col].clear();
    if (_autoNotes) {
      _recomputeAutoNotes();
    } else {
      _removePeerNotes(row, col, digit);
    }
    _conflictCells.clear();
    _lastMistakeAnalysis = null;
    _activeHint = null;
    _hintCardVisible = false;
    _clearHighlightIfThatDigitIsComplete();
    _checkCompletionAfterMutation();
    notifyListeners();
    _persistOrClearIfWon();
  }

  void _registerMistake({
    required int row,
    required int col,
    required int digit,
    required List<List<int>> grid,
  }) {
    final dim = puzzleDimension;
    final analysis = SudokuLogic.analyzeMistake(
      grid,
      row,
      col,
      digit,
      boxRows: boxRowsResolved,
      boxCols: boxColsResolved,
    );
    _lastMistakeAnalysis = analysis;
    _conflictCells
      ..clear()
      ..add(row * dim + col);
    if (_errorHighlighting) {
      for (final conflict in analysis.conflicts) {
        _conflictCells.add(conflict.cell.row * dim + conflict.cell.col);
      }
    }
    _activeHint = null;
    _hintCardVisible = false;
    _mistakes++;
    if (_mistakes >= maxMistakes) {
      _stopClockForTerminalState();
      _pendingOutcome = SudokuGameOutcome.lost;
    } else {
      _pendingMistakeAck = _mistakes;
    }
    notifyListeners();
    if (_pendingOutcome == SudokuGameOutcome.lost) {
      unawaited(_clearSavedGame());
    } else {
      unawaited(_persistSnapshot());
    }
  }

  /// Persists the in-progress snapshot, or clears it if this move just won
  /// the game (a finished game has nothing left to resume).
  void _persistOrClearIfWon() {
    if (_pendingOutcome == SudokuGameOutcome.won) {
      unawaited(_clearSavedGame());
    } else {
      unawaited(_persistSnapshot());
    }
  }

  void clearCell() {
    if (!canPlay) return;
    final row = _selectedRow;
    final col = _selectedCol;
    if (row == null || col == null) return;
    if (isGiven(row, col)) return;
    if (cellAt(row, col) == 0 &&
        notesAt(row, col).isEmpty &&
        _conflictCells.isEmpty) {
      return;
    }

    final dim = puzzleDimension;
    _pushUndo();
    _setCellDirect(row, col, 0);
    _ensureNotesSize();
    _notes[row * dim + col].clear();
    if (_autoNotes) _recomputeAutoNotes();
    _highlightDigit = null;
    _conflictCells.clear();
    _lastMistakeAnalysis = null;
    _activeHint = null;
    _hintCardVisible = false;
    notifyListeners();
    unawaited(_persistSnapshot());
  }

  // ---------------------------------------------------------------------
  // Notes
  // ---------------------------------------------------------------------

  void _ensureNotesSize() {
    final dim = puzzleDimension;
    final needed = dim * dim;
    while (_notes.length < needed) {
      _notes.add(<int>{});
    }
    if (_notes.length > needed) {
      _notes.removeRange(needed, _notes.length);
    }
  }

  void _resetNotesForGrid() {
    final dim = puzzleDimension;
    _notes
      ..clear()
      ..addAll(List.generate(dim * dim, (_) => <int>{}));
  }

  void _recomputeAutoNotes() {
    if (!hasPlayableGrid) return;
    final dim = puzzleDimension;
    _ensureNotesSize();
    final grid = _currentGrid();
    final candidates = SudokuLogic.computeCandidates(
      grid,
      boxRows: boxRowsResolved,
      boxCols: boxColsResolved,
    );
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        _notes[r * dim + c] = grid[r][c] == 0
            ? Set<int>.from(candidates[r][c])
            : <int>{};
      }
    }
  }

  void _removePeerNotes(int row, int col, int digit) {
    final dim = puzzleDimension;
    _ensureNotesSize();
    for (var i = 0; i < dim; i++) {
      if (i != col) _notes[row * dim + i].remove(digit);
      if (i != row) _notes[i * dim + col].remove(digit);
    }
    final br = (row ~/ boxRowsResolved) * boxRowsResolved;
    final bc = (col ~/ boxColsResolved) * boxColsResolved;
    for (var r = br; r < br + boxRowsResolved; r++) {
      for (var c = bc; c < bc + boxColsResolved; c++) {
        if (r == row && c == col) continue;
        _notes[r * dim + c].remove(digit);
      }
    }
  }

  // ---------------------------------------------------------------------
  // Undo / redo
  // ---------------------------------------------------------------------

  _BoardSnapshot _captureSnapshot() {
    final dim = puzzleDimension;
    _ensureNotesSize();
    return _BoardSnapshot(
      grid: [
        for (var r = 0; r < dim; r++)
          [for (var c = 0; c < dim; c++) cellAt(r, c)],
      ],
      notes: [for (final set in _notes) Set<int>.from(set)],
      selectedRow: _selectedRow,
      selectedCol: _selectedCol,
      highlightDigit: _highlightDigit,
    );
  }

  void _pushUndo() {
    if (!hasPlayableGrid) return;
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void undo() {
    if (!canUndo) return;
    final current = _captureSnapshot();
    final previous = _undoStack.removeLast();
    _redoStack.add(current);
    if (_redoStack.length > _maxUndoDepth) _redoStack.removeAt(0);
    _restoreSnapshot(previous);
    notifyListeners();
    unawaited(_persistSnapshot());
  }

  void redo() {
    if (!canRedo) return;
    final current = _captureSnapshot();
    final next = _redoStack.removeLast();
    _undoStack.add(current);
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _restoreSnapshot(next);
    notifyListeners();
    unawaited(_persistSnapshot());
  }

  /// Saves the current board, notes and selection as a checkpoint.
  void setCheckpoint() {
    if (!canPlay) return;
    _checkpoint = _captureSnapshot();
    notifyListeners();
  }

  /// Returns to the last checkpoint, undoing every move made since.
  void undoToCheckpoint() {
    final target = _checkpoint;
    if (!canPlay || target == null) return;
    final current = _captureSnapshot();
    _undoStack.add(current);
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
    _restoreSnapshot(target);
    notifyListeners();
    unawaited(_persistSnapshot());
  }

  void _restoreSnapshot(_BoardSnapshot snapshot) {
    _applyGridToBoard(snapshot.grid);
    _notes
      ..clear()
      ..addAll(snapshot.notes.map(Set<int>.from));
    _selectedRow = snapshot.selectedRow;
    _selectedCol = snapshot.selectedCol;
    _highlightDigit = snapshot.highlightDigit;
    _conflictCells.clear();
    _lastMistakeAnalysis = null;
    _activeHint = null;
    _hintCardVisible = false;
  }

  void _applyGridToBoard(List<List<int>> grid) {
    final b = _board;
    if (b != null) {
      final dim = b.dimension;
      // Two passes avoid transient conflicts when swapping values around.
      for (var r = 0; r < dim; r++) {
        for (var c = 0; c < dim; c++) {
          if (isGiven(r, c)) continue;
          if (b.getAt(row: r, col: c) != 0) {
            try {
              b.setAt(row: r, col: c, value: 0);
            } on ArgumentError {
              // Ignore best-effort restore errors.
            }
          }
        }
      }
      for (var r = 0; r < dim; r++) {
        for (var c = 0; c < dim; c++) {
          final v = grid[r][c];
          if (isGiven(r, c) || v == 0) continue;
          try {
            b.setAt(row: r, col: c, value: v);
          } on ArgumentError {
            // Ignore best-effort restore errors.
          }
        }
      }
      return;
    }
    final s = _six;
    if (s != null) {
      _copyGridInto(grid, s.grid);
      return;
    }
    final t = _twelve;
    if (t != null) {
      _copyGridInto(grid, t.grid);
    }
  }

  // ---------------------------------------------------------------------
  // Hints
  // ---------------------------------------------------------------------

  /// Finds the next logical hint without modifying the board.
  ///
  /// If a cell is selected and a technique can resolve it, that hint is
  /// returned; otherwise the easiest next move is recommended. When no listed
  /// technique can progress, the hint falls back to the stored solution and
  /// says so explicitly.
  SudokuHint? computeSmartHint() {
    if (!canPlay) return null;
    final grid = _currentGrid();
    SudokuCellRef? preferred;
    final row = _selectedRow;
    final col = _selectedCol;
    if (row != null &&
        col != null &&
        !isGiven(row, col) &&
        cellAt(row, col) == 0) {
      preferred = SudokuCellRef(row, col);
    }

    SudokuHint? hint = SudokuLogic.findNextHint(
      grid,
      boxRows: boxRowsResolved,
      boxCols: boxColsResolved,
      preferredCell: preferred,
    );

    if (hint == null) {
      final sol = _solutionValues;
      if (sol == null) return null;
      SudokuCellRef? fallback = preferred;
      if (fallback == null || grid[fallback.row][fallback.col] != 0) {
        outer:
        for (var r = 0; r < grid.length; r++) {
          for (var c = 0; c < grid.length; c++) {
            if (grid[r][c] == 0) {
              fallback = SudokuCellRef(r, c);
              break outer;
            }
          }
        }
      }
      if (fallback == null) return null;
      final value = sol[fallback.row][fallback.col];
      hint = SudokuHint(
        technique: SudokuTechnique.solutionReveal,
        title: SudokuTechnique.solutionReveal.label,
        explanation:
            'No listed technique can progress from the current board, so '
            'this hint uses the stored solution: $fallback = $value.',
        steps: [
          'The logical techniques could not find a safe deduction.',
          'The puzzle solution says $value belongs in $fallback.',
        ],
        target: fallback,
        value: value,
        highlightCells: [fallback],
        unitCells: SudokuLogic.peersOf(
          fallback,
          puzzleDimension,
          boxRowsResolved,
          boxColsResolved,
        ),
      );
    }

    _activeHint = hint;
    _hintCardVisible = true;
    _hintToken++;
    notifyListeners();
    return hint;
  }

  /// Applies the active smart hint (placement or candidate elimination).
  bool applySmartHint() {
    final hint = _activeHint;
    if (hint == null || !canPlay) return false;
    final dim = puzzleDimension;
    _ensureNotesSize();

    if (hint.isPlacement) {
      final target = hint.target!;
      final value = hint.value!;
      if (isGiven(target.row, target.col) ||
          cellAt(target.row, target.col) != 0) {
        _activeHint = null;
        _hintCardVisible = false;
        notifyListeners();
        return false;
      }
      final grid = _currentGrid();
      final conflicts = SudokuLogic.conflictsFor(
        grid,
        target.row,
        target.col,
        value,
        boxRows: boxRowsResolved,
        boxCols: boxColsResolved,
      );
      if (conflicts.isNotEmpty) {
        _error =
            'That hint conflicts with a number already on the board. Undo or '
            'erase the wrong entry first.';
        notifyListeners();
        return false;
      }
      _pushUndo();
      final applied = _setCellDirect(target.row, target.col, value);
      if (!applied) {
        _undoStack.removeLast();
        return false;
      }
      _hintsUsed++;
      _notes[target.row * dim + target.col].clear();
      if (_autoNotes) {
        _recomputeAutoNotes();
      } else {
        _removePeerNotes(target.row, target.col, value);
      }
      _error = null;
      _conflictCells.clear();
      _lastMistakeAnalysis = null;
      _activeHint = null;
      _hintCardVisible = false;
      _hintToken++;
      _highlightDigit = value;
      _clearHighlightIfThatDigitIsComplete();
      _checkCompletionAfterMutation();
      notifyListeners();
      _persistOrClearIfWon();
      return true;
    }

    if (hint.isElimination) {
      _pushUndo();
      for (final elimination in hint.eliminations) {
        final idx = elimination.cell.row * dim + elimination.cell.col;
        if (idx >= 0 && idx < _notes.length) {
          _notes[idx].removeAll(elimination.digits);
        }
      }
      _hintsUsed++;
      _activeHint = null;
      _hintCardVisible = false;
      _hintToken++;
      notifyListeners();
      unawaited(_persistSnapshot());
      return true;
    }
    return false;
  }

  void dismissHint() {
    if (_activeHint == null && !_hintCardVisible) return;
    _activeHint = null;
    _hintCardVisible = false;
    notifyListeners();
  }

  /// Fills the selected empty cell from the stored solution (the existing
  /// "Cubby hint" button behavior).
  void applyHint() {
    if (!canPlay) return;
    final row = _selectedRow;
    final col = _selectedCol;
    if (row == null || col == null) return;
    if (isGiven(row, col)) return;

    final sol = _solutionValues;
    if (sol == null) return;
    final target = sol[row][col];
    final grid = _currentGrid();
    final conflicts = SudokuLogic.conflictsFor(
      grid,
      row,
      col,
      target,
      boxRows: boxRowsResolved,
      boxCols: boxColsResolved,
    );
    if (conflicts.isNotEmpty) {
      _error = 'A wrong number is blocking this hint. Erase or undo it first.';
      notifyListeners();
      return;
    }

    final dim = puzzleDimension;
    _pushUndo();
    final applied = _setCellDirect(row, col, target);
    if (!applied) {
      _undoStack.removeLast();
      return;
    }
    _hintsUsed++;
    _ensureNotesSize();
    _notes[row * dim + col].clear();
    if (_autoNotes) {
      _recomputeAutoNotes();
    } else {
      _removePeerNotes(row, col, target);
    }
    _highlightDigit = target;
    _error = null;
    _conflictCells.clear();
    _lastMistakeAnalysis = null;
    _clearHighlightIfThatDigitIsComplete();
    _checkCompletionAfterMutation();

    final targetRef = SudokuCellRef(row, col);
    _activeHint = SudokuHint(
      technique: SudokuTechnique.solutionReveal,
      title: SudokuTechnique.solutionReveal.label,
      explanation:
          'Cubby hint filled $targetRef with $target from the stored puzzle '
          'solution.',
      steps: [
        'You asked for the answer for $targetRef.',
        'The puzzle solution is $target.',
      ],
      target: targetRef,
      value: target,
      highlightCells: [targetRef],
      unitCells: SudokuLogic.peersOf(
        targetRef,
        dim,
        boxRowsResolved,
        boxColsResolved,
      ),
    );
    _hintCardVisible = false;
    _hintToken++;
    notifyListeners();
    _persistOrClearIfWon();
  }

  /// Fills every empty cell from the stored solution and completes the game.
  void revealFullSolution() {
    if (!canPlay) return;
    final sol = _solutionValues;
    if (sol == null) return;
    final dim = puzzleDimension;
    final grid = _currentGrid();
    var emptyCount = 0;
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (!isGiven(r, c) && grid[r][c] == 0) emptyCount++;
      }
    }
    _pushUndo();
    _applyGridToBoard(sol);
    _hintsUsed += emptyCount;
    _ensureNotesSize();
    for (var i = 0; i < _notes.length; i++) {
      _notes[i].clear();
    }
    _highlightDigit = null;
    _error = null;
    _conflictCells.clear();
    _lastMistakeAnalysis = null;
    _activeHint = null;
    _hintCardVisible = false;
    _stopClockForTerminalState();
    _pendingOutcome = SudokuGameOutcome.won;
    notifyListeners();
    unawaited(_clearSavedGame());
  }

  void _checkCompletionAfterMutation() {
    final b = _board;
    if (b != null) {
      if (b.isComplete) _markWon();
      return;
    }
    final s = _six;
    if (s != null) {
      if (SudokuSixBundle.gridSolvedAndValid(s.grid)) _markWon();
      return;
    }
    final t = _twelve;
    if (t != null) {
      if (SudokuTwelveBundle.gridSolvedAndValid(t.grid)) _markWon();
    }
  }

  void _markWon() {
    _stopClockForTerminalState();
    _pendingOutcome = SudokuGameOutcome.won;
  }

  static int _countDigitFludoku(Board b, int digit) {
    final dim = b.dimension;
    var n = 0;
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (b.getAt(row: r, col: c) == digit) n++;
      }
    }
    return n;
  }

  static int _countDigitInGrid(List<List<int>> g, int digit) {
    var n = 0;
    for (final row in g) {
      for (final v in row) {
        if (v == digit) n++;
      }
    }
    return n;
  }

  void _clearHighlightIfThatDigitIsComplete() {
    final h = _highlightDigit;
    if (h == null) return;
    final b = _board;
    if (b != null) {
      if (_countDigitFludoku(b, h) >= b.dimension) {
        _highlightDigit = null;
      }
      return;
    }
    final s = _six;
    if (s != null) {
      if (_countDigitInGrid(s.grid, h) >= SudokuSixBundle.dimension) {
        _highlightDigit = null;
      }
      return;
    }
    final t = _twelve;
    if (t != null) {
      if (_countDigitInGrid(t.grid, h) >= SudokuTwelveBundle.dimension) {
        _highlightDigit = null;
      }
    }
  }

  void _startClock({Duration initialOffset = Duration.zero}) {
    _tickTimer?.cancel();
    _tickTimer = null;
    _gameClock?.stop();
    _elapsedOffset = initialOffset;
    _autosaveTicks = 0;
    _gameClock = Stopwatch()..start();
    _pushElapsedLabel();
    _armTickTimer();
  }

  void _armTickTimer() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _pushElapsedLabel();
      _autosaveTicks++;
      // Keeps a crash-recoverable snapshot roughly fresh even if the player
      // is just staring at the board without making a move.
      if (_autosaveTicks % 5 == 0 && _pendingOutcome == null) {
        unawaited(_persistSnapshot());
      }
    });
  }

  void _pushElapsedLabel() {
    final next = _formatDuration(elapsed);
    if (elapsedLabelNotifier.value != next) {
      elapsedLabelNotifier.value = next;
    }
  }

  void pauseSolveTimer() {
    if (_gameClock == null) return;
    _tickTimer?.cancel();
    _tickTimer = null;
    if (_gameClock!.isRunning) {
      _gameClock!.stop();
    }
    _pushElapsedLabel();
    notifyListeners();
    // The app is backgrounding or the route is being covered — exactly the
    // moment a crash or OS-kill is most likely, so checkpoint now.
    if (hasPlayableGrid && _pendingOutcome == null) {
      unawaited(_persistSnapshot());
    }
  }

  void resumeSolveTimer() {
    if (_gameClock == null) return;
    if (_loading || !hasPlayableGrid) return;
    if (_pendingOutcome != null) return;
    if (isPuzzleComplete) return;
    if (isGameOver) return;
    if (_gameClock!.isRunning) return;
    _gameClock!.start();
    _armTickTimer();
    _pushElapsedLabel();
    notifyListeners();
  }

  void _stopClockForTerminalState() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _gameClock?.stop();
    _pushElapsedLabel();
  }

  static String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) {
      return '$h:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Builds a resumable snapshot of the current game state.
  SudokuSavedGame _buildSnapshot() {
    final dim = puzzleDimension;
    final givens = List.generate(
      dim,
      (r) => List.generate(dim, (c) => isGiven(r, c) ? cellAt(r, c) : 0),
    );
    final current = List.generate(
      dim,
      (r) => List.generate(dim, (c) => cellAt(r, c)),
    );
    _ensureNotesSize();
    final notes = List.generate(
      dim,
      (r) => List.generate(dim, (c) => (_notes[r * dim + c].toList()..sort())),
    );
    return SudokuSavedGame(
      dimension: dim,
      difficultyKey: _difficulty.name,
      mistakes: _mistakes,
      hintsUsed: _hintsUsed,
      elapsedMs: elapsed.inMilliseconds,
      selectedRow: _selectedRow,
      selectedCol: _selectedCol,
      highlightDigit: _highlightDigit,
      givensGrid: givens,
      currentGrid: current,
      solutionGrid: _solutionValues!,
      savedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
      notesGrid: notes,
    );
  }

  Future<void> _persistSnapshot() async {
    if (!hasPlayableGrid || _solutionValues == null) return;
    try {
      final repo = await GameSaveRepository.instance();
      await repo.save(_buildSnapshot());
    } catch (_) {
      // Persistence is best-effort; gameplay should still feel complete.
    }
  }

  Future<void> _clearSavedGame() async {
    try {
      final repo = await GameSaveRepository.instance();
      await repo.clear();
    } catch (_) {
      // Best-effort.
    }
  }

  @override
  void dispose() {
    _genToken++;
    _tickTimer?.cancel();
    _gameClock?.stop();
    elapsedLabelNotifier.dispose();
    super.dispose();
  }
}
