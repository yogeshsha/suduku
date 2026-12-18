import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../route_observer.dart';
import '../../../../settings/gameplay_settings.dart';
import '../../../../theme/sudoku_game_colors.dart';
import '../../../../theme/theme_mode_picker_button.dart';
import '../../../premium/application/entitlement_controller.dart';
import '../../../premium/domain/premium_feature.dart';
import '../../../premium/presentation/premium_gate.dart';
import '../../application/sudoku_ai_controller.dart';
import '../../application/sudoku_game_controller.dart';
import '../../data/tutorial_repository.dart';
import '../../data/win_history_repository.dart';
import '../../domain/ai/sudoku_ai_decision.dart';
import '../../domain/ai/sudoku_ai_state.dart';
import '../../domain/game_difficulty.dart';
import '../../domain/sudoku_board_size.dart';
import '../../domain/sudoku_logic.dart';
import '../../domain/sudoku_saved_game.dart';
import '../../domain/sudoku_win_record.dart';
import '../widgets/animated_success_dialog.dart';
import '../widgets/confetti_burst.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/hearts_row.dart';
import '../widgets/how_to_play.dart';
import '../widgets/interactive_game_tutorial.dart';
import '../widgets/mascot.dart';
import '../widgets/mistake_and_game_over_dialogs.dart';
import '../widgets/number_pad.dart';
import '../widgets/pressable_scale.dart';
import '../widgets/pulse_loop.dart';
import '../widgets/shake_on_signal.dart';
import '../widgets/signal_flash.dart';
import '../widgets/sudoku_grid.dart';

class SudokuGamePage extends StatefulWidget {
  const SudokuGamePage({
    super.key,
    required this.difficulty,
    required this.boardSize,
    this.resumeData,
    this.customClueTarget,
  });

  /// Re-enters a game previously captured by [SudokuGameController]'s
  /// autosave, restoring the same board, timer, mistakes, and hints.
  factory SudokuGamePage.resuming(SudokuSavedGame saved) {
    return SudokuGamePage(
      key: ValueKey('resume-${saved.savedAtEpochMs}'),
      difficulty: saved.difficulty,
      boardSize: SudokuBoardSize.fromDimension(saved.dimension),
      resumeData: saved,
    );
  }

  final GameDifficulty difficulty;
  final SudokuBoardSize boardSize;

  /// When set, the page resumes this saved game instead of generating a new
  /// puzzle.
  final SudokuSavedGame? resumeData;

  /// Optional custom clue count for 6×6 and 12×12 games.
  final int? customClueTarget;

  @override
  State<SudokuGamePage> createState() => _SudokuGamePageState();
}

class _SudokuGamePageState extends State<SudokuGamePage>
    with RouteAware, WidgetsBindingObserver {
  late final SudokuGameController _controller = SudokuGameController(
    boardSize: widget.boardSize,
    customClueTarget: widget.customClueTarget,
  );
  final SudokuAiController _aiController = SudokuAiController();
  bool _outcomeDialogScheduled = false;
  bool _mistakeDialogScheduled = false;

  // Jev-related bookkeeping. Kept entirely separate from the deterministic
  // game state above — see SudokuAiController for why.
  int? _lastCellsRemaining;
  DateTime? _lastProgressAt;
  DateTime? _lastMistakeAt;
  DateTime? _lastHintAt;
  GameDifficulty? _pendingDifficultySuggestion;

  // Tracks repeated hint taps on the same cell: the first tap asks Jev for a
  // graduated hint level, a second tap on that same cell (the subtle nudge
  // wasn't enough) just reveals the value directly.
  (int, int)? _hintTapCell;
  int _hintTapCount = 0;

  static final _hintRandom = math.Random();

  /// Multiple phrasings per level so repeated hints don't read like a
  /// canned response. `none` here only ever backs the ambient nudge in
  /// [_onSmartHintAvailable] — see [_onHintPressed] for why the explicit
  /// hint button never shows it.
  static const _hintMessages = <SmartHintType, List<String>>{
    SmartHintType.none: [
      "You're doing great — no hint needed yet.",
      "Looking solid! You don't need a hand here.",
      "You've got this one — trust your logic.",
    ],
    SmartHintType.subtle: [
      'Look carefully at the highlighted row, column, and box.',
      "There's a pattern hiding in this row and box — take another look.",
      'Scan the highlighted lines again — something stands out.',
    ],
    SmartHintType.logic: [
      'Focus on numbers that can only go in one spot among the remaining '
          'candidates.',
      'Try elimination: which digit fits in only one open cell nearby?',
      "Look for a number that's missing from this box but has nowhere "
          'else to go.',
    ],
    SmartHintType.elimination: [
      'Check which candidates are already used in this row and column.',
      'Cross off the digits already placed nearby — one candidate should '
          'stand out.',
      'Compare this row and column — a number is already being ruled out.',
    ],
    SmartHintType.cell: [
      'Keep an eye on this cell…',
      'Watch closely — the answer is right here.',
      'This cell just got a little easier.',
    ],
  };

  String _pickHintMessage(SmartHintType type) {
    final options = _hintMessages[type] ?? const ['Here\'s a hint.'];
    return options[_hintRandom.nextInt(options.length)];
  }

  bool _userPaused = false;
  bool _routeCovered = false;
  bool _appBackgrounded = false;

  final GlobalKey _gridKey = GlobalKey();
  final GlobalKey _statsRowKey = GlobalKey();
  final GlobalKey _hintButtonKey = GlobalKey();
  final GlobalKey _appBarControlsKey = GlobalKey();
  bool _tutorialActive = false;
  bool _tutorialEvaluated = false;

  // Motion signals. Tokens only ever increase; widgets replay their one-shot
  // animation whenever the value they watch changes.
  bool _expectCellEntrance = true;
  int _errorToken = 0;
  int _waveToken = 0;
  int _defeatToken = 0;
  int _confettiToken = 0;
  int? _pulseDigit;
  int? _pulseBoxIndex;
  String? _celebrationMessage;
  Timer? _celebrationTimer;
  int _prevMistakes = 0;
  Set<int> _prevCompletedDigits = const <int>{};
  Set<int> _prevCompletedBoxes = const <int>{};
  bool _wasLoading = false;

  bool get _ambientPaused => _routeCovered || _appBackgrounded;

  bool get _gameUiPaused =>
      _controller.hasPlayableGrid &&
      !_controller.loading &&
      (_userPaused || _ambientPaused);

  bool _routeAwareSubscribed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onController);
    _controller.elapsedLabelNotifier.addListener(_maybeCheckStuck);
    _aiController.smartHintAvailableNotifier.addListener(_onSmartHintAvailable);
    final resume = widget.resumeData;
    if (resume == null) {
      _controller.setDifficulty(widget.difficulty);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (resume != null) {
        unawaited(_controller.resumeGame(resume));
      } else {
        unawaited(_controller.startNewGame());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final gameplay = InheritedGameplaySettings.of(context);
    final entitlements = InheritedEntitlements.of(context);
    _controller.configureGameplay(
      autoNotes:
          gameplay.autoNotes &&
          entitlements.isUnlocked(PremiumFeature.autoNotes),
      errorHighlighting:
          gameplay.errorHighlighting &&
          entitlements.isUnlocked(PremiumFeature.errorHighlighting),
      strictMistakes: gameplay.strictMistakes,
    );
    if (_routeAwareSubscribed) return;
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      appRouteObserver.subscribe(this, route);
      _routeAwareSubscribed = true;
    }
  }

  @override
  void dispose() {
    _celebrationTimer?.cancel();
    if (_routeAwareSubscribed) {
      appRouteObserver.unsubscribe(this);
    }
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onController);
    _controller.elapsedLabelNotifier.removeListener(_maybeCheckStuck);
    _aiController.smartHintAvailableNotifier.removeListener(
      _onSmartHintAvailable,
    );
    _controller.dispose();
    _aiController.dispose();
    super.dispose();
  }

  @override
  void didPushNext() {
    _setRouteCovered(true);
  }

  @override
  void didPopNext() {
    _setRouteCovered(false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _setAppBackgrounded(true);
    } else if (state == AppLifecycleState.resumed) {
      _setAppBackgrounded(false);
    }
  }

  void _setRouteCovered(bool value) {
    if (_routeCovered == value) return;
    setState(() => _routeCovered = value);
    _syncClockToPauseState();
  }

  void _setAppBackgrounded(bool value) {
    if (_appBackgrounded == value) return;
    setState(() => _appBackgrounded = value);
    _syncClockToPauseState();
  }

  void _setUserPaused(bool value) {
    if (_userPaused == value) return;
    setState(() => _userPaused = value);
    _syncClockToPauseState();
  }

  void _syncClockToPauseState() {
    final paused = _userPaused || _ambientPaused;
    if (paused) {
      _controller.pauseSolveTimer();
    } else {
      _controller.resumeSolveTimer();
    }
  }

  void _beginNewGame() {
    setState(() => _userPaused = false);
    _lastCellsRemaining = null;
    _lastProgressAt = null;
    _lastMistakeAt = null;
    _lastHintAt = null;
    _hintTapCell = null;
    _hintTapCount = 0;
    _aiController.resetForNewGame();
    final suggestion = _pendingDifficultySuggestion;
    if (suggestion != null) {
      _pendingDifficultySuggestion = null;
      if (kDebugMode) {
        debugPrint(
          '[JevUI] applying Jev-adjusted difficulty for next puzzle: '
          '${suggestion.name}',
        );
      }
      _controller.setDifficulty(suggestion);
    }
    unawaited(
      _controller.startNewGame().then((_) {
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _syncClockToPauseState();
          });
        }
      }),
    );
  }

  /// Auto-starts the interactive walkthrough exactly once, the first time a
  /// brand-new (not resumed) puzzle finishes generating — never on a resumed
  /// game, so it can't interrupt a puzzle already in progress.
  void _maybeEvaluateTutorial() {
    if (_tutorialEvaluated) return;
    if (widget.resumeData != null) {
      _tutorialEvaluated = true;
      return;
    }
    if (_controller.loading || !_controller.hasPlayableGrid) return;
    _tutorialEvaluated = true;
    unawaited(
      TutorialRepository.instance().then((repo) {
        if (!mounted || repo.hasSeenGameTutorial) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _startTutorial();
        });
      }),
    );
  }

  void _startTutorial() {
    if (!mounted || !_controller.hasPlayableGrid || _controller.loading) {
      return;
    }
    setState(() {
      _userPaused = false;
      _tutorialActive = true;
    });
  }

  void _endTutorial() {
    if (!mounted) return;
    setState(() => _tutorialActive = false);
    unawaited(
      TutorialRepository.instance().then((repo) => repo.markGameTutorialSeen()),
    );
  }

  void _onController() {
    _syncMotionSignals();
    _maybeEvaluateTutorial();

    final outcome = _controller.pendingOutcome;
    if (outcome != null && !_outcomeDialogScheduled) {
      _outcomeDialogScheduled = true;
      if (outcome == SudokuGameOutcome.won) {
        _waveToken++;
        _confettiToken++;
      } else {
        _defeatToken++;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await _showOutcome(outcome);
        } finally {
          if (mounted) {
            _outcomeDialogScheduled = false;
          }
        }
      });
    } else if (_controller.pendingMistakeAck != null &&
        !_mistakeDialogScheduled) {
      _mistakeDialogScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          if (!mounted) return;
          // Let the invalid-move flash and shake on the board land first.
          await Future<void>.delayed(const Duration(milliseconds: 420));
          if (!mounted) return;
          if (_controller.pendingMistakeAck == null) return;
          final mistakes = _controller.mistakes;
          final maxMistakes = _controller.maxMistakes;
          final analysis = _controller.lastMistakeAnalysis;
          final showAnalysis = InheritedEntitlements.of(
            context,
          ).isUnlocked(PremiumFeature.mistakeAnalysis);
          _controller.consumeMistakeAck();
          await showMistakeFeedbackDialog(
            context: context,
            mistakes: mistakes,
            maxMistakes: maxMistakes,
            analysis: analysis,
            showDetailedAnalysis: showAnalysis,
          );
        } finally {
          if (mounted) {
            _mistakeDialogScheduled = false;
          }
        }
      });
    }
    setState(() {});
  }

  /// Diffs controller state against the last notification and raises the
  /// one-shot animation signals consumed by the grid, pad, and overlays.
  void _syncMotionSignals() {
    final loading = _controller.loading;
    if (loading && !_wasLoading) {
      // A fresh puzzle build started: reset progress tracking.
      _prevMistakes = 0;
      _prevCompletedDigits = const <int>{};
      _prevCompletedBoxes = const <int>{};
      _expectCellEntrance = true;
      _pulseDigit = null;
      _pulseBoxIndex = null;
      _celebrationTimer?.cancel();
      _celebrationMessage = null;
    } else if (!loading &&
        _wasLoading &&
        _controller.hasPlayableGrid &&
        _expectCellEntrance) {
      // Cells captured the entrance flag in this build; stop offering it so a
      // later remount (pause/resume) does not replay the cascade.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_controller.loading && _controller.hasPlayableGrid) {
          setState(() => _expectCellEntrance = false);
        }
      });
    }
    _wasLoading = loading;

    if (_controller.mistakes > _prevMistakes) {
      _errorToken++;
      _lastMistakeAt = DateTime.now();
    }
    _prevMistakes = _controller.mistakes;
    _trackAiProgressSignal();

    final playing =
        !_controller.loading &&
        _controller.hasPlayableGrid &&
        _controller.pendingOutcome == null &&
        !_controller.isGameOver;
    if (!playing) return;

    final digits = _controller.digitsFullyPlaced;
    final newDigits = digits.difference(_prevCompletedDigits);
    if (newDigits.isNotEmpty) {
      _pulseDigit = newDigits.last;
      _showCelebrationMessage('Number $_pulseDigit complete! 🌟');
    }
    _prevCompletedDigits = digits;

    final boxes = _completedBoxIndexes();
    final newBoxes = boxes.difference(_prevCompletedBoxes);
    if (newBoxes.isNotEmpty) {
      _pulseBoxIndex = newBoxes.last;
      _showCelebrationMessage('Box complete! 🔥');
    }
    _prevCompletedBoxes = boxes;
  }

  // --- Jev AI wiring -------------------------------------------------
  //
  // Everything below builds the compact, non-sensitive `SudokuAiState`
  // snapshot and decides *when* it's worth asking Jev anything. None of it
  // touches Sudoku rules — the engine above remains the only source of
  // truth for the board.

  int _countEmptyCells() {
    final dim = _controller.puzzleDimension;
    var count = 0;
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (_controller.cellAt(r, c) == 0) count++;
      }
    }
    return count;
  }

  /// Updates "time since last meaningful progress" whenever the number of
  /// empty cells drops (i.e. a correct digit landed).
  void _trackAiProgressSignal() {
    if (!_controller.hasPlayableGrid || _controller.loading) return;
    final remaining = _countEmptyCells();
    final last = _lastCellsRemaining;
    if (last == null || remaining < last) {
      _lastProgressAt = DateTime.now();
    }
    _lastCellsRemaining = remaining;
  }

  SudokuAiState _buildAiState() {
    final dim = _controller.puzzleDimension;
    final now = DateTime.now();
    final recentMistake =
        _lastMistakeAt != null &&
        now.difference(_lastMistakeAt!) <= const Duration(seconds: 15);
    final recentHint =
        _lastHintAt != null &&
        now.difference(_lastHintAt!) <= const Duration(seconds: 15);
    return SudokuAiState(
      difficulty: _controller.difficulty,
      boardDimension: dim,
      maxMistakes: _controller.maxMistakes,
      mistakes: _controller.mistakes,
      hintsUsed: _controller.hintsUsed,
      cellsRemaining: _lastCellsRemaining ?? _countEmptyCells(),
      totalCells: dim * dim,
      elapsedSeconds: _controller.elapsed.inSeconds,
      recentlyMadeMistake: recentMistake,
      recentlyUsedHint: recentHint,
    );
  }

  /// Feature A trigger. Called on every elapsed-time tick (once a second),
  /// but [SudokuAiController.checkIfStuck] is a no-op unless the player also
  /// looks stuck *and* the shared cooldown has elapsed — so this does not
  /// mean an API call every second.
  void _maybeCheckStuck() {
    if (!mounted || !_aiController.isConfigured) return;
    if (!_controller.canPlay) return;
    final now = DateTime.now();
    final secondsSinceProgress = now
        .difference(_lastProgressAt ?? now)
        .inSeconds;
    final looksStuck =
        _controller.mistakes >= 2 ||
        secondsSinceProgress >= 45 ||
        (_controller.hintsUsed >= 1 && secondsSinceProgress >= 20);
    if (!looksStuck) return;
    if (kDebugMode) {
      debugPrint(
        '[JevUI] stuck heuristic matched (mistakes=${_controller.mistakes}, '
        'hintsUsed=${_controller.hintsUsed}, '
        'secondsSinceProgress=$secondsSinceProgress) → asking Jev',
      );
    }
    unawaited(_aiController.checkIfStuck(_buildAiState()));
  }

  void _onSmartHintAvailable() {
    if (!mounted) return;
    if (!_aiController.smartHintAvailableNotifier.value) return;
    if (!_controller.canPlay) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Need a hand? A smart hint is ready for you.'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Hint',
          onPressed: () => unawaited(_onHintPressed()),
        ),
      ),
    );
  }

  /// Feature B. Wraps the existing hint button: Jev only chooses how much to
  /// help, the deterministic solver (via [SudokuGameController.applyHint])
  /// still owns the actual value.
  ///
  /// The player explicitly asked for help by tapping this button, so
  /// [SmartHintType.none] is never shown here as "no hint for you" — that
  /// would punish an explicit request and feel like the button is broken.
  /// `none` is only meaningful for the ambient, unprompted nudge in
  /// [_onSmartHintAvailable]; here it's treated as the same floor as
  /// [SmartHintType.subtle] so every tap gets *something*.
  Future<void> _onHintPressed() async {
    if (!_controller.canHint) return;

    final selectedCell = (_controller.selectedRow!, _controller.selectedCol!);
    final isRepeatTap = _hintTapCell == selectedCell;
    _hintTapCell = selectedCell;
    _hintTapCount = isRepeatTap ? _hintTapCount + 1 : 1;

    if (_hintTapCount >= 2) {
      // The player already got a graduated nudge on this exact cell and
      // asked again — stop making them ask a third time and just reveal.
      if (kDebugMode) {
        debugPrint(
          '[JevUI] hint button tapped again on the same cell → revealing '
          'directly (skipping Jev)',
        );
      }
      _hintTapCell = null;
      _hintTapCount = 0;
      _lastHintAt = DateTime.now();
      _controller.applyHint();
      return;
    }

    final state = _buildAiState();
    final decision = await _aiController.resolveHintType(state);
    if (!mounted) return;
    if (kDebugMode) {
      debugPrint('[JevUI] hint button → Jev chose "${decision.type.name}"');
    }
    switch (decision.type) {
      case SmartHintType.reveal:
        if (_controller.canHint) {
          _hintTapCell = null;
          _hintTapCount = 0;
          _lastHintAt = DateTime.now();
          _controller.applyHint();
        }
      case SmartHintType.none:
        _showHintWithReveal(
          SmartHintType.subtle,
          selectedCell.$1,
          selectedCell.$2,
        );
      case SmartHintType.subtle:
        _showHintWithReveal(
          SmartHintType.subtle,
          selectedCell.$1,
          selectedCell.$2,
        );
      case SmartHintType.logic:
        _showHintWithReveal(
          SmartHintType.logic,
          selectedCell.$1,
          selectedCell.$2,
        );
      case SmartHintType.elimination:
        _showHintWithReveal(
          SmartHintType.elimination,
          selectedCell.$1,
          selectedCell.$2,
        );
      case SmartHintType.cell:
        _showHintWithReveal(
          SmartHintType.cell,
          selectedCell.$1,
          selectedCell.$2,
        );
    }
  }

  /// Shows [type]'s message plus the correct value for ([row], [col])
  /// blurred out behind a "Reveal" action — every hint level gets the same
  /// escalation path, not just [SmartHintType.cell]. The player chooses
  /// whether to actually see (and commit) it, rather than it being shown
  /// outright. Tapping Reveal calls [SudokuGameController.applyHint] for
  /// real (writes the value, counts as a hint) — but only if the same cell
  /// is still selected, since the snackbar can outlive the player moving
  /// elsewhere.
  void _showHintWithReveal(SmartHintType type, int row, int col) {
    final message = _pickHintMessage(type);
    final peek = _controller.peekSolutionValue(row, col);
    if (peek == null) {
      _showHintMessage(message);
      return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: _NumberHintSnackContent(
          message: message,
          number: peek,
          onReveal: () {
            if (kDebugMode) {
              debugPrint('[JevUI] hint revealed by player at ($row, $col)');
            }
            if (_controller.selectedRow != row ||
                _controller.selectedCol != col ||
                !_controller.canHint) {
              return;
            }
            _hintTapCell = null;
            _hintTapCount = 0;
            _lastHintAt = DateTime.now();
            _controller.applyHint();
          },
        ),
      ),
    );
  }

  void _showHintMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Feature C. Fire-and-forget: kicked off right when a puzzle ends so the
  /// answer (if any) is ready by the time the player taps "New game" from
  /// the outcome dialog, without making them wait for it.
  void _requestDifficultyAdjustment() {
    if (!_aiController.isConfigured) return;
    final state = _buildAiState();
    unawaited(
      _aiController.resolveDifficultyAdjustment(state).then((decision) {
        if (!mounted) return;
        _pendingDifficultySuggestion = _adjustedDifficulty(
          _controller.difficulty,
          decision.adjustment,
        );
        if (kDebugMode) {
          debugPrint(
            '[JevUI] post-puzzle → Jev says "${decision.adjustment.name}", '
            'next puzzle will be ${_pendingDifficultySuggestion!.name} '
            '(was ${_controller.difficulty.name})',
          );
        }
      }),
    );
  }

  GameDifficulty _adjustedDifficulty(
    GameDifficulty current,
    DifficultyAdjustment adjustment,
  ) {
    final order = GameDifficulty.values;
    final delta = switch (adjustment) {
      DifficultyAdjustment.easier => -1,
      DifficultyAdjustment.same => 0,
      DifficultyAdjustment.harder => 1,
    };
    final next = (order.indexOf(current) + delta).clamp(0, order.length - 1);
    return order[next];
  }

  Set<int> _completedBoxIndexes() {
    final dim = _controller.puzzleDimension;
    final boxRows = _controller.boxRowsResolved;
    final boxCols = _controller.boxColsResolved;
    final boxesPerRow = dim ~/ boxCols;
    final completed = <int>{};
    for (var r = 0; r < dim; r += boxRows) {
      for (var c = 0; c < dim; c += boxCols) {
        var full = true;
        for (var i = 0; i < boxRows && full; i++) {
          for (var j = 0; j < boxCols; j++) {
            if (_controller.cellAt(r + i, c + j) == 0) {
              full = false;
              break;
            }
          }
        }
        if (full) {
          completed.add((r ~/ boxRows) * boxesPerRow + (c ~/ boxCols));
        }
      }
    }
    return completed;
  }

  void _showCelebrationMessage(String message) {
    _celebrationTimer?.cancel();
    _celebrationMessage = message;
    _celebrationTimer = Timer(const Duration(milliseconds: 1500), () {
      // Also retire the pulse signals so the same box or digit can celebrate
      // again if the player empties and refills it.
      if (mounted) {
        setState(() {
          _celebrationMessage = null;
          _pulseDigit = null;
          _pulseBoxIndex = null;
        });
      }
    });
  }

  void _confirmExitGame() {
    final colorScheme = Theme.of(context).colorScheme;
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.exit_to_app_rounded,
          size: 36,
          color: colorScheme.primary,
        ),
        title: const Text('Exit game?'),
        content: const Text(
          'Are you sure you want to leave? Your puzzle progress stays on this '
          'device until you start a new game.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    ).then((exit) {
      if (exit == true && mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  void _confirmNewGame() {
    final colorScheme = Theme.of(context).colorScheme;
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.refresh_rounded, size: 36, color: colorScheme.primary),
        title: const Text('New game?'),
        content: const Text(
          'Are you sure you want a new game? Your current puzzle progress will '
          'be replaced.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('New game'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        _beginNewGame();
      }
    });
  }

  Future<void> _showOutcome(SudokuGameOutcome outcome) async {
    if (!mounted) return;
    if (_controller.pendingOutcome != outcome) return;

    // Let the celebration (confetti + board wave) or the defeat beat (shake +
    // vignette + desaturation) breathe before the dialog takes the stage.
    await Future<void>.delayed(
      outcome == SudokuGameOutcome.won
          ? const Duration(milliseconds: 800)
          : const Duration(milliseconds: 620),
    );
    if (!mounted) return;
    if (_controller.pendingOutcome != outcome) return;

    _requestDifficultyAdjustment();

    if (outcome == SudokuGameOutcome.won) {
      final time = _controller.elapsedLabel;
      final record = SudokuWinRecord.capture(
        difficulty: _controller.difficulty,
        elapsed: _controller.elapsed,
        mistakes: _controller.mistakes,
        hintsUsed: _controller.hintsUsed,
        dimension: _controller.puzzleDimension,
      );
      try {
        final repo = await WinHistoryRepository.instance();
        await repo.addWin(record);
      } catch (_) {
        // Persistence is best-effort; gameplay should still feel complete.
      }
      if (!mounted) return;
      await showAnimatedSuccessDialog(
        context: context,
        timeLabel: time,
        difficulty: _controller.difficulty,
        mistakes: _controller.mistakes,
        hintsUsed: _controller.hintsUsed,
        onNewGame: () {
          if (!mounted) return;
          _beginNewGame();
        },
        onHome: () {
          if (!mounted) return;
          Navigator.of(context).pop();
        },
      );
    } else {
      final time = _controller.elapsedLabel;
      final lossRecord = SudokuWinRecord.captureLoss(
        difficulty: _controller.difficulty,
        elapsed: _controller.elapsed,
        mistakes: _controller.mistakes,
        hintsUsed: _controller.hintsUsed,
        dimension: _controller.puzzleDimension,
      );
      try {
        final repo = await WinHistoryRepository.instance();
        await repo.addRecord(lossRecord);
      } catch (_) {
        // Persistence is best-effort.
      }
      if (!mounted) return;
      await showGameOverDialog(
        context: context,
        timeLabel: time,
        difficulty: _controller.difficulty,
        mistakes: _controller.mistakes,
        maxMistakes: _controller.maxMistakes,
        hintsUsed: _controller.hintsUsed,
        onNewGame: () {
          if (!mounted) return;
          _beginNewGame();
        },
        onHome: () {
          if (!mounted) return;
          Navigator.of(context).pop();
        },
      );
    }
    if (!mounted) return;
    _controller.consumeOutcome();
  }

  bool get _canUsePauseControl {
    if (!_controller.hasPlayableGrid || _controller.loading) return false;
    if (_controller.pendingOutcome != null) return false;
    if (_controller.isPuzzleComplete || _controller.isGameOver) return false;
    if (_ambientPaused) return false;
    return true;
  }

  void _undo() {
    if (!ensureFeatureAccess(context, PremiumFeature.undoRedo)) return;
    _controller.undo();
  }

  void _redo() {
    if (!ensureFeatureAccess(context, PremiumFeature.undoRedo)) return;
    _controller.redo();
  }

  void _toggleNotesMode() {
    _controller.toggleNotesMode();
  }

  void _requestSmartHint() {
    if (!ensureFeatureAccess(context, PremiumFeature.smartHints)) return;
    if (!ensureFeatureAccess(context, PremiumFeature.techniqueCoach)) return;
    _controller.computeSmartHint();
  }

  void _setCheckpoint() {
    if (!_controller.canPlay) return;
    _controller.setCheckpoint();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Checkpoint saved. Undo to checkpoint returns here.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  void _undoToCheckpoint() {
    if (!ensureFeatureAccess(context, PremiumFeature.undoRedo)) return;
    if (!_controller.canUndoToCheckpoint) return;
    _controller.undoToCheckpoint();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Returned to checkpoint.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _showSolutionPreview() async {
    if (!ensureFeatureAccess(context, PremiumFeature.solutionPreview)) return;
    final solution = _controller.solutionGrid;
    if (solution == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => _SolutionPreviewDialog(
        dimension: _controller.puzzleDimension,
        boxRows: _controller.boxRowsResolved,
        boxCols: _controller.boxColsResolved,
        solution: solution,
        canFill: _controller.canPlay,
        onFill: () {
          Navigator.of(ctx).pop();
          _controller.revealFullSolution();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasGrid = _controller.hasPlayableGrid;
    final loading = _controller.loading;
    final err = _controller.error;
    final defeated = _controller.pendingOutcome == SudokuGameOutcome.lost;
    final mistakesRatio = (_controller.mistakes / _controller.maxMistakes)
        .clamp(0.0, 1.0);
    final hintsAnimated = InheritedEntitlements.of(
      context,
    ).isUnlocked(PremiumFeature.hintAnimations);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (_tutorialActive) {
          _endTutorial();
          return;
        }
        _confirmExitGame();
      },
      child: Stack(
        children: [
          _buildScaffold(
            context,
            theme,
            colorScheme,
            hasGrid,
            loading,
            err,
            defeated,
            mistakesRatio,
            hintsAnimated,
          ),
          if (_tutorialActive)
            InteractiveGameTutorial(
              controller: _controller,
              gridKey: _gridKey,
              statsRowKey: _statsRowKey,
              hintButtonKey: _hintButtonKey,
              appBarControlsKey: _appBarControlsKey,
              onDone: _endTutorial,
            ),
        ],
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    bool hasGrid,
    bool loading,
    String? err,
    bool defeated,
    double mistakesRatio,
    bool hintsAnimated,
  ) {
    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _confirmExitGame,
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mascot(mood: MascotMood.idle, size: 28),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${widget.boardSize.label} board',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    widget.customClueTarget != null && widget.resumeData == null
                        ? '${_controller.difficulty.title} · ${widget.customClueTarget} clues'
                        : _controller.difficulty.title,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _GameHelpMenuButton(
            onHowToPlay: () => showHowToPlay(context),
            onGuidedDemo: hasGrid && !loading ? _startTutorial : null,
            onSolutionPreview: hasGrid && !loading
                ? _showSolutionPreview
                : null,
            onSetCheckpoint: hasGrid && !loading && _controller.canPlay
                ? _setCheckpoint
                : null,
            onUndoToCheckpoint:
                hasGrid && !loading && _controller.canUndoToCheckpoint
                ? _undoToCheckpoint
                : null,
          ),
          const ThemeModePickerButton(),
          Row(
            key: _appBarControlsKey,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_userPaused)
                IconButton(
                  tooltip: 'Resume',
                  onPressed: () => _setUserPaused(false),
                  icon: const Icon(Icons.play_arrow_rounded),
                )
              else
                IconButton(
                  tooltip: 'Pause',
                  onPressed: _canUsePauseControl
                      ? () => _setUserPaused(true)
                      : null,
                  icon: const Icon(Icons.pause_rounded),
                ),
              IconButton(
                tooltip: 'New puzzle',
                onPressed: _controller.loading ? null : _confirmNewGame,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    key: _statsRowKey,
                    children: [
                      Expanded(
                        child: FadeSlideIn(
                          index: 0,
                          child: ValueListenableBuilder<String>(
                            valueListenable: _controller.elapsedLabelNotifier,
                            builder: (context, timeLabel, _) {
                              return _GameStatCard(
                                icon: Icons.timer_outlined,
                                label: 'Time',
                                value: timeLabel,
                                colorScheme: colorScheme,
                                theme: theme,
                                accent: colorScheme.primaryContainer,
                                onAccent: colorScheme.onPrimaryContainer,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FadeSlideIn(
                          index: 1,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: mistakesRatio),
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOutCubic,
                            builder: (context, ratio, child) {
                              return _GameStatCard(
                                icon: Icons.favorite_rounded,
                                label: 'Hearts',
                                value: '',
                                valueWidget: HeartsRow(
                                  mistakes: _controller.mistakes,
                                  maxMistakes: _controller.maxMistakes,
                                  color: colorScheme.error,
                                ),
                                colorScheme: colorScheme,
                                theme: theme,
                                accent: Color.lerp(
                                  colorScheme.tertiaryContainer,
                                  colorScheme.errorContainer,
                                  ratio * 0.9,
                                )!,
                                onAccent: Color.lerp(
                                  colorScheme.onTertiaryContainer,
                                  colorScheme.onErrorContainer,
                                  ratio,
                                )!,
                                pulseToken: _controller.mistakes,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, -0.4),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: err != null
                          ? DecoratedBox(
                              key: ValueKey(err),
                              decoration: BoxDecoration(
                                color: colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: colorScheme.error.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      color: colorScheme.onErrorContainer,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        err,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onErrorContainer,
                                              height: 1.35,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  if (hasGrid) ...[
                    if (err != null) const SizedBox(height: 12),
                    if (_gameUiPaused)
                      _PausePlaceholder(
                        userPaused: _userPaused,
                        ambientPaused: _ambientPaused,
                        onResume: () => _setUserPaused(false),
                        colorScheme: colorScheme,
                        theme: theme,
                      )
                    else ...[
                      Stack(
                        children: [
                          ShakeOnSignal(
                            key: _gridKey,
                            signal: _defeatToken,
                            intensity: 10,
                            duration: const Duration(milliseconds: 560),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: defeated ? 0.15 : 1.0),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (context, saturation, child) {
                                if (saturation > 0.999) return child!;
                                return ColorFiltered(
                                  colorFilter: ColorFilter.saturation(
                                    saturation,
                                  ),
                                  child: child,
                                );
                              },
                              child: SudokuGrid(
                                dimension: _controller.puzzleDimension,
                                boxRows: _controller.boxRowsResolved,
                                boxCols: _controller.boxColsResolved,
                                valueAt: _controller.cellAt,
                                selectedRow: _controller.selectedRow,
                                selectedCol: _controller.selectedCol,
                                highlightDigit: _controller.highlightDigit,
                                isGiven: _controller.isGiven,
                                onCellTap: _controller.selectCell,
                                playCellEntrance: _expectCellEntrance,
                                pulseDigit: _pulseDigit,
                                pulseBoxIndex: _pulseBoxIndex,
                                waveToken: _waveToken,
                                errorToken: _errorToken,
                                notesAt: _controller.notesAt,
                                errorCellIndexes:
                                    _controller.conflictCellIndexes,
                                hintTargetCells: hintsAnimated
                                    ? _controller.hintTargetCells
                                    : const <int>{},
                                hintRelatedCells: hintsAnimated
                                    ? _controller.hintRelatedCells
                                    : const <int>{},
                                hintEliminationCells: hintsAnimated
                                    ? _controller.hintEliminationCells
                                    : const <int>{},
                                hintEliminationDigits: hintsAnimated
                                    ? _controller.hintEliminationDigits
                                    : const <int, Set<int>>{},
                                hintToken: hintsAnimated
                                    ? _controller.hintToken
                                    : 0,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 240),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeInCubic,
                                    transitionBuilder: (child, animation) =>
                                        FadeTransition(
                                          opacity: animation,
                                          child: SlideTransition(
                                            position: Tween<Offset>(
                                              begin: const Offset(0, -0.6),
                                              end: Offset.zero,
                                            ).animate(animation),
                                            child: child,
                                          ),
                                        ),
                                    child: _celebrationMessage == null
                                        ? const SizedBox.shrink()
                                        : _CelebrationPill(
                                            key: ValueKey(_celebrationMessage),
                                            message: _celebrationMessage!,
                                            colorScheme: colorScheme,
                                            theme: theme,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      FadeSlideIn(
                        index: 2,
                        child: _GameToolBar(
                          canPlay: _controller.canPlay,
                          canUndo: _controller.canUndo,
                          canRedo: _controller.canRedo,
                          notesMode: _controller.notesMode,
                          autoNotes: _controller.autoNotes,
                          hintActive:
                              _controller.activeHint != null &&
                              _controller.hintCardVisible,
                          onUndo: _undo,
                          onRedo: _redo,
                          onToggleNotes: _toggleNotesMode,
                          onCoach: _requestSmartHint,
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child:
                            _controller.activeHint != null &&
                                _controller.hintCardVisible
                            ? Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: _HintCoachCard(
                                  hint: _controller.activeHint!,
                                  canApply: _controller.canPlay,
                                  onApply: () {
                                    final applied = _controller
                                        .applySmartHint();
                                    if (!applied && mounted) {
                                      final error = _controller.error;
                                      if (error != null) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(error)),
                                        );
                                      }
                                    }
                                  },
                                  onDismiss: _controller.dismissHint,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 16),
                      FadeSlideIn(
                        index: 3,
                        child: NumberPad(
                          maxDigit: _controller.maxDigit,
                          enabled: _controller.canPlay,
                          hintEnabled: _controller.canHint,
                          activeDigit: _controller.highlightDigit,
                          digitsFullyPlaced: _controller.digitsFullyPlaced,
                          onDigit: _controller.numberPadDigit,
                          onErase: _controller.clearCell,
                          onHint: () => unawaited(_onHintPressed()),
                          hintButtonKey: _hintButtonKey,
                          notesMode: _controller.notesMode,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: SignalFlash(
                  signal: _defeatToken,
                  color: colorScheme.error,
                ),
              ),
            ),
            Positioned.fill(child: ConfettiBurst(signal: _confettiToken)),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              reverseDuration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: loading
                  ? ColoredBox(
                      key: const ValueKey('loading'),
                      color: colorScheme.surface.withValues(alpha: 0.82),
                      child: Center(
                        child: Card(
                          elevation: 2,
                          shadowColor: colorScheme.shadow.withValues(
                            alpha: 0.2,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 24,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  widget.resumeData != null
                                      ? 'Restoring your puzzle…'
                                      : 'Building puzzle…',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.resumeData != null
                                      ? 'Picking up right where you left off'
                                      : 'Finding a unique ${widget.boardSize.label} grid for you',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('idle')),
            ),
          ],
        ),
      ),
    );
  }
}

enum _HelpAction {
  howToPlay,
  guidedDemo,
  solutionPreview,
  setCheckpoint,
  undoToCheckpoint,
}

/// Single app-bar icon that folds guidance and game helpers into one menu,
/// keeping the bar compact enough to leave room for the board/difficulty
/// title next to it.
class _GameHelpMenuButton extends StatelessWidget {
  const _GameHelpMenuButton({
    required this.onHowToPlay,
    required this.onGuidedDemo,
    required this.onSolutionPreview,
    required this.onSetCheckpoint,
    required this.onUndoToCheckpoint,
  });

  final VoidCallback onHowToPlay;
  final VoidCallback? onGuidedDemo;
  final VoidCallback? onSolutionPreview;
  final VoidCallback? onSetCheckpoint;
  final VoidCallback? onUndoToCheckpoint;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_HelpAction>(
      tooltip: 'Game menu',
      icon: const Icon(Icons.help_outline_rounded),
      onSelected: (action) {
        switch (action) {
          case _HelpAction.howToPlay:
            onHowToPlay();
          case _HelpAction.guidedDemo:
            onGuidedDemo?.call();
          case _HelpAction.solutionPreview:
            onSolutionPreview?.call();
          case _HelpAction.setCheckpoint:
            onSetCheckpoint?.call();
          case _HelpAction.undoToCheckpoint:
            onUndoToCheckpoint?.call();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_HelpAction>(
          value: _HelpAction.howToPlay,
          child: _MenuItemContent(
            icon: Icons.menu_book_rounded,
            title: 'How to play',
            subtitle: 'Rules & controls',
          ),
        ),
        PopupMenuItem<_HelpAction>(
          value: _HelpAction.guidedDemo,
          enabled: onGuidedDemo != null,
          child: _MenuItemContent(
            icon: Icons.school_rounded,
            title: 'Guided demo',
            subtitle: 'Learn by doing, on this board',
          ),
        ),
        PopupMenuItem<_HelpAction>(
          value: _HelpAction.setCheckpoint,
          enabled: onSetCheckpoint != null,
          child: _MenuItemContent(
            icon: Icons.flag_rounded,
            title: 'Set checkpoint',
            subtitle: 'Save this position before a risky move',
          ),
        ),
        PopupMenuItem<_HelpAction>(
          value: _HelpAction.undoToCheckpoint,
          enabled: onUndoToCheckpoint != null,
          child: _MenuItemContent(
            icon: Icons.settings_backup_restore_rounded,
            title: 'Undo to checkpoint',
            subtitle: 'Return to your last checkpoint',
          ),
        ),
        PopupMenuItem<_HelpAction>(
          value: _HelpAction.solutionPreview,
          enabled: onSolutionPreview != null,
          child: _MenuItemContent(
            icon: Icons.visibility_rounded,
            title: 'Solution preview',
            subtitle: 'Inspect the completed grid',
          ),
        ),
      ],
    );
  }
}

class _MenuItemContent extends StatelessWidget {
  const _MenuItemContent({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GameStatCard extends StatelessWidget {
  const _GameStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.colorScheme,
    required this.theme,
    required this.accent,
    required this.onAccent,
    this.pulseToken,
    this.valueWidget,
  });

  final IconData icon;
  final String label;
  final String value;
  final ColorScheme colorScheme;
  final ThemeData theme;
  final Color accent;
  final Color onAccent;

  /// When set, the value re-pops whenever this token changes (mistake made).
  final Object? pulseToken;

  /// Overrides the plain text value with a richer widget (e.g. [HeartsRow]).
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    Widget valueText =
        valueWidget ??
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          overflow: TextOverflow.ellipsis,
        );
    if (pulseToken != null) {
      valueText = TweenAnimationBuilder<double>(
        key: ValueKey(pulseToken),
        tween: Tween(begin: 0.55, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: valueText,
      );
    }

    return Material(
      color: colorScheme.surface,
      elevation: 0,
      surfaceTintColor: colorScheme.surfaceTint.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: accent,
              child: Icon(icon, color: onAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  valueText,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Content of the "cell" smart-hint snackbar: a message line plus the
/// correct number blurred out behind a "Reveal" action. Manages its own
/// local reveal/hide state (independent of the page's rebuilds) and calls
/// [onReveal] exactly once, the moment the player actually asks to see it.
class _NumberHintSnackContent extends StatefulWidget {
  const _NumberHintSnackContent({
    required this.message,
    required this.number,
    required this.onReveal,
  });

  final String message;
  final int number;
  final VoidCallback onReveal;

  @override
  State<_NumberHintSnackContent> createState() =>
      _NumberHintSnackContentState();
}

class _NumberHintSnackContentState extends State<_NumberHintSnackContent> {
  bool _revealed = false;

  void _reveal() {
    if (_revealed) return;
    setState(() => _revealed = true);
    widget.onReveal();
  }

  @override
  Widget build(BuildContext context) {
    final numberStyle = const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.message),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Your number: '),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _revealed
                        ? Text(
                            '${widget.number}',
                            key: const ValueKey('revealed'),
                            style: numberStyle,
                          )
                        : ImageFiltered(
                            key: const ValueKey('hidden'),
                            imageFilter: ui.ImageFilter.blur(
                              sigmaX: 5,
                              sigmaY: 5,
                            ),
                            child: Text('${widget.number}', style: numberStyle),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!_revealed)
          TextButton(onPressed: _reveal, child: const Text('Reveal')),
      ],
    );
  }
}

/// Floating "progress made" chip that briefly overlays the top of the board
/// when a digit or box is completed.
class _CelebrationPill extends StatelessWidget {
  const _CelebrationPill({
    super.key,
    required this.message,
    required this.colorScheme,
    required this.theme,
  });

  final String message;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.7, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: colorScheme.secondary.withValues(alpha: 0.4),
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mascot(mood: MascotMood.cheer, size: 22),
            const SizedBox(width: 4),
            const SizedBox(width: 6),
            Text(
              message,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameToolBar extends StatelessWidget {
  const _GameToolBar({
    required this.canPlay,
    required this.canUndo,
    required this.canRedo,
    required this.notesMode,
    required this.autoNotes,
    required this.hintActive,
    required this.onUndo,
    required this.onRedo,
    required this.onToggleNotes,
    required this.onCoach,
  });

  final bool canPlay;
  final bool canUndo;
  final bool canRedo;
  final bool notesMode;
  final bool autoNotes;
  final bool hintActive;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onToggleNotes;
  final VoidCallback onCoach;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerLow.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Row(
          children: [
            Expanded(
              child: _ToolButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                enabled: canPlay && canUndo,
                onTap: onUndo,
              ),
            ),
            Expanded(
              child: _ToolButton(
                icon: Icons.redo_rounded,
                label: 'Redo',
                enabled: canPlay && canRedo,
                onTap: onRedo,
              ),
            ),
            Expanded(
              child: _ToolButton(
                icon: notesMode
                    ? Icons.edit_note_rounded
                    : Icons.edit_note_outlined,
                label: notesMode
                    ? 'Notes on'
                    : autoNotes
                    ? 'Notes auto'
                    : 'Notes',
                enabled: canPlay,
                active: notesMode,
                activeColor: colorScheme.tertiaryContainer,
                activeForeground: colorScheme.onTertiaryContainer,
                onTap: onToggleNotes,
              ),
            ),
            Expanded(
              child: _ToolButton(
                icon: Icons.auto_awesome_rounded,
                label: hintActive ? 'Hint open' : 'Coach',
                enabled: canPlay,
                active: hintActive,
                activeColor: colorScheme.primaryContainer,
                activeForeground: colorScheme.onPrimaryContainer,
                onTap: onCoach,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.active = false,
    this.activeColor,
    this.activeForeground,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;
  final Color? activeForeground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final foreground = !enabled
        ? colorScheme.onSurface.withValues(alpha: 0.35)
        : active
        ? activeForeground ?? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              color: active
                  ? activeColor ?? colorScheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 21, color: foreground),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HintCoachCard extends StatelessWidget {
  const _HintCoachCard({
    required this.hint,
    required this.canApply,
    required this.onApply,
    required this.onDismiss,
  });

  final SudokuHint hint;
  final bool canApply;
  final VoidCallback onApply;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final gameColors = context.gameColors;
    final isSolution = hint.technique == SudokuTechnique.solutionReveal;
    final targetLabel = hint.isPlacement
        ? '${hint.target} = ${hint.value}'
        : hint.isElimination
        ? 'Remove candidates'
        : 'Deduction';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSolution
              ? colorScheme.outlineVariant
              : gameColors.gold.withValues(alpha: 0.65),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: isSolution
                    ? colorScheme.surfaceContainerHighest
                    : gameColors.gold.withValues(alpha: 0.22),
                child: Icon(
                  isSolution
                      ? Icons.visibility_rounded
                      : Icons.lightbulb_rounded,
                  size: 18,
                  color: isSolution
                      ? colorScheme.onSurfaceVariant
                      : gameColors.onGold,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hint.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      targetLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSolution)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Uses solution',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hint.explanation,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
          if (hint.steps.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < hint.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hint.steps[i],
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (hint.eliminations.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in hint.eliminations.take(10))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${e.cell}: −${e.digits.join(', ')}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onDismiss, child: const Text('Dismiss')),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: canApply ? onApply : null,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  hint.isPlacement
                      ? 'Place ${hint.value}'
                      : hint.isElimination
                      ? 'Apply elimination'
                      : 'Apply',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SolutionPreviewDialog extends StatelessWidget {
  const _SolutionPreviewDialog({
    required this.dimension,
    required this.boxRows,
    required this.boxCols,
    required this.solution,
    required this.canFill,
    required this.onFill,
  });

  final int dimension;
  final int boxRows;
  final int boxCols;
  final List<List<int>> solution;
  final bool canFill;
  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final side = (MediaQuery.sizeOf(context).width - 96).clamp(200.0, 340.0);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.visibility_rounded, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Solution preview',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Read-only view of the completed grid. Filling the board counts '
              'the empty cells as hints and ends this puzzle as solved.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: SizedBox(
                width: side,
                height: side,
                child: SudokuGrid(
                  dimension: dimension,
                  boxRows: boxRows,
                  boxCols: boxCols,
                  valueAt: (r, c) => solution[r][c],
                  selectedRow: null,
                  selectedCol: null,
                  highlightDigit: null,
                  isGiven: (_, _) => true,
                  onCellTap: (_, _) {},
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: canFill ? onFill : null,
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text('Fill board'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PausePlaceholder extends StatelessWidget {
  const _PausePlaceholder({
    required this.userPaused,
    required this.ambientPaused,
    required this.onResume,
    required this.colorScheme,
    required this.theme,
  });

  final bool userPaused;
  final bool ambientPaused;
  final VoidCallback onResume;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final message = !userPaused && ambientPaused
        ? 'Timer is paused while you are away. Your puzzle will reappear when you return.'
        : userPaused && !ambientPaused
        ? 'Timer is paused. Tap Resume when you are ready to continue.'
        : 'Timer is paused. Come back to the game or tap Resume to continue.';

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: Material(
        key: ValueKey('$userPaused-$ambientPaused'),
        color: colorScheme.surface,
        elevation: 1,
        surfaceTintColor: colorScheme.primary.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PulseLoop(
                amplitude: 0.05,
                halfPeriod: const Duration(milliseconds: 1100),
                child: Icon(
                  Icons.pause_circle_filled_rounded,
                  size: 58,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Paused',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              if (userPaused) ...[
                const SizedBox(height: 26),
                PressableScale(
                  child: FilledButton.icon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Resume'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
