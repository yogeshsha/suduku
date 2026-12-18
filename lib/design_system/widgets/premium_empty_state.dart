import 'package:flutter/material.dart';

import '../tokens.dart';
import 'cubby_3d_character.dart';
import 'glass_card.dart';
import 'premium_button.dart';

/// Reusable empty state with the 3D Cubby character, friendly copy and an
/// optional primary action — used by statistics, history and profile.
class PremiumEmptyState extends StatelessWidget {
  const PremiumEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.mood = Cubby3DMood.thinking,
    this.actionLabel,
    this.onAction,
    this.actionIcon = Icons.refresh_rounded,
    this.icon,
  });

  final String title;
  final String message;
  final Cubby3DMood mood;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData actionIcon;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Cubby3DCharacter(size: 110, mood: mood, interactive: true),
          const SizedBox(height: AppSpacing.md),
          if (icon != null) ...[
            Icon(icon, size: 22, color: scheme.primary),
            const SizedBox(height: AppSpacing.xs),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.xl),
            PremiumButton(
              label: actionLabel!,
              icon: actionIcon,
              onPressed: onAction,
              expand: false,
              compact: true,
            ),
          ],
        ],
      ),
    );
  }
}
