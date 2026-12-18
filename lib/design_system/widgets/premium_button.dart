import 'package:flutter/material.dart';

import '../../theme/sudoku_game_colors.dart';
import '../tokens.dart';

/// Tactile gradient CTA with a soft glow, press-scale feedback and an
/// optional moving gloss sweep. Used for primary actions across dashboards.
class PremiumButton extends StatefulWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.colors,
    this.height = 56,
    this.compact = false,
    this.expand = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final List<Color>? colors;
  final double height;
  final bool compact;
  final bool expand;
  final bool loading;

  @override
  State<PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<PremiumButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (MotionConfig.animationsEnabled) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gameColors = context.gameColors;
    final enabled = widget.onPressed != null && !widget.loading;
    final gradientColors = widget.colors ?? gameColors.heroGradient;
    final radius = BorderRadius.circular(AppRadii.pill);
    final height = widget.compact ? widget.height - 10 : widget.height;

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        else if (widget.icon != null) ...[
          Icon(
            widget.icon,
            color: Colors.white,
            size: widget.compact ? 18 : 22,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                (widget.compact
                        ? theme.textTheme.labelLarge
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.15,
                    ),
          ),
        ),
      ],
    );

    final button = AnimatedScale(
      scale: _pressed ? 0.965 : 1.0,
      duration: AppMotion.fast,
      curve: AppMotion.emphasized,
      child: AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: enabled ? 1 : 0.55,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            boxShadow: AppShadows.buttonGlow(gradientColors.last),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? widget.onPressed : null,
                onHighlightChanged: (v) => setState(() => _pressed = v),
                child: SizedBox(
                  height: height,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          if (MotionConfig.animationsEnabled)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _shimmer,
                                  builder: (context, _) {
                                    final width = constraints.maxWidth;
                                    final travel = width + 160;
                                    final x = _shimmer.value * travel - 80;
                                    return Transform.translate(
                                      offset: Offset(x, 0),
                                      child: Transform.rotate(
                                        angle: 0.35,
                                        child: Container(
                                          width: 64,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.white.withValues(
                                                  alpha: 0.0,
                                                ),
                                                Colors.white.withValues(
                                                  alpha: 0.24,
                                                ),
                                                Colors.white.withValues(
                                                  alpha: 0.0,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: widget.compact
                                  ? AppSpacing.lg
                                  : AppSpacing.xxl,
                            ),
                            child: content,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!widget.expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
