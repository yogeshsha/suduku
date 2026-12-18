import 'dart:async';

import 'package:flutter/material.dart';

import 'mascot.dart';
import 'pressable_scale.dart';
import 'shake_on_signal.dart';

enum RuleExampleShape { box, row, column }

/// Tiny fill-in-the-blank puzzle used by the interactive tutorial to make the
/// "no repeats" rule concrete: eight of nine cells in a box, row, or column
/// are already filled with distinct 1-9 values, and the player picks the one
/// number that's missing — the same deduction they'll use on the real board.
class RuleExampleDemo extends StatefulWidget {
  const RuleExampleDemo({
    super.key,
    required this.shape,
    required this.values,
    required this.onSolved,
  });

  final RuleExampleShape shape;

  /// Nine entries: digits 1-9 in some order, with exactly one 0 marking the
  /// cell the player needs to fill in.
  final List<int> values;
  final VoidCallback onSolved;

  @override
  State<RuleExampleDemo> createState() => _RuleExampleDemoState();
}

class _RuleExampleDemoState extends State<RuleExampleDemo> {
  late final List<int> _values = List.of(widget.values);
  late final int _missingIndex = _values.indexOf(0);
  late final int _correctValue = (List.generate(
    9,
    (i) => i + 1,
  )..removeWhere(_values.contains)).single;

  bool _solved = false;
  int _shakeToken = 0;
  Timer? _advanceTimer;

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  void _onDigit(int digit) {
    if (_solved) return;
    if (digit == _correctValue) {
      setState(() {
        _values[_missingIndex] = digit;
        _solved = true;
      });
      _advanceTimer = Timer(const Duration(milliseconds: 1100), () {
        if (mounted) widget.onSolved();
      });
    } else {
      setState(() => _shakeToken++);
    }
  }

  String get _shapeLabel => switch (widget.shape) {
    RuleExampleShape.box => 'box',
    RuleExampleShape.row => 'row',
    RuleExampleShape.column => 'column',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: _buildGrid(colorScheme, theme)),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: _solved
              ? _SolvedNotice(
                  key: const ValueKey('solved'),
                  value: _correctValue,
                  shapeLabel: _shapeLabel,
                  colorScheme: colorScheme,
                  theme: theme,
                )
              : _MiniNumberPad(key: const ValueKey('pad'), onDigit: _onDigit),
        ),
      ],
    );
  }

  Widget _buildGrid(ColorScheme colorScheme, ThemeData theme) {
    switch (widget.shape) {
      case RuleExampleShape.box:
        return SizedBox(
          width: 138,
          height: 180,
          child: GridView.count(
            crossAxisCount: 3,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
            children: List.generate(9, (i) => _cell(i, colorScheme, theme)),
          ),
        );
      case RuleExampleShape.row:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 9; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: SizedBox(
                  width: 32,
                  height: 38,
                  child: _cell(i, colorScheme, theme),
                ),
              ),
          ],
        );
      case RuleExampleShape.column:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 9; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: SizedBox(
                  width: 38,
                  height: 32,
                  child: _cell(i, colorScheme, theme),
                ),
              ),
          ],
        );
    }
  }

  Widget _cell(int index, ColorScheme colorScheme, ThemeData theme) {
    final value = _values[index];
    final isMissing = index == _missingIndex;

    Color bg;
    Color fg;
    if (isMissing && _solved) {
      bg = colorScheme.tertiaryContainer;
      fg = colorScheme.onTertiaryContainer;
    } else if (isMissing) {
      bg = colorScheme.primaryContainer;
      fg = colorScheme.onPrimaryContainer;
    } else {
      bg = colorScheme.surfaceContainerHighest;
      fg = colorScheme.onSurface;
    }

    Widget cell = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: isMissing && !_solved
            ? Border.all(color: colorScheme.primary, width: 1.6)
            : null,
      ),
      alignment: Alignment.center,
      child: value == 0
          ? Icon(
              Icons.question_mark_rounded,
              size: 16,
              color: colorScheme.primary,
            )
          : Text(
              '$value',
              style: theme.textTheme.titleSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w800,
              ),
            ),
    );

    if (isMissing) {
      cell = ShakeOnSignal(signal: _shakeToken, child: cell);
    }
    return cell;
  }
}

class _MiniNumberPad extends StatelessWidget {
  const _MiniNumberPad({super.key, required this.onDigit});

  final void Function(int digit) onDigit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 20,
      runSpacing: 6,
      children: [
        for (var d = 1; d <= 9; d++)
          PressableScale(
            child: SizedBox(
              width: 34,
              height: 34,
              child: FilledButton.tonal(
                onPressed: () => onDigit(d),
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  '$d',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SolvedNotice extends StatelessWidget {
  const _SolvedNotice({
    super.key,
    required this.value,
    required this.shapeLabel,
    required this.colorScheme,
    required this.theme,
  });

  final int value;
  final String shapeLabel;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Mascot(mood: MascotMood.cheer, size: 22),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Right! Every other number was already in that $shapeLabel, '
              'so $value was the only one left.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.onTertiaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
