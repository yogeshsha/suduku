import 'package:flutter/material.dart';

import '../../sudoku/presentation/navigation/page_transitions.dart';
import '../../sudoku/presentation/widgets/fade_slide_in.dart';
import '../application/entitlement_controller.dart';
import '../domain/premium_feature.dart';
import 'premium_gate.dart';

/// Original premium hub: explains the entitlement model and lists every
/// configurable feature with its current access state. No purchases are
/// simulated here; billing integration is documented instead.
class PremiumFeaturesPage extends StatelessWidget {
  const PremiumFeaturesPage({super.key});

  static Route<void> route() =>
      slideFadeRoute<void>(const PremiumFeaturesPage());

  static IconData _iconFor(PremiumFeature feature) => switch (feature) {
    PremiumFeature.smartHints => Icons.auto_awesome_rounded,
    PremiumFeature.techniqueCoach => Icons.school_rounded,
    PremiumFeature.solutionPreview => Icons.visibility_rounded,
    PremiumFeature.autoNotes => Icons.edit_note_rounded,
    PremiumFeature.undoRedo => Icons.undo_rounded,
    PremiumFeature.mistakeAnalysis => Icons.analytics_rounded,
    PremiumFeature.errorHighlighting => Icons.error_outline_rounded,
    PremiumFeature.customDifficulty => Icons.tune_rounded,
    PremiumFeature.advancedStatistics => Icons.bar_chart_rounded,
    PremiumFeature.hintAnimations => Icons.animation_rounded,
    PremiumFeature.premiumThemes => Icons.palette_rounded,
    PremiumFeature.adFreeExperience => Icons.block_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final controller = InheritedEntitlements.of(context);
    final premiumConfigured = PremiumFeature.values
        .where(controller.isPremiumFeature)
        .toList();
    final categories = <String, List<PremiumFeature>>{};
    for (final feature in PremiumFeature.values) {
      categories.putIfAbsent(feature.category, () => []).add(feature);
    }

    final String heroMessage;
    if (premiumConfigured.isEmpty) {
      heroMessage =
          'Every feature in this build is configured as free. Billing is not '
          'connected, so there is nothing to buy or restore here.';
    } else if (controller.premiumActive) {
      heroMessage =
          'Your verified premium entitlement is active on this device and is '
          'stored locally, so it keeps working offline.';
    } else {
      heroMessage =
          '${premiumConfigured.length} feature${premiumConfigured.length == 1 ? '' : 's'} '
          'are configured as Cubby Pro. Billing is not connected yet, so '
          'premium access cannot be purchased from this build.';
    }

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: Text(
          'Cubby Pro',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            FadeSlideIn(
              index: 0,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primaryContainer,
                      colorScheme.secondaryContainer,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: colorScheme.primary,
                          child: Icon(
                            controller.premiumActive
                                ? Icons.workspace_premium_rounded
                                : Icons.auto_awesome_rounded,
                            color: colorScheme.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Premium-level play, built in',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      heroMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer.withValues(
                          alpha: 0.9,
                        ),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FadeSlideIn(
              index: 1,
              child: _InfoCard(
                icon: Icons.cloud_off_rounded,
                title: 'Works offline',
                body:
                    'Puzzles, hints, notes, statistics and your verified '
                    'entitlement all live on this device. No network is needed '
                    'to play or to keep unlocked features available.',
                colorScheme: colorScheme,
                theme: theme,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Feature catalog',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            for (final entry in categories.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Text(
                  entry.key.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final feature in entry.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _FeatureRow(
                    feature: feature,
                    icon: _iconFor(feature),
                    unlocked: controller.isUnlocked(feature),
                    isPremium: controller.isPremiumFeature(feature),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            _InfoCard(
              icon: Icons.receipt_long_rounded,
              title: 'Billing integration required',
              body:
                  'This build does not include a payment SDK and never fakes a '
                  'purchase. To sell paid access: (1) mark features premium in '
                  'FeaturePolicy, (2) add an approved billing/restore adapter, '
                  'and (3) call applyVerifiedStoreEntitlement only after the '
                  'store confirms a purchase or restore.',
              colorScheme: colorScheme,
              theme: theme,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.feature,
    required this.icon,
    required this.unlocked,
    required this.isPremium,
  });

  final PremiumFeature feature;
  final IconData icon;
  final bool unlocked;
  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locked = isPremium && !unlocked;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: locked
                ? colorScheme.surfaceContainerHighest
                : colorScheme.secondaryContainer,
            child: Icon(
              locked ? Icons.lock_outline_rounded : icon,
              size: 20,
              color: locked
                  ? colorScheme.onSurfaceVariant
                  : colorScheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        feature.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!feature.isImplemented)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          'Reserved',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    FeatureAccessBadge(feature: feature, compact: true),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  feature.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.colorScheme,
    required this.theme,
  });

  final IconData icon;
  final String title;
  final String body;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
