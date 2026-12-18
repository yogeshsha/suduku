import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_3d_controller/flutter_3d_controller.dart';

import '../../theme/sudoku_game_colors.dart';
import '../tokens.dart';

/// Inline 3D tile showcase used on the profile screen.
///
/// The inline view is a lightweight, touch-tiltable custom-painted isometric
/// tile so scrolling the profile stays smooth. The live `flutter_3d_controller`
/// WebGL model viewer is intentionally opened on demand from the "3D viewer"
/// button in a dedicated full-screen page — mounting a WebView platform view
/// inline in a scroll view costs several skipped frames per interaction on
/// mid-range devices.
class Cubby3DModel extends StatelessWidget {
  const Cubby3DModel({
    super.key,
    this.modelAsset = 'assets/models/cubby_tile.glb',
    this.height = 190,
    this.rotationSpeed = 14,
  });

  final String modelAsset;
  final double height;
  final int rotationSpeed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.2, -0.3),
              radius: 1.05,
              colors: dark
                  ? const [Color(0xFF32245C), Color(0xFF17112C)]
                  : const [Color(0xFFFFF0E4), Color(0xFFF2E9FF)],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _CubbyTileInteractive(height: height),
              Positioned(
                right: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: _OpenViewerButton(
                  onTap: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => Cubby3DViewerPage(
                          modelAsset: modelAsset,
                          rotationSpeed: rotationSpeed,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenViewerButton extends StatelessWidget {
  const _OpenViewerButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: 0.78),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.view_in_ar_rounded, size: 16, color: scheme.primary),
              const SizedBox(width: 5),
              Text(
                '3D viewer',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen native model viewer powered by `flutter_3d_controller`.
///
/// Only opened on explicit user action. Falls back to the painted interactive
/// tile when the native viewer is unavailable or reports an error.
class Cubby3DViewerPage extends StatefulWidget {
  const Cubby3DViewerPage({
    super.key,
    this.modelAsset = 'assets/models/cubby_tile.glb',
    this.rotationSpeed = 14,
  });

  final String modelAsset;
  final int rotationSpeed;

  @override
  State<Cubby3DViewerPage> createState() => _Cubby3DViewerPageState();
}

class _Cubby3DViewerPageState extends State<Cubby3DViewerPage> {
  Flutter3DController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (MotionConfig.supportsNative3D) {
      _controller = Flutter3DController();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final nativeAvailable = controller != null && !_failed;
    return Scaffold(
      backgroundColor: const Color(0xFF140F26),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Cubby Tile 3D',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 520,
                      maxHeight: 520,
                    ),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: nativeAvailable
                          ? Flutter3DViewer(
                              src: widget.modelAsset,
                              controller: controller,
                              progressBarColor: Colors.transparent,
                              activeGestureInterceptor: true,
                              enableTouch: true,
                              onLoad: (_) {
                                controller.startRotation(
                                  rotationSpeed: widget.rotationSpeed,
                                );
                              },
                              onError: (_) {
                                if (mounted) {
                                  setState(() => _failed = true);
                                }
                              },
                            )
                          : const _CubbyTileInteractive(height: 320),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Text(
                nativeAvailable
                    ? 'Drag to orbit • flutter_3d_controller'
                    : 'Drag the tile to tilt it',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight touch-tiltable isometric tile. No continuous animation runs
/// until the user drags it, so it costs nothing while scrolling or idle.
class _CubbyTileInteractive extends StatefulWidget {
  const _CubbyTileInteractive({required this.height});

  final double height;

  @override
  State<_CubbyTileInteractive> createState() => _CubbyTileInteractiveState();
}

class _CubbyTileInteractiveState extends State<_CubbyTileInteractive> {
  Offset _targetTilt = Offset.zero;
  bool _dragging = false;

  void _onPointer(Offset local, Size size) {
    if (size.isEmpty) return;
    final dx = ((local.dx / size.width - 0.5) * 2).clamp(-1.0, 1.0);
    final dy = ((local.dy / size.height - 0.5) * 2).clamp(-1.0, 1.0);
    setState(() => _targetTilt = Offset(dx, dy));
  }

  void _release() {
    if (!_dragging && _targetTilt == Offset.zero) return;
    _dragging = false;
    if (_targetTilt != Offset.zero) {
      setState(() => _targetTilt = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gameColors = context.gameColors;
    final painter = _CubbyTilePainter(
      secondary: scheme.secondary,
      tertiary: scheme.tertiary,
      gold: gameColors.gold,
      pink: gameColors.pink,
      dark: scheme.brightness == Brightness.dark,
    );

    return RepaintBoundary(
      child: Center(
        child: SizedBox(
          height: widget.height,
          width: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  _dragging = true;
                  _onPointer(e.localPosition, size);
                },
                onPointerMove: (e) {
                  if (_dragging) _onPointer(e.localPosition, size);
                },
                onPointerUp: (_) => _release(),
                onPointerCancel: (_) => _release(),
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(begin: Offset.zero, end: _targetTilt),
                  duration: _dragging
                      ? const Duration(milliseconds: 70)
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (context, tilt, child) {
                    final matrix = Matrix4.identity()
                      ..setEntry(3, 2, 0.0016)
                      ..rotateX(-0.45 + tilt.dy * 0.55)
                      ..rotateY(0.62 + tilt.dx * 1.0)
                      ..rotateZ(0.06);
                    return Transform(
                      alignment: Alignment.center,
                      transform: matrix,
                      child: child,
                    );
                  },
                  child: CustomPaint(painter: painter),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CubbyTilePainter extends CustomPainter {
  const _CubbyTilePainter({
    required this.secondary,
    required this.tertiary,
    required this.gold,
    required this.pink,
    required this.dark,
  });

  final Color secondary;
  final Color tertiary;
  final Color gold;
  final Color pink;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 120;
    canvas.save();
    canvas.scale(s, s);

    // Ground shadow.
    final shadow = Rect.fromCenter(
      center: const Offset(60, 104),
      width: 86,
      height: 22,
    );
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: dark ? 0.42 : 0.20),
            Colors.black.withValues(alpha: 0),
          ],
        ).createShader(shadow),
    );

    // Isometric cube faces.
    const center = Offset(60, 60);
    const top = Offset(60, 22);
    const upperRight = Offset(94, 42);
    const lowerRight = Offset(94, 80);
    const bottom = Offset(60, 100);
    const lowerLeft = Offset(26, 80);
    const upperLeft = Offset(26, 42);

    Path face(List<Offset> pts) => Path()..addPolygon(pts, true);

    final topFace = face([top, upperRight, center, upperLeft]);
    final leftFace = face([upperLeft, center, bottom, lowerLeft]);
    final rightFace = face([center, upperRight, lowerRight, bottom]);

    canvas.drawPath(
      topFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(gold, Colors.white, dark ? 0.22 : 0.45)!, gold],
        ).createShader(const Rect.fromLTWH(26, 22, 68, 42)),
    );
    canvas.drawPath(
      leftFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(secondary, Colors.white, dark ? 0.18 : 0.32)!,
            Color.lerp(secondary, Colors.black, 0.28)!,
          ],
        ).createShader(const Rect.fromLTWH(26, 42, 34, 58)),
    );
    canvas.drawPath(
      rightFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(pink, Colors.white, dark ? 0.16 : 0.30)!,
            Color.lerp(pink, Colors.black, 0.28)!,
          ],
        ).createShader(const Rect.fromLTWH(60, 42, 34, 58)),
    );

    // Specular edge highlight.
    final edge = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(topFace, edge);

    // 2×2 mini tiles on the front-left face for a Sudoku feel.
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.82);
    canvas.drawCircle(const Offset(42, 55), 3.4, dotPaint);
    canvas.drawCircle(const Offset(52, 68), 3.4, dotPaint);
    canvas.drawCircle(const Offset(42, 80), 3.4, dotPaint);

    // Gloss sweep on top face.
    final gloss = Path()
      ..addPolygon(const [
        Offset(54, 30),
        Offset(78, 44),
        Offset(70, 48),
        Offset(46, 34),
      ], true);
    canvas.drawPath(
      gloss,
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CubbyTilePainter oldDelegate) {
    return oldDelegate.secondary != secondary ||
        oldDelegate.tertiary != tertiary ||
        oldDelegate.gold != gold ||
        oldDelegate.pink != pink ||
        oldDelegate.dark != dark;
  }
}

/// Convenience helper so callers can compute a deterministic decorative tilt
/// for particles/amoeba-like shapes if needed.
double decorativeWave(double t) => math.sin(t * math.pi);
