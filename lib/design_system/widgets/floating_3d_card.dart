import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';

/// A floating, glass-like card that responds to touch/hover with a 3D tilt
/// (perspective transform), soft parallax bob and layered depth shadows.
///
/// It uses a [Listener] rather than a pan [GestureDetector] so vertical drags
/// continue to scroll parent lists uninterrupted while the card tilts.
class Floating3DCard extends StatefulWidget {
  const Floating3DCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.borderRadius = AppRadii.xl,
    this.gradient,
    this.glowColor,
    this.floating = true,
    this.interactive = true,
    this.maxTiltDegrees = 7,
    this.onTap,
    this.width,
    this.height,
    this.blurSigma = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Gradient? gradient;
  final Color? glowColor;
  final bool floating;
  final bool interactive;
  final double maxTiltDegrees;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final double blurSigma;

  @override
  State<Floating3DCard> createState() => _Floating3DCardState();
}

class _Floating3DCardState extends State<Floating3DCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatController;
  Offset _targetTilt = Offset.zero;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    if (widget.floating && MotionConfig.animationsEnabled) {
      _floatController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant Floating3DCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.floating && MotionConfig.animationsEnabled) {
      if (!_floatController.isAnimating) {
        _floatController.repeat(reverse: true);
      }
    } else if (_floatController.isAnimating) {
      _floatController.stop();
    }
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  void _updateTilt(Offset local, Size size) {
    if (!widget.interactive || size.isEmpty) return;
    final dx = (local.dx / size.width - 0.5).clamp(-0.5, 0.5) * 2;
    final dy = (local.dy / size.height - 0.5).clamp(-0.5, 0.5) * 2;
    final maxRadians = widget.maxTiltDegrees * math.pi / 180;
    setState(() {
      _targetTilt = Offset(dy * maxRadians, dx * maxRadians);
    });
  }

  void _release() {
    if (!_dragging && _targetTilt == Offset.zero) return;
    _dragging = false;
    if (_targetTilt == Offset.zero) return;
    setState(() => _targetTilt = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(widget.borderRadius);
    final base = scheme.surface;
    final resolvedGradient =
        widget.gradient ??
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            base.withValues(alpha: dark ? 0.78 : 0.80),
            base.withValues(alpha: dark ? 0.54 : 0.62),
          ],
        );

    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: resolvedGradient,
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.72),
          width: 1.15,
        ),
        boxShadow: AppShadows.floating(scheme, glow: widget.glowColor),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.42, 1.0],
                      colors: [
                        Colors.white.withValues(alpha: dark ? 0.12 : 0.34),
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: dark ? 0.03 : 0.08),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(padding: widget.padding, child: widget.child),
          ],
        ),
      ),
    );

    final tilted = TweenAnimationBuilder<Offset>(
      tween: Tween<Offset>(begin: Offset.zero, end: _targetTilt),
      duration: _dragging ? AppMotion.fast : AppMotion.medium,
      curve: _dragging ? Curves.easeOut : Curves.easeOutBack,
      builder: (context, tilt, child) {
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(tilt.dx)
          ..rotateY(tilt.dy);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: child,
        );
      },
      child: card,
    );

    final floatingCard = AnimatedBuilder(
      animation: _floatController,
      builder: (context, child) {
        if (!MotionConfig.animationsEnabled || !widget.floating) {
          return child!;
        }
        final dy = math.sin(_floatController.value * math.pi) * -4.0;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: tilted,
    );

    Widget wrapped = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.deferToChild,
          onPointerDown: (e) {
            _dragging = true;
            _updateTilt(e.localPosition, size);
          },
          onPointerMove: (e) {
            if (_dragging) _updateTilt(e.localPosition, size);
          },
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: floatingCard,
          ),
        );
      },
    );

    if (widget.onTap != null) {
      wrapped = Semantics(button: true, child: wrapped);
    }

    return RepaintBoundary(
      child: Container(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        child: wrapped,
      ),
    );
  }
}
