import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../design_system/tokens.dart';
import '../../../design_system/widgets/cubby_3d_character.dart';
import '../../../design_system/widgets/cubby_3d_model.dart';
import '../../../design_system/widgets/floating_3d_card.dart';
import '../../../design_system/widgets/glass_card.dart';
import '../../../design_system/widgets/premium_button.dart';
import '../../../design_system/widgets/premium_empty_state.dart';
import '../../../design_system/widgets/premium_loading.dart';
import '../../../design_system/widgets/premium_scaffold.dart';
import '../../../design_system/widgets/rive_cubby.dart';
import '../../../theme/sudoku_game_colors.dart';
import '../../../theme/theme_mode_picker_button.dart';
import '../../sudoku/domain/sudoku_stats.dart';
import '../../sudoku/domain/sudoku_win_record.dart';
import '../data/store_rating_launcher.dart';

/// Personal dashboard: avatar/profile card, solving stats, achievements,
/// Rive interaction, 3D model showcase and onboarding replay.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileControllerProvider);
    final statsAsync = ref.watch(sudokuStatsProvider);

    return PremiumScaffold(
      title: 'Profile',
      actions: const [
        ThemeModePickerButton(),
        SizedBox(width: AppSpacing.xs),
      ],
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(historyRecordsProvider);
          await ref.read(sudokuStatsProvider.future);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          children: [
            _ProfileHero(
              displayName: profile.displayName,
              onEditName: () => _editDisplayName(context, ref),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'YOUR NUMBERS',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            statsAsync.when(
              loading: () => const GlassCard(
                child: PremiumLoadingView(
                  label: 'Gathering your solving stats…',
                  compact: true,
                ),
              ),
              error: (error, _) => PremiumEmptyState(
                title: 'Stats are taking a break',
                message:
                    'We could not read your local history right now. Pull down '
                    'to refresh and try again.',
                mood: Cubby3DMood.oops,
                actionLabel: 'Refresh',
                onAction: () => ref.invalidate(historyRecordsProvider),
              ),
              data: (summary) => _StatsSection(summary: summary),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'INTERACTIVE CUBBY',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _ShowcaseSection(onRateOnStore: () => _openStoreRating(context)),
            const SizedBox(height: AppSpacing.xl),
            _QuickActions(
              onReplayOnboarding: () => context.push('/onboarding?replay=1'),
              onOpenSettings: () => context.push('/settings'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openStoreRating(BuildContext context) async {
    final opened = await openPlayStoreRating();
    if (!opened && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Could not open the Play Store. Please try again.'),
        ),
      );
    }
  }

  Future<void> _editDisplayName(BuildContext context, WidgetRef ref) async {
    final current = ref.read(profileControllerProvider).displayName;
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your puzzle name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Puzzler',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await ref
        .read(profileControllerProvider.notifier)
        .updateDisplayName(result);
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.displayName, required this.onEditName});

  final String displayName;
  final VoidCallback onEditName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gameColors = context.gameColors;

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Welcome back,',
          style: theme.textTheme.labelLarge?.copyWith(
            color: Colors.white.withValues(alpha: 0.86),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Flexible(
              child: Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Edit name',
              onPressed: onEditName,
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Every puzzle sharpens your logic. Keep the streak alive!',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.9),
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _HeroChip(icon: Icons.auto_awesome_rounded, label: 'Cubby member'),
            _HeroChip(icon: Icons.offline_bolt_rounded, label: 'Offline ready'),
          ],
        ),
      ],
    );

    return Floating3DCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      floating: false,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gameColors.heroGradient,
      ),
      glowColor: gameColors.heroGradient.last,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 520;
          if (wide) {
            return Row(
              children: [
                Cubby3DCharacter(size: 132, mood: Cubby3DMood.cheer),
                const SizedBox(width: AppSpacing.xl),
                Expanded(child: identity),
              ],
            );
          }
          return Column(
            children: [
              const Cubby3DCharacter(size: 124, mood: Cubby3DMood.cheer),
              const SizedBox(height: AppSpacing.md),
              Align(alignment: Alignment.centerLeft, child: identity),
            ],
          );
        },
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.summary});

  final SudokuStatsSummary summary;

  static String _formatDuration(Duration d) =>
      SudokuWinRecord.formatSolveDuration(d);

  @override
  Widget build(BuildContext context) {
    if (summary.isEmpty) {
      return PremiumEmptyState(
        title: 'Your trophy shelf is waiting',
        message:
            'Finish your first puzzle to unlock personal stats, streaks and '
            'achievements on this profile.',
        mood: Cubby3DMood.idle,
        actionLabel: 'Start playing',
        actionIcon: Icons.play_arrow_rounded,
        onAction: () => context.go('/'),
      );
    }
    final columns = AppBreakpoints.gridColumns(
      context,
      compactColumns: 2,
      wideColumns: 4,
    );
    final metrics = <_Metric>[
      _Metric(
        icon: Icons.emoji_events_rounded,
        label: 'Wins',
        value: '${summary.wins}',
        color: const Color(0xFFFFB100),
      ),
      _Metric(
        icon: Icons.insights_rounded,
        label: 'Win rate',
        value: '${summary.winRatePercent.toStringAsFixed(0)}%',
        color: const Color(0xFF12946E),
      ),
      _Metric(
        icon: Icons.timer_rounded,
        label: 'Best time',
        value: summary.bestWinTime == null
            ? '—'
            : _formatDuration(summary.bestWinTime!),
        color: const Color(0xFF4B3F91),
      ),
      _Metric(
        icon: Icons.local_fire_department_rounded,
        label: 'Best streak',
        value: '${summary.bestWinStreak}',
        color: const Color(0xFFFF4D82),
      ),
    ];

    final achievements = <_Achievement>[
      _Achievement(
        icon: Icons.flag_rounded,
        title: 'First win',
        unlocked: summary.wins >= 1,
      ),
      _Achievement(
        icon: Icons.military_tech_rounded,
        title: '10 wins',
        unlocked: summary.wins >= 10,
      ),
      _Achievement(
        icon: Icons.bolt_rounded,
        title: 'Under 2 min',
        unlocked:
            summary.bestWinTime != null &&
            summary.bestWinTime! <= const Duration(minutes: 2),
      ),
      _Achievement(
        icon: Icons.whatshot_rounded,
        title: '3-streak',
        unlocked: summary.bestWinStreak >= 3,
      ),
      _Achievement(
        icon: Icons.all_inclusive_rounded,
        title: '25 games',
        unlocked: summary.totalGames >= 25,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.md,
          crossAxisSpacing: AppSpacing.md,
          childAspectRatio: columns >= 4 ? 1.55 : 1.65,
          children: [for (final m in metrics) _ProfileMetricCard(metric: m)],
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.stars_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Achievements',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final a in achievements) _AchievementChip(data: a),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Metric {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
}

class _ProfileMetricCard extends StatelessWidget {
  const _ProfileMetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: metric.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: Icon(metric.icon, size: 16, color: metric.color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric.value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Achievement {
  const _Achievement({
    required this.icon,
    required this.title,
    required this.unlocked,
  });

  final IconData icon;
  final String title;
  final bool unlocked;
}

class _AchievementChip extends StatelessWidget {
  const _AchievementChip({required this.data});

  final _Achievement data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unlocked = data.unlocked;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: unlocked
            ? scheme.primaryContainer.withValues(alpha: 0.7)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: unlocked
              ? scheme.primary.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              unlocked ? data.icon : Icons.lock_outline_rounded,
              size: 15,
              color: unlocked
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              data.title,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: unlocked
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShowcaseSection extends StatelessWidget {
  const _ShowcaseSection({required this.onRateOnStore});

  final VoidCallback onRateOnStore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Floating3DCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          glowColor: scheme.secondary,
          floating: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cubby Tile in 3D',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      'INTERACTIVE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Drag to tilt the tile, or open the 3D viewer to see it up '
                'close.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Cubby3DModel(height: 185),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          onTap: onRateOnStore,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 480;
              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Enjoying Cubby?',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap the stars to rate us on the Play Store.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PremiumButton(
                    label: 'Rate on Play Store',
                    icon: Icons.star_rounded,
                    compact: true,
                    expand: false,
                    onPressed: onRateOnStore,
                  ),
                ],
              );
              final stars = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRateOnStore,
                child: IgnorePointer(
                  child: RiveCubby(
                    asset: 'assets/animations/cubby_rating.riv',
                    width: 190,
                    height: 84,
                    fallback: _FallbackStars(active: scheme.primary),
                  ),
                ),
              );
              if (wide) {
                return Row(
                  children: [
                    Expanded(child: copy),
                    const SizedBox(width: AppSpacing.md),
                    stars,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  copy,
                  const SizedBox(height: AppSpacing.md),
                  Center(child: stars),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FallbackStars extends StatelessWidget {
  const _FallbackStars({required this.active});

  final Color active;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            Icons.star_rounded,
            size: 32,
            color: i < 4
                ? const Color(0xFFFFB100)
                : active.withValues(alpha: 0.25),
          ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onReplayOnboarding,
    required this.onOpenSettings,
  });

  final VoidCallback onReplayOnboarding;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.replay_rounded, color: scheme.primary),
            title: const Text('Replay Cubby tour'),
            subtitle: const Text('Walk through the intro again'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onReplayOnboarding,
          ),
          Divider(
            height: 1,
            indent: 56,
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
          ListTile(
            leading: Icon(Icons.tune_rounded, color: scheme.secondary),
            title: const Text('Gameplay settings'),
            subtitle: const Text('Notes, mistakes and custom difficulty'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenSettings,
          ),
        ],
      ),
    );
  }
}
