import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../tokens.dart';

/// Animated aurora + glow background rendered with a Flutter runtime shader
/// (`shaders/aurora.frag`). Falls back to a hand-painted gradient if the
/// shader cannot be loaded (for example on an unsupported host).
///
/// Performance notes:
/// - The shader layer and the floating-shape layer are separate
///   [RepaintBoundary]s; pointer parallax never repaints the full-screen
///   shader.
/// - Time updates are throttled to ~15 fps because the aurora drifts slowly;
///   repainting a full-screen fragment shader at display refresh rate is
///   unnecessarily expensive on mobile GPUs.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({
    super.key,
    this.child,
    this.intensity = 1.0,
    this.interactive = true,
    this.showFloatingShapes = true,
  });

  final Widget? child;
  final double intensity;
  final bool interactive;
  final bool showFloatingShapes;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  static const _frameInterval = Duration(milliseconds: 66);

  static Future<ui.FragmentProgram?>? _programFuture;

  Ticker? _ticker;
  Duration? _lastFrame;
  final Stopwatch _pointerClock = Stopwatch()..start();
  int _lastPointerUpdateMs = -1000;

  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  final ValueNotifier<Offset> _pointer = ValueNotifier<Offset>(Offset.zero);
  ui.FragmentProgram? _program;

  static Future<ui.FragmentProgram?> _loadProgram() {
    return _programFuture ??= ui.FragmentProgram.fromAsset(
      'shaders/aurora.frag',
    ).then<ui.FragmentProgram?>((p) => p).catchError((Object _) => null);
  }

  @override
  void initState() {
    super.initState();
    if (MotionConfig.animationsEnabled) {
      _ticker = createTicker(_onTick)..start();
    }
    _loadProgram().then((program) {
      if (!mounted) return;
      setState(() => _program = program);
    });
  }

  void _onTick(Duration elapsed) {
    final last = _lastFrame;
    if (last != null && elapsed - last < _frameInterval) return;
    _lastFrame = elapsed;
    _time.value = elapsed.inMicroseconds / 1000000.0;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _pointerClock.stop();
    _time.dispose();
    _pointer.dispose();
    super.dispose();
  }

  void _onPointer(Offset local, Size size) {
    if (!widget.interactive || size.isEmpty) return;
    final now = _pointerClock.elapsedMilliseconds;
    if (now - _lastPointerUpdateMs < 50) return;
    _lastPointerUpdateMs = now;
    final dx = (local.dx / size.width - 0.5).clamp(-1.0, 1.0);
    final dy = (local.dy / size.height - 0.5).clamp(-1.0, 1.0);
    final next = Offset(dx, dy);
    if (_pointer.value != next) _pointer.value = next;
  }

  void _clearPointer() {
    if (_pointer.value != Offset.zero) _pointer.value = Offset.zero;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final orbitColors = dark
        ? const [Color(0xFF7C5CFF), Color(0xFFFF4D82), Color(0xFF3FE0BE)]
        : const [Color(0xFFFF8A5B), Color(0xFFFF5C9A), Color(0xFF6C5CE7)];

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerMove: (e) => _onPointer(e.localPosition, size),
          onPointerDown: (e) => _onPointer(e.localPosition, size),
          onPointerUp: (_) => _clearPointer(),
          onPointerCancel: (_) => _clearPointer(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: ValueListenableBuilder<double>(
                  valueListenable: _time,
                  builder: (context, time, _) {
                    return CustomPaint(
                      painter: _AuroraBasePainter(
                        program: _program,
                        time: time,
                        dark: dark,
                        intensity: widget.intensity,
                        colors: orbitColors,
                      ),
                    );
                  },
                ),
              ),
              if (widget.showFloatingShapes)
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_time, _pointer]),
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _AuroraShapesPainter(
                          time: _time.value,
                          dark: dark,
                          intensity: widget.intensity,
                          colors: orbitColors,
                          pointer: _pointer.value,
                        ),
                      );
                    },
                  ),
                ),
              if (widget.child != null) widget.child!,
            ],
          ),
        );
      },
    );
  }
}

class _AuroraBasePainter extends CustomPainter {
  const _AuroraBasePainter({
    required this.program,
    required this.time,
    required this.dark,
    required this.intensity,
    required this.colors,
  });

  final ui.FragmentProgram? program;
  final double time;
  final bool dark;
  final double intensity;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final program = this.program;
    if (program != null) {
      try {
        final shader = program.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        shader.setFloat(2, time);
        shader.setFloat(3, dark ? 1.0 : 0.0);
        shader.setFloat(4, intensity);
        _setColor(shader, 5, colors[0]);
        _setColor(shader, 9, colors[1]);
        _setColor(shader, 13, colors[2]);
        canvas.drawRect(rect, Paint()..shader = shader);
        return;
      } catch (_) {
        // Fall through to the painted gradient below.
      }
    }
    final base = dark
        ? const [Color(0xFF141026), Color(0xFF1F1638), Color(0xFF2A1A4A)]
        : const [Color(0xFFFFF6EC), Color(0xFFFFEDE4), Color(0xFFF3ECFF)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: base,
        ).createShader(rect),
    );
  }

  void _setColor(ui.FragmentShader shader, int start, Color color) {
    shader.setFloat(start, color.r);
    shader.setFloat(start + 1, color.g);
    shader.setFloat(start + 2, color.b);
    shader.setFloat(start + 3, 1.0);
  }

  @override
  bool shouldRepaint(covariant _AuroraBasePainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.dark != dark ||
        oldDelegate.intensity != intensity ||
        oldDelegate.program != program ||
        oldDelegate.colors[0] != colors[0] ||
        oldDelegate.colors[1] != colors[1] ||
        oldDelegate.colors[2] != colors[2];
  }
}

class _AuroraShapesPainter extends CustomPainter {
  const _AuroraShapesPainter({
    required this.time,
    required this.dark,
    required this.intensity,
    required this.colors,
    required this.pointer,
  });

  final double time;
  final bool dark;
  final double intensity;
  final List<Color> colors;
  final Offset pointer;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final px = pointer.dx * 18;
    final py = pointer.dy * 18;
    final strength = intensity.clamp(0.0, 1.4);

    // Soft radial glows. Radial gradients are cheaper than MaskFilter blur
    // and still give the aurora a luminous, layered feel.
    final orbs = <_Orb>[
      _Orb(0.14, 0.18, 0.52, 0.055, 0.7, colors[0]),
      _Orb(0.88, 0.12, 0.46, 0.048, -0.5, colors[1]),
      _Orb(0.76, 0.84, 0.55, 0.042, 0.9, colors[2]),
    ];
    for (var i = 0; i < orbs.length; i++) {
      final o = orbs[i];
      final phase = time * o.speed + i * 1.7;
      final cx = w * o.x + math.sin(phase) * 26 + px * (0.5 + i * 0.15);
      final cy = h * o.y + math.cos(phase * 0.8) * 22 + py * (0.5 + i * 0.15);
      final radius = size.shortestSide * o.radius;
      final alpha = (o.alpha * strength * (dark ? 1.35 : 1.0)).clamp(0.0, 0.6);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            o.color.withValues(alpha: alpha),
            o.color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: radius));
      canvas.drawCircle(Offset(cx, cy), radius, paint);
    }

    // Sparse geometric floating tiles for depth.
    final tilePaint = Paint()..style = PaintingStyle.stroke;
    final baseOpacity = dark ? 0.14 : 0.18;
    for (var i = 0; i < 5; i++) {
      final seed = i * 2.31;
      final x =
          (0.08 + 0.84 * ((math.sin(seed) + 1) / 2)) * w +
          math.cos(time * 0.18 + seed) * 14 +
          px * (0.8 + i * 0.12);
      final y =
          (0.05 + 0.9 * ((math.cos(seed * 1.3) + 1) / 2)) * h +
          math.sin(time * 0.22 + seed) * 18 +
          py * (0.8 + i * 0.12);
      final tileSize = 18.0 + (i % 3) * 10.0;
      final angle = time * 0.14 * (i.isEven ? 1 : -1) + seed;
      final color = colors[i % colors.length].withValues(
        alpha: baseOpacity * strength,
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: tileSize, height: tileSize),
        const Radius.circular(6),
      );
      tilePaint
        ..color = color
        ..strokeWidth = 1.4;
      canvas.drawRRect(rrect, tilePaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraShapesPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.dark != dark ||
        oldDelegate.intensity != intensity ||
        oldDelegate.pointer != pointer ||
        oldDelegate.colors[0] != colors[0] ||
        oldDelegate.colors[1] != colors[1] ||
        oldDelegate.colors[2] != colors[2];
  }
}

class _Orb {
  const _Orb(this.x, this.y, this.radius, this.alpha, this.speed, this.color);

  final double x;
  final double y;
  final double radius;
  final double alpha;
  final double speed;
  final Color color;
}
