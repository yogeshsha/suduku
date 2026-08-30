import 'package:flutter/material.dart';

import '../../application/sudoku_game_controller.dart';
import 'rule_example_demo.dart';
import 'spotlight_overlay.dart';

enum _StepKind { info, waitForCellSelect, waitForHintUse }

class _Step {
  const _Step({
    required this.title,
    required this.body,
    required this.kind,
    this.targetKey,
    this.primaryLabel,
    this.demoBuilder,
  });

  final String title;
  final String body;
  final _StepKind kind;
  final GlobalKey? targetKey;
  final String? primaryLabel;

  /// When set, this step embeds an interactive rule demo instead of showing
  /// a plain advance button; calling the passed callback advances the step.
  final Widget Function(VoidCallback onSolved)? demoBuilder;
}

/// Interactive first-run walkthrough shown over [SudokuGamePage].
///
/// Unlike the static "How to play" sheet, this teaches by having the player
/// perform the real actions (select a cell, tap the hint button) on the live
/// board — [SpotlightOverlay] punches a hole over the real widget so the tap
/// lands on the actual game control, not a facsimile of it.
class InteractiveGameTutorial extends StatefulWidget {
  const InteractiveGameTutorial({
    super.key,
    required this.controller,
    required this.gridKey,
    required this.statsRowKey,
    required this.hintButtonKey,
    required this.appBarControlsKey,
    required this.onDone,
  });

  final SudokuGameController controller;
  final GlobalKey gridKey;
  final GlobalKey statsRowKey;
  final GlobalKey hintButtonKey;
  final GlobalKey appBarControlsKey;

  /// Called exactly once, whether the tutorial finished or was skipped.
  final VoidCallback onDone;

  @override
  State<InteractiveGameTutorial> createState() =>
      _InteractiveGameTutorialState();
}

class _InteractiveGameTutorialState extends State<InteractiveGameTutorial> {
  int _stepIndex = 0;
  int? _targetRow;
  int? _targetCol;
  bool _done = false;

  late final List<_Step> _steps = _buildSteps();

  @override
  void initState() {
    super.initState();
    _pickTargetCell();
  }

  void _pickTargetCell() {
    final controller = widget.controller;
    final dim = controller.puzzleDimension;
    for (var r = 0; r < dim; r++) {
      for (var c = 0; c < dim; c++) {
        if (!controller.isGiven(r, c) && controller.cellAt(r, c) == 0) {
          _targetRow = r;
          _targetCol = c;
          return;
        }
      }
    }
  }

  List<_Step> _buildSteps() {
    final hasTarget = _targetRow != null && _targetCol != null;
    return [
      const _Step(
        title: 'Welcome, puzzler! 👋',
        body:
            "Let's learn the moves in a few quick taps — right on your new "
            'board.',
        kind: _StepKind.info,
        primaryLabel: "Let's go",
      ),
      _Step(
        title: 'The goal',
        body:
            'Fill every row, column, and bold box with each number exactly '
            'once — no repeats anywhere.',
        kind: _StepKind.info,
        targetKey: widget.gridKey,
        primaryLabel: 'Next',
      ),
      _Step(
        title: 'Rule 1: every box',
        body:
            'Each bold 3×3 box holds every number 1–9 exactly once. This box '
            'is missing just one — which number has to go there?',
        kind: _StepKind.info,
        demoBuilder: (onSolved) => RuleExampleDemo(
          shape: RuleExampleShape.box,
          values: const [5, 3, 4, 6, 7, 2, 1, 9, 0],
          onSolved: onSolved,
        ),
      ),
      _Step(
        title: 'Rule 2: every row',
        body:
            'Each row also needs every number 1–9, once each, left to right. '
            'Find the missing one.',
        kind: _StepKind.info,
        demoBuilder: (onSolved) => RuleExampleDemo(
          shape: RuleExampleShape.row,
          values: const [8, 2, 3, 0, 5, 9, 6, 1, 7],
          onSolved: onSolved,
        ),
      ),
      _Step(
        title: 'Rule 3: every column',
        body:
            'And every column needs every number 1–9, once each, top to '
            'bottom. Same idea — what belongs here?',
        kind: _StepKind.info,
        demoBuilder: (onSolved) => RuleExampleDemo(
          shape: RuleExampleShape.column,
          values: const [3, 7, 1, 4, 9, 0, 2, 8, 5],
          onSolved: onSolved,
        ),
      ),
      if (hasTarget)
        _Step(
          title: 'Select a cell',
          body: 'Tap the highlighted cell to select it.',
          kind: _StepKind.waitForCellSelect,
          targetKey: widget.gridKey,
        ),
      if (hasTarget)
        _Step(
          title: 'Try a hint',
          body:
              'Stuck, or just curious? Tap Cubby hint to reveal the correct '
              'number for the cell you selected.',
          kind: _StepKind.waitForHintUse,
          targetKey: widget.hintButtonKey,
        ),
      _Step(
        title: 'Time & hearts',
        body:
            'Your solve time runs up here. Each wrong move costs a heart — '
            'lose them all and the puzzle ends.',
        kind: _StepKind.info,
        targetKey: widget.statsRowKey,
        primaryLabel: 'Next',
      ),
      _Step(
        title: 'You are all set!',
        body:
            'Pause anytime or start a fresh puzzle from up here. Good luck — '
            'have fun!',
        kind: _StepKind.info,
        targetKey: widget.appBarControlsKey,
        primaryLabel: 'Start playing!',
      ),
    ];
  }

  Rect? _globalRectFor(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Rect? _cellRect(int row, int col) {
    final gridRect = _globalRectFor(widget.gridKey);
    if (gridRect == null) return null;
    final inner = gridRect.deflate(4);
    final dim = widget.controller.puzzleDimension;
    final cellSize = inner.width / dim;
    return Rect.fromLTWH(
      inner.left + col * cellSize,
      inner.top + row * cellSize,
      cellSize,
      cellSize,
    );
  }

  Rect? _holeRectFor(_Step step) {
    if (step.kind == _StepKind.waitForCellSelect &&
        _targetRow != null &&
        _targetCol != null) {
      return _cellRect(_targetRow!, _targetCol!);
    }
    final key = step.targetKey;
    if (key == null) return null;
    return _globalRectFor(key);
  }

  void _advanceFrom(int fromIndex) {
    if (!mounted || _stepIndex != fromIndex) return;
    if (_stepIndex >= _steps.length - 1) {
      _finish();
      return;
    }
    setState(() => _stepIndex++);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    if (_steps.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      return const SizedBox.shrink();
    }

    final index = _stepIndex.clamp(0, _steps.length - 1);
    final step = _steps[index];
    final controller = widget.controller;

    if (step.kind == _StepKind.waitForCellSelect) {
      if (controller.selectedRow == _targetRow &&
          controller.selectedCol == _targetCol) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _advanceFrom(index),
        );
      }
    } else if (step.kind == _StepKind.waitForHintUse) {
      if (_targetRow != null &&
          _targetCol != null &&
          controller.cellAt(_targetRow!, _targetCol!) != 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _advanceFrom(index),
        );
      }
    }

    final waitingLabel = switch (step.kind) {
      _StepKind.waitForCellSelect => 'Tap the highlighted cell',
      _StepKind.waitForHintUse => 'Tap the hint button',
      _StepKind.info => null,
    };

    return SpotlightOverlay(
      key: ValueKey(index),
      holeRect: _holeRectFor(step),
      title: step.title,
      body: step.body,
      stepIndex: index,
      stepCount: _steps.length,
      waitingLabel: waitingLabel,
      primaryLabel: step.primaryLabel,
      onPrimary: step.primaryLabel == null ? null : () => _advanceFrom(index),
      onSkip: _finish,
      extra: step.demoBuilder?.call(() => _advanceFrom(index)),
    );
  }
}
