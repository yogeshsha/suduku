import 'package:flutter/material.dart';

import '../../../../theme/sudoku_game_colors.dart';
import 'pressable_scale.dart';

/// Digit keys for the current grid size, plus erase and hint.
/// [digitsFullyPlaced] digits celebrate once, then collapse into empty
/// layout slots so the pad keeps its shape.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.maxDigit,
    required this.onDigit,
    required this.onErase,
    required this.onHint,
    this.enabled = true,
    this.hintEnabled = true,
    this.activeDigit,
    this.digitsFullyPlaced = const <int>{},
    this.hintButtonKey,
    this.notesMode = false,
  });

  final int maxDigit;
  final void Function(int digit) onDigit;
  final VoidCallback onErase;
  final VoidCallback onHint;
  final bool enabled;
  final bool hintEnabled;
  final int? activeDigit;
  final Set<int> digitsFullyPlaced;
  final bool notesMode;

  /// Lets callers (e.g. the interactive tutorial) locate this button on
  /// screen to spotlight it.
  final Key? hintButtonKey;

  static const double _slotHeight = 56;

  static List<List<int>> _digitRows(int max) {
    if (max == 6) {
      return [
        [1, 2, 3],
        [4, 5, 6],
      ];
    }
    if (max <= 4) {
      return [List.generate(max, (i) => i + 1)];
    }
    if (max == 9) {
      return [
        [1, 2, 3, 4, 5],
        [6, 7, 8, 9],
      ];
    }
    if (max == 12) {
      return [
        [1, 2, 3, 4, 5, 6],
        [7, 8, 9, 10, 11, 12],
      ];
    }
    final perRow = max <= 12 ? 6 : 5;
    final rows = <List<int>>[];
    var n = 1;
    while (n <= max) {
      final chunk = <int>[];
      for (var i = 0; i < perRow && n <= max; i++) {
        chunk.add(n);
        n++;
      }
      rows.add(chunk);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final rows = _digitRows(maxDigit);
    final fontSize = maxDigit <= 9
        ? 18.0
        : maxDigit <= 12
        ? 14.0
        : 12.0;

    return Material(
      color: colorScheme.surfaceContainerLow.withValues(alpha: 0.9),
      elevation: 0,
      surfaceTintColor: colorScheme.surfaceTint.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                notesMode
                    ? 'Pencil marks (1–$maxDigit) · tap again to erase a mark'
                    : 'Numbers (1–$maxDigit)',
                key: ValueKey(notesMode),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: notesMode
                      ? colorScheme.tertiary
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 10),
            for (final row in rows)
              Row(
                children: [
                  for (final n in row)
                    Expanded(
                      child: _DigitKey(
                        digit: n,
                        hidden: digitsFullyPlaced.contains(n),
                        isActive: activeDigit == n,
                        enabled: enabled,
                        fontSize: fontSize,
                        notesMode: notesMode,
                        onDigit: onDigit,
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: PressableScale(
                      child: OutlinedButton.icon(
                        onPressed: enabled ? onErase : null,
                        icon: const Icon(Icons.backspace_outlined, size: 20),
                        label: const Text('Erase'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: enabled && !hintEnabled
                        ? _HintUnavailableNotice(height: 46)
                        : PressableScale(
                            child: FilledButton.icon(
                              key: hintButtonKey,
                              onPressed: enabled ? onHint : null,
                              icon: const Icon(
                                Icons.auto_fix_high_rounded,
                                size: 20,
                              ),
                              label: const Text('Cubby hint'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                backgroundColor: context.gameColors.gold,
                                foregroundColor: context.gameColors.onGold,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown in place of the hint button when no hintable cell is selected.
class _HintUnavailableNotice extends StatelessWidget {
  const _HintUnavailableNotice({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        'Tap a box to reveal the number',
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A single digit button.
///
/// When its digit becomes fully placed it plays a quick celebratory swell and
/// collapses off the pad; if a new game brings the digit back, it pops in.
class _DigitKey extends StatefulWidget {
  const _DigitKey({
    required this.digit,
    required this.hidden,
    required this.isActive,
    required this.enabled,
    required this.fontSize,
    required this.onDigit,
    this.notesMode = false,
  });

  final int digit;
  final bool hidden;
  final bool isActive;
  final bool enabled;
  final double fontSize;
  final bool notesMode;
  final void Function(int digit) onDigit;

  @override
  State<_DigitKey> createState() => _DigitKeyState();
}

class _DigitKeyState extends State<_DigitKey>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 430),
  );

  @override
  void didUpdateWidget(covariant _DigitKey oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hidden == oldWidget.hidden) return;
    if (widget.hidden) {
      // Start just past zero so the collapse renders from the first frame
      // instead of flashing an empty slot for one build.
      _hide.forward(from: 0.001);
    } else {
      _hide.reverse();
    }
  }

  @override
  void dispose() {
    _hide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hidden && !_hide.isAnimating && _hide.value <= 0.001) {
      return const SizedBox(height: NumberPad._slotHeight);
    }

    return Padding(
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: NumberPad._slotHeight,
        child: IgnorePointer(
          ignoring: widget.hidden,
          child: AnimatedScale(
            scale: widget.isActive ? 1.06 : 1.0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            child: AnimatedBuilder(
              animation: _hide,
              builder: (context, child) {
                final t = _hide.value;
                var scale = 1.0;
                var opacity = 1.0;
                if (t > 0) {
                  if (t < 0.38) {
                    // Celebratory swell before collapsing.
                    scale = 1 + 0.24 * Curves.easeOutBack.transform(t / 0.38);
                  } else {
                    final u = Curves.easeIn.transform((t - 0.38) / 0.62);
                    scale = (1.24 * (1 - u)).clamp(0.0, 1.24);
                    opacity = 1 - u;
                  }
                }
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: PressableScale(child: _buildButton(context)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final digitText = Text(
      '${widget.digit}',
      style: TextStyle(fontSize: widget.fontSize, fontWeight: FontWeight.w700),
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: widget.isActive
          ? FilledButton(
              key: const ValueKey('active'),
              onPressed: widget.enabled
                  ? () => widget.onDigit(widget.digit)
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 48),
                padding: EdgeInsets.zero,
                elevation: 1,
                shadowColor: colorScheme.shadow.withValues(alpha: 0.12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: digitText,
            )
          : FilledButton.tonal(
              key: const ValueKey('tonal'),
              onPressed: widget.enabled
                  ? () => widget.onDigit(widget.digit)
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 48),
                padding: EdgeInsets.zero,
                backgroundColor: widget.notesMode
                    ? colorScheme.tertiaryContainer.withValues(alpha: 0.7)
                    : null,
                foregroundColor: widget.notesMode
                    ? colorScheme.onTertiaryContainer
                    : colorScheme.onSecondaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: digitText,
            ),
    );
  }
}
