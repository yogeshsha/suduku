import 'package:flutter/material.dart';

import '../application/entitlement_controller.dart';
import '../domain/premium_feature.dart';

/// Returns true when [feature] is available to the current user. When locked,
/// shows a short non-blocking notice and returns false. Feature logic stays in
/// [EntitlementController]; callers only ask this helper before acting.
bool ensureFeatureAccess(BuildContext context, PremiumFeature feature) {
  final controller = InheritedEntitlements.of(context);
  if (controller.isUnlocked(feature)) return true;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(
    SnackBar(
      content: Text('${feature.title} is a Cubby Pro feature.'),
      duration: const Duration(seconds: 2),
    ),
  );
  return false;
}

/// Small lock/free badge used next to gated settings and feature entries.
class FeatureAccessBadge extends StatelessWidget {
  const FeatureAccessBadge({
    super.key,
    required this.feature,
    this.compact = false,
  });

  final PremiumFeature feature;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final controller = InheritedEntitlements.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isPremium = controller.isPremiumFeature(feature);
    final unlocked = controller.isUnlocked(feature);

    final String label;
    final Color bg;
    final Color fg;
    final IconData icon;
    if (!isPremium) {
      label = compact ? 'Free' : 'Free feature';
      bg = colorScheme.tertiaryContainer;
      fg = colorScheme.onTertiaryContainer;
      icon = Icons.check_circle_outline_rounded;
    } else if (unlocked) {
      label = compact ? 'Pro' : 'Pro · unlocked';
      bg = colorScheme.primaryContainer;
      fg = colorScheme.onPrimaryContainer;
      icon = Icons.workspace_premium_rounded;
    } else {
      label = compact ? 'Pro' : 'Pro · locked';
      bg = colorScheme.surfaceContainerHighest;
      fg = colorScheme.onSurfaceVariant;
      icon = Icons.lock_outline_rounded;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
