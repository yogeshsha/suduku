import 'package:flutter/material.dart';

/// Full-screen coach-mark layer used by the interactive game tutorial.
///
/// Dims everything except an optional rounded-rect [holeRect]. Taps outside
/// the hole are absorbed (so the player can't wander off-script); taps inside
/// the hole fall straight through to the real widget underneath, because the
/// scrim literally has no hit-testable geometry there — the interaction the
/// tutorial teaches is a real tap on the real control, not a simulated one.
///
/// When [holeRect] is null the whole screen is dimmed and the card is
/// centered, used for the welcome/finish steps that don't point at anything.
class SpotlightOverlay extends StatelessWidget {
  const SpotlightOverlay({
    super.key,
    required this.holeRect,
    required this.title,
    required this.body,
    required this.stepIndex,
    required this.stepCount,
    this.holeRadius = 16,
    this.waitingLabel,
    this.primaryLabel,
    this.onPrimary,
    this.onSkip,
    this.extra,
  });

  final Rect? holeRect;
  final double holeRadius;
  final String title;
  final String body;
  final int stepIndex;
  final int stepCount;

  /// Shown instead of a button while a real gameplay action is required to
  /// advance (e.g. "Tap the highlighted cell").
  final String? waitingLabel;

  /// When set, an advance button is shown alongside [onPrimary].
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSkip;

  /// Extra content (e.g. a mini rule demo) rendered between the body text and
  /// the advance control.
  final Widget? extra;

  static const _scrimColor = Color(0xCC0E1116);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final size = MediaQuery.sizeOf(context);

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(holeRect),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                return CustomPaint(
                  painter: _ScrimPainter(
                    hole: holeRect,
                    radius: holeRadius,
                    color: _scrimColor,
                    ringColor: colorScheme.primary,
                    ringT: t,
                  ),
                );
              },
            ),
          ),
        ),
        Positioned.fill(
          child: ClipPath(
            clipper: _ScrimClipper(hole: holeRect, radius: holeRadius),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: const SizedBox.expand(),
            ),
          ),
        ),
        _CardPlacement(
          holeRect: holeRect,
          screenSize: size,
          child: _TutorialCard(
            title: title,
            body: body,
            stepIndex: stepIndex,
            stepCount: stepCount,
            waitingLabel: waitingLabel,
            primaryLabel: primaryLabel,
            onPrimary: onPrimary,
            onSkip: onSkip,
            extra: extra,
          ),
        ),
      ],
    );
  }
}

Path _outsideHolePath(Size size, Rect? hole, double radius) {
  final full = Path()..addRect(Offset.zero & size);
  if (hole == null) return full;
  final holePath = Path()
    ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(radius)));
  return Path.combine(PathOperation.difference, full, holePath);
}

class _ScrimPainter extends CustomPainter {
  const _ScrimPainter({
    required this.hole,
    required this.radius,
    required this.color,
    required this.ringColor,
    required this.ringT,
  });

  final Rect? hole;
  final double radius;
  final Color color;
  final Color ringColor;
  final double ringT;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _outsideHolePath(size, hole, radius),
      Paint()..color = color,
    );
    final h = hole;
    if (h != null) {
      final rrect = RRect.fromRectAndRadius(
        h.inflate(2),
        Radius.circular(radius + 2),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = ringColor.withValues(alpha: 0.6 + 0.4 * ringT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScrimPainter oldDelegate) {
    return oldDelegate.hole != hole ||
        oldDelegate.radius != radius ||
        oldDelegate.color != color ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.ringT != ringT;
  }
}

class _ScrimClipper extends CustomClipper<Path> {
  const _ScrimClipper({required this.hole, required this.radius});

  final Rect? hole;
  final double radius;

  @override
  Path getClip(Size size) => _outsideHolePath(size, hole, radius);

  @override
  bool shouldReclip(covariant _ScrimClipper oldClipper) {
    return oldClipper.hole != hole || oldClipper.radius != radius;
  }
}

/// Places the tutorial card centered when there's no hole, otherwise in
/// whichever of the space above/below the hole is roomier.
class _CardPlacement extends StatelessWidget {
  const _CardPlacement({
    required this.holeRect,
    required this.screenSize,
    required this.child,
  });

  final Rect? holeRect;
  final Size screenSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hole = holeRect;
    if (hole == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: child,
        ),
      );
    }

    final spaceBelow = screenSize.height - hole.bottom;
    final spaceAbove = hole.top;
    final placeBelow = spaceBelow >= spaceAbove;

    return Positioned(
      left: 20,
      right: 20,
      top: placeBelow ? hole.bottom + 16 : null,
      bottom: placeBelow ? null : (screenSize.height - hole.top) + 16,
      child: child,
    );
  }
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.title,
    required this.body,
    required this.stepIndex,
    required this.stepCount,
    required this.waitingLabel,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onSkip,
    this.extra,
  });

  final String title;
  final String body;
  final int stepIndex;
  final int stepCount;
  final String? waitingLabel;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSkip;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment.center,
        child: child,
      ),
      child: Material(
        color: colorScheme.surface,
        elevation: 8,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.4),
        surfaceTintColor: colorScheme.surfaceTint,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(stepCount, (i) {
                        final active = i == stepIndex;
                        return Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: active ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: active
                                  ? colorScheme.primary
                                  : colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  if (onSkip != null)
                    TextButton(
                      onPressed: onSkip,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Skip'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              if (extra != null) ...[const SizedBox(height: 12), extra!],
              if (waitingLabel != null || primaryLabel != null)
                const SizedBox(height: 12),
              if (waitingLabel != null)
                Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        waitingLabel!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                )
              else if (primaryLabel != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: onPrimary,
                    child: Text(primaryLabel!),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
