import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../tokens.dart';

/// Frosted "glassmorphism" surface with a subtle top highlight, depth shadow
/// and optional tap ripple. Works in both light and dark themes.
///
/// Backdrop blur is disabled by default: stacking `BackdropFilter`s over an
/// animated background forces a full-screen readback per card per frame and
/// causes severe jank on mobile. The translucent gradient + border already
/// provides the glass look; pass [blurSigma] explicitly only for a single
/// hero/modal surface.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.borderRadius = AppRadii.xl,
    this.blurSigma = 0,
    this.opacity = 1.0,
    this.tint,
    this.borderColor,
    this.gradient,
    this.boxShadow,
    this.onTap,
    this.width,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final double opacity;
  final Color? tint;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow>? boxShadow;
  final VoidCallback? onTap;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final base = tint ?? scheme.surface;
    final fillTop = base.withValues(alpha: (dark ? 0.72 : 0.76) * opacity);
    final fillBottom = base.withValues(alpha: (dark ? 0.52 : 0.60) * opacity);
    final resolvedGradient =
        gradient ??
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [fillTop, fillBottom],
        );
    final resolvedBorder =
        borderColor ??
        (dark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.65));

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: resolvedGradient,
        border: Border.all(color: resolvedBorder, width: 1.1),
        boxShadow: boxShadow ?? AppShadows.card(scheme),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );

    if (blurSigma > 0) {
      surface = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: blurSigma,
            sigmaY: blurSigma,
            tileMode: ui.TileMode.mirror,
          ),
          child: surface,
        ),
      );
    }

    return RepaintBoundary(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        child: surface,
      ),
    );
  }
}
