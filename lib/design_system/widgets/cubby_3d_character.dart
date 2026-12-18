import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/sudoku_game_colors.dart';
import '../tokens.dart';

enum Cubby3DMood { idle, cheer, oops, thinking }

/// Cubby as a shaded, extruded 3D character. The cube has top/side faces,
/// glossy highlights, a grounded shadow and an expressive face; it gently
/// floats, tilts toward touch and bounces when tapped.
class Cubby3DCharacter extends StatefulWidget {
  const Cubby3DCharacter({
    super.key,
    this.size = 120,
    this.mood = Cubby3DMood.idle,
    this.interactive = true,
    this.floating = true,
    this.onTap,
  });

  final double size;
  final Cubby3DMood mood;
  final bool interactive;
  final bool floating;
  final VoidCallback? onTap;

  @override
  State<Cubby3DCharacter> createState() => _Cubby3DCharacterState();
}

class _Cubby3DCharacterState extends State<Cubby3DCharacter>
    with TickerProviderStateMixin {
  late final AnimationController _float;
  late final AnimationController _bounce;
  Offset _tilt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    if (widget.floating && MotionConfig.animationsEnabled) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant Cubby3DCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.floating && MotionConfig.animationsEnabled) {
      if (!_float.isAnimating) _float.repeat(reverse: true);
    } else if (_float.isAnimating) {
      _float.stop();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    _bounce.dispose();
    super.dispose();
  }

  void _bounceOnce() {
    widget.onTap?.call();
    if (!MotionConfig.animationsEnabled) return;
    _bounce.forward(from: 0);
  }

  void _setTilt(Offset local, Size size) {
    if (!widget.interactive || size.isEmpty) return;
    final dx = (local.dx / size.width - 0.5).clamp(-0.5, 0.5) * 2;
    final dy = (local.dy / size.height - 0.5).clamp(-0.5, 0.5) * 2;
    setState(() => _tilt = Offset(dx * 0.22, -dy * 0.18));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gameColors = context.gameColors;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final character = AnimatedBuilder(
            animation: Listenable.merge([_float, _bounce]),
            builder: (context, _) {
              final floatValue = MotionConfig.animationsEnabled
                  ? math.sin(_float.value * math.pi)
                  : 0.0;
              final bounceValue = MotionConfig.animationsEnabled
                  ? _bounce.value
                  : 0.0;
              final bounceScale = 1 + math.sin(bounceValue * math.pi) * 0.09;
              final bounceLift = math.sin(bounceValue * math.pi) * -10.0;
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, 0.0018)
                ..rotateX(_tilt.dy)
                ..rotateY(_tilt.dx);
              return Transform.translate(
                offset: Offset(0, -3.5 * floatValue + bounceLift),
                child: Transform.scale(
                  scale: bounceScale,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: matrix,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: size,
                        painter: _Cubby3DPainter(
                          mood: widget.mood,
                          secondary: scheme.secondary,
                          tertiary: scheme.tertiary,
                          gold: gameColors.gold,
                          pink: gameColors.pink,
                          ink: scheme.onSurface,
                          dark: dark,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );

          final interactiveChild = widget.interactive
              ? Listener(
                  behavior: HitTestBehavior.deferToChild,
                  onPointerDown: (e) => _setTilt(e.localPosition, size),
                  onPointerMove: (e) {
                    if (e.buttons != 0) _setTilt(e.localPosition, size);
                  },
                  onPointerUp: (_) => setState(() => _tilt = Offset.zero),
                  onPointerCancel: (_) => setState(() => _tilt = Offset.zero),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _bounceOnce,
                    child: character,
                  ),
                )
              : character;

          return Semantics(
            label: 'Cubby the Sudoku mascot',
            button: widget.interactive,
            child: interactiveChild,
          );
        },
      ),
    );
  }
}

class _Cubby3DPainter extends CustomPainter {
  const _Cubby3DPainter({
    required this.mood,
    required this.secondary,
    required this.tertiary,
    required this.gold,
    required this.pink,
    required this.ink,
    required this.dark,
  });

  final Cubby3DMood mood;
  final Color secondary;
  final Color tertiary;
  final Color gold;
  final Color pink;
  final Color ink;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 120;
    canvas.save();
    canvas.scale(s, s);

    // Ground shadow.
    final shadowRect = Rect.fromCenter(
      center: const Offset(60, 114),
      width: 74,
      height: 12,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: dark ? 0.42 : 0.22),
            Colors.black.withValues(alpha: 0.0),
          ],
        ).createShader(shadowRect),
    );

    // Extruded shell: top and right faces.
    const frontLeft = 16.0;
    const frontTop = 24.0;
    const frontSize = 82.0;
    const depth = 11.0;
    const radius = 18.0;

    final topPath = Path()
      ..moveTo(frontLeft + radius, frontTop)
      ..lineTo(frontLeft + radius + depth, frontTop - depth)
      ..lineTo(frontLeft + frontSize + depth, frontTop - depth)
      ..lineTo(frontLeft + frontSize, frontTop)
      ..close();
    canvas.drawPath(
      topPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.32 : 0.78),
            secondary.withValues(alpha: dark ? 0.55 : 0.45),
          ],
        ).createShader(const Rect.fromLTWH(16, 10, 100, 24)),
    );

    final rightPath = Path()
      ..moveTo(frontLeft + frontSize, frontTop)
      ..lineTo(frontLeft + frontSize + depth, frontTop - depth)
      ..lineTo(frontLeft + frontSize + depth, frontTop + frontSize - depth)
      ..lineTo(frontLeft + frontSize, frontTop + frontSize)
      ..close();
    canvas.drawPath(
      rightPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            secondary.withValues(alpha: 0.9),
            Colors.black.withValues(alpha: dark ? 0.55 : 0.35),
          ],
        ).createShader(const Rect.fromLTWH(90, 12, 24, 100)),
    );

    // Front shell.
    final frontRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(frontLeft, frontTop, frontSize, frontSize),
      const Radius.circular(radius),
    );
    canvas.drawRRect(
      frontRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(secondary, Colors.white, dark ? 0.22 : 0.48)!,
            Color.lerp(tertiary, Colors.black, 0.12)!,
          ],
        ).createShader(frontRect.outerRect),
    );

    // 2×2 quadrant tiles.
    final inset = 8.0;
    const gap = 4.0;
    final cell = (frontSize - inset * 2 - gap) / 2;
    final tiles = <(double, double, Color)>[
      (frontLeft + inset, frontTop + inset, secondary),
      (frontLeft + inset + cell + gap, frontTop + inset, tertiary),
      (frontLeft + inset, frontTop + inset + cell + gap, gold),
      (frontLeft + inset + cell + gap, frontTop + inset + cell + gap, pink),
    ];
    for (final (left, top, color) in tiles) {
      final tileRect = Rect.fromLTWH(left, top, cell, cell);
      final rrect = RRect.fromRectAndRadius(tileRect, const Radius.circular(9));
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(color, Colors.white, dark ? 0.26 : 0.42)!,
              Color.lerp(color, Colors.black, 0.16)!,
            ],
          ).createShader(tileRect),
      );
      // Glossy top-left highlight.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left + 3, top + 3, cell * 0.55, 4),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.34),
      );
    }

    // Glassy specular sweep across the front.
    final glossRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(frontLeft + 4, frontTop + 2, frontSize - 8, 26),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      glossRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.26),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(glossRect.outerRect),
    );

    _paintFace(canvas);
    canvas.restore();
  }

  void _paintFace(Canvas canvas) {
    const leftEye = Offset(43, 57);
    const rightEye = Offset(74, 57);
    final facePaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = ink;
    final white = Paint()..color = Colors.white;

    switch (mood) {
      case Cubby3DMood.idle:
        canvas.drawCircle(leftEye, 6.4, white);
        canvas.drawCircle(rightEye, 6.4, white);
        canvas.drawCircle(leftEye, 2.7, fill);
        canvas.drawCircle(rightEye, 2.7, fill);
        _smile(
          canvas,
          facePaint,
          const Offset(50, 76),
          const Offset(60, 88),
          const Offset(70, 76),
        );
      case Cubby3DMood.cheer:
        _arcUp(canvas, facePaint, leftEye);
        _arcUp(canvas, facePaint, rightEye);
        _smile(
          canvas,
          facePaint,
          const Offset(46, 74),
          const Offset(60, 94),
          const Offset(74, 74),
        );
        final sparkle = Paint()
          ..color = gold
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(8, 22), const Offset(14, 28), sparkle);
        canvas.drawLine(const Offset(112, 20), const Offset(106, 26), sparkle);
        canvas.drawLine(const Offset(10, 98), const Offset(15, 92), sparkle);
      case Cubby3DMood.oops:
        canvas.drawOval(
          Rect.fromCenter(center: leftEye, width: 8, height: 12),
          fill,
        );
        canvas.drawOval(
          Rect.fromCenter(center: rightEye, width: 8, height: 12),
          fill,
        );
        canvas.drawLine(const Offset(33, 44), const Offset(49, 48), facePaint);
        canvas.drawLine(const Offset(84, 44), const Offset(68, 48), facePaint);
        _smile(
          canvas,
          facePaint,
          const Offset(53, 80),
          const Offset(60, 76),
          const Offset(67, 80),
        );
        canvas.drawCircle(
          const Offset(97, 31),
          4,
          Paint()..color = tertiary.withValues(alpha: 0.8),
        );
      case Cubby3DMood.thinking:
        canvas.drawCircle(leftEye, 6.4, white);
        canvas.drawCircle(leftEye, 2.7, fill);
        canvas.drawLine(const Offset(68, 57), const Offset(81, 57), facePaint);
        canvas.drawLine(const Offset(52, 78), const Offset(68, 78), facePaint);
        final dot = Paint()..color = secondary;
        canvas.drawCircle(const Offset(99, 24), 3.2, dot);
        canvas.drawCircle(const Offset(106, 17), 2.2, dot);
    }
  }

  void _smile(
    Canvas canvas,
    Paint paint,
    Offset start,
    Offset control,
    Offset end,
  ) {
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    canvas.drawPath(path, paint);
  }

  void _arcUp(Canvas canvas, Paint paint, Offset center) {
    final path = Path()
      ..moveTo(center.dx - 6, center.dy + 2)
      ..quadraticBezierTo(
        center.dx,
        center.dy - 8,
        center.dx + 6,
        center.dy + 2,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _Cubby3DPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.secondary != secondary ||
        oldDelegate.tertiary != tertiary ||
        oldDelegate.gold != gold ||
        oldDelegate.pink != pink ||
        oldDelegate.ink != ink ||
        oldDelegate.dark != dark;
  }
}
