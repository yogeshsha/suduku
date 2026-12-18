import 'package:flutter/material.dart';

import '../../../../settings/gameplay_settings.dart';
import '../../../premium/domain/premium_feature.dart';
import '../../../premium/presentation/premium_gate.dart';
import '../navigation/page_transitions.dart';

/// Gameplay preferences: notes, error feedback, mistake checking and custom
/// difficulty clue counts. Works entirely offline via [GameplaySettings].
class GameplaySettingsPage extends StatelessWidget {
  const GameplaySettingsPage({super.key});

  static Route<void> route() =>
      slideFadeRoute<void>(const GameplaySettingsPage());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = InheritedGameplaySettings.of(context);

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: Text(
          'Settings',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'GAMEPLAY',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _SettingTile(
              icon: Icons.edit_note_rounded,
              title: 'Automatic notes',
              subtitle:
                  'Fill every empty cell with its candidates and keep them '
                  'updated after each move.',
              feature: PremiumFeature.autoNotes,
              value: settings.autoNotes,
              onChanged: (v) async {
                if (!ensureFeatureAccess(context, PremiumFeature.autoNotes)) {
                  return;
                }
                await settings.setAutoNotes(v);
              },
            ),
            _SettingTile(
              icon: Icons.error_outline_rounded,
              title: 'Error highlighting',
              subtitle:
                  'Tint conflicting cells on the board when a move breaks a '
                  'row, column or box rule.',
              feature: PremiumFeature.errorHighlighting,
              value: settings.errorHighlighting,
              onChanged: (v) async {
                if (!ensureFeatureAccess(
                  context,
                  PremiumFeature.errorHighlighting,
                )) {
                  return;
                }
                await settings.setErrorHighlighting(v);
              },
            ),
            _SettingTile(
              icon: Icons.fact_check_outlined,
              title: 'Strict mistake checking',
              subtitle:
                  'Count a locally valid digit as a mistake when it differs '
                  'from the puzzle solution.',
              value: settings.strictMistakes,
              onChanged: settings.setStrictMistakes,
            ),
            const SizedBox(height: 22),
            Text(
              'CUSTOM DIFFICULTY',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _SettingTile(
              icon: Icons.tune_rounded,
              title: 'Custom clue counts',
              subtitle:
                  'Choose exactly how many givens a 6×6 or 12×12 puzzle starts '
                  'with. 4×4 and 9×9 keep the three difficulty presets.',
              feature: PremiumFeature.customDifficulty,
              value: settings.customDifficultyEnabled,
              onChanged: (v) async {
                if (!ensureFeatureAccess(
                  context,
                  PremiumFeature.customDifficulty,
                )) {
                  return;
                }
                await settings.setCustomDifficultyEnabled(v);
              },
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: settings.customDifficultyEnabled
                  ? Column(
                      children: [
                        _ClueSlider(
                          label: '6×6 clues',
                          value: settings.customClues6.toDouble(),
                          min: GameplaySettings.minClues6.toDouble(),
                          max: GameplaySettings.maxClues6.toDouble(),
                          divisions:
                              GameplaySettings.maxClues6 -
                              GameplaySettings.minClues6,
                          display: '${settings.customClues6}',
                          onChanged: (v) => settings.setCustomClues6(v.round()),
                        ),
                        _ClueSlider(
                          label: '12×12 clues',
                          value: settings.customClues12.toDouble(),
                          min: GameplaySettings.minClues12.toDouble(),
                          max: GameplaySettings.maxClues12.toDouble(),
                          divisions:
                              GameplaySettings.maxClues12 -
                              GameplaySettings.minClues12,
                          display: '${settings.customClues12}',
                          onChanged: (v) =>
                              settings.setCustomClues12(v.round()),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.55,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Gameplay settings apply to new and resumed games and '
                      'are stored on this device. Existing saved games, '
                      'history and theme choices are preserved.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.feature,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final PremiumFeature? feature;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: colorScheme.secondaryContainer,
                child: Icon(
                  icon,
                  size: 19,
                  color: colorScheme.onSecondaryContainer,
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
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (feature != null)
                          FeatureAccessBadge(feature: feature!, compact: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClueSlider extends StatelessWidget {
  const _ClueSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                display,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions > 0 ? divisions : null,
            label: display,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
