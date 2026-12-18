import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/sudoku_game_colors.dart';
import '../tokens.dart';

/// Animated Cubby loader: four glossy tiles bouncing in sequence around a
/// soft glow. Repeating motion is disabled in widget tests.
class CubbyLoader extends StatefulWidget {
  const CubbyLoader({super.key, this.size = 72});

  final double size;

  @override
  State<CubbyLoader> createState() => _CubbyLoaderState();
}

class _CubbyLoaderState extends State<CubbyLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (MotionConfig.animationsEnabled) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gameColors = context.gameColors;
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = MotionConfig.animationsEnabled ? _controller.value : 0.5;
            return CustomPaint(
              painter: _CubbyLoaderPainter(
                t: t,
                secondary: scheme.secondary,
                tertiary: scheme.tertiary,
                gold: gameColors.gold,
                pink: gameColors.pink,
                dark: scheme.brightness == Brightness.dark,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CubbyLoaderPainter extends CustomPainter {
  const _CubbyLoaderPainter({
    required this.t,
    required this.secondary,
    required this.tertiary,
    required this.gold,
    required this.pink,
    required this.dark,
  });

  final double t;
  final Color secondary;
  final Color tertiary;
  final Color gold;
  final Color pink;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 72;
    canvas.save();
    canvas.scale(s, s);

    final glowRect = const Rect.fromLTWH(4, 4, 64, 64);
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            gold.withValues(alpha: dark ? 0.22 : 0.18),
            gold.withValues(alpha: 0),
          ],
        ).createShader(glowRect),
    );

    final colors = [secondary, tertiary, gold, pink];
    for (var i = 0; i < 4; i++) {
      final phase = (t + i * 0.22) % 1.0;
      final bounce = math.sin(phase * math.pi) * 5.5;
      final col = i % 2;
      final row = i ~/ 2;
      final left = 15.0 + col * 23.0;
      final top = 15.0 + row * 23.0 - bounce;
      final rect = Rect.fromLTWH(left, top, 19, 19);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colors[i], Colors.white, 0.4)!,
              Color.lerp(colors[i], Colors.black, 0.12)!,
            ],
          ).createShader(rect),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left + 3, top + 3, 8, 2.6),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.42),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CubbyLoaderPainter oldDelegate) {
    return oldDelegate.t != t ||
        oldDelegate.secondary != secondary ||
        oldDelegate.tertiary != tertiary ||
        oldDelegate.gold != gold ||
        oldDelegate.pink != pink ||
        oldDelegate.dark != dark;
  }
}

/// Standard loading state used while local history/statistics load.
class PremiumLoadingView extends StatelessWidget {
  const PremiumLoadingView({
    super.key,
    this.label = 'Loading your progress…',
    this.compact = false,
  });

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CubbyLoader(size: compact ? 52 : 76),
            const SizedBox(height: AppSpacing.lg),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
