import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:upgrader/upgrader.dart';

import '../../../../app_providers.dart';
import '../../../../design_system/tokens.dart';
import '../../../../design_system/widgets/cubby_3d_character.dart';
import '../../../../design_system/widgets/floating_3d_card.dart';
import '../../../../design_system/widgets/glass_card.dart';
import '../../../../design_system/widgets/premium_button.dart';
import '../../../../design_system/widgets/premium_scaffold.dart';
import '../../../../route_observer.dart';
import '../../../../settings/gameplay_settings.dart';
import '../../../../theme/sudoku_game_colors.dart';
import '../../../../theme/theme_mode_picker_button.dart';
import '../../../../update/cubby_update_messages.dart';
import '../../../premium/application/entitlement_controller.dart';
import '../../../premium/domain/premium_feature.dart';
import '../../../../router/app_router.dart';
import '../../data/game_save_repository.dart';
import '../../domain/game_difficulty.dart';
import '../../domain/sudoku_board_size.dart';
import '../../domain/sudoku_saved_game.dart';
import '../../domain/sudoku_stats.dart';
import '../../domain/sudoku_win_record.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/how_to_play.dart';
import '../widgets/mascot.dart';
import '../widgets/pressable_scale.dart';

/// Premium landing dashboard: animated aurora background, 3D Cubby hero,
/// quick stats, board/difficulty selectors and glass navigation cards.
class SudokuHomePage extends ConsumerStatefulWidget {
  const SudokuHomePage({super.key});

  @override
  ConsumerState<SudokuHomePage> createState() => _SudokuHomePageState();
}

class _SudokuHomePageState extends ConsumerState<SudokuHomePage>
    with RouteAware {
  GameDifficulty _difficulty = GameDifficulty.medium;
  SudokuBoardSize _boardSize = SudokuBoardSize.dim9;
  SudokuSavedGame? _savedGame;
  bool _routeAwareSubscribed = false;

  /// Checked (and, at most, prompted) only from the home screen — never
  /// while a puzzle is in progress on [SudokuGamePage] — so an update
  /// notice can't interrupt an active game. Built once so the throttle in
  /// [Upgrader.durationUntilAlertAgain] survives rebuilds, not just app
  /// resumes.
  final Upgrader _upgrader = Upgrader(
    messages: CubbyUpdateMessages(),
    durationUntilAlertAgain: const Duration(days: 3),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_refreshSavedGame());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeAwareSubscribed) return;
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      appRouteObserver.subscribe(this, route);
      _routeAwareSubscribed = true;
    }
  }

  @override
  void dispose() {
    if (_routeAwareSubscribed) {
      appRouteObserver.unsubscribe(this);
    }
    super.dispose();
  }

  @override
  void didPopNext() {
    // Coming back from the game page (finished, exited, or crashed and
    // relaunched into it) — refresh whether a resumable game exists.
    unawaited(_refreshSavedGame());
    ref.invalidate(historyRecordsProvider);
  }

  Future<void> _refreshSavedGame() async {
    final repo = await GameSaveRepository.instance();
    if (!mounted) return;
    setState(() => _savedGame = repo.readSync());
  }

  int? _customClueTargetFor(SudokuBoardSize size) {
    final settings = InheritedGameplaySettings.of(context);
    final entitlements = InheritedEntitlements.of(context);
    if (!settings.customDifficultyEnabled) return null;
    if (!entitlements.isUnlocked(PremiumFeature.customDifficulty)) return null;
    if (size == SudokuBoardSize.dim6) return settings.customClues6;
    if (size == SudokuBoardSize.dim12) return settings.customClues12;
    return null;
  }

  void _openGame() {
    final clueTarget = _customClueTargetFor(_boardSize);
    context.push(
      '/play',
      extra: PlayRouteArgs(
        difficulty: _difficulty,
        boardSize: _boardSize,
        customClueTarget: clueTarget,
      ),
    );
  }

  void _resumeGame(SudokuSavedGame saved) {
    unawaited(
      context.push('/play', extra: PlayRouteArgs(resumeData: saved)).then((_) {
        if (mounted) unawaited(_refreshSavedGame());
      }),
    );
  }

  Future<void> _confirmDiscardSavedGame() async {
    final colorScheme = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.delete_outline_rounded,
          size: 36,
          color: colorScheme.error,
        ),
        title: const Text('Discard saved game?'),
        content: const Text(
          'Your in-progress puzzle, timer, and mistakes will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = await GameSaveRepository.instance();
    await repo.clear();
    if (!mounted) return;
    setState(() => _savedGame = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final gameColors = context.gameColors;
    final customClueTarget = _customClueTargetFor(_boardSize);
    final statsAsync = ref.watch(sudokuStatsProvider);
    final isCompact = AppBreakpoints.isCompact(context);
    final boardColumns = AppBreakpoints.gridColumns(
      context,
      compactColumns: 2,
      wideColumns: 4,
    );

    final content = PremiumScaffold(
      title: "Cubby's Sudoku",
      titleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Mascot(mood: MascotMood.idle, size: 28),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              "Cubby's Sudoku",
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'How to play',
          onPressed: () => showHowToPlay(context),
          icon: const Icon(Icons.help_outline_rounded),
        ),
        IconButton(
          tooltip: 'Profile',
          onPressed: () => context.push('/profile'),
          icon: const Icon(Icons.person_rounded),
        ),
        const ThemeModePickerButton(),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.sm,
          AppSpacing.xl,
          AppSpacing.xxxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FadeSlideIn(index: 0, child: const _HeroCard()),
            if (_savedGame != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FadeSlideIn(
                index: 1,
                child: _ResumeGameCard(
                  saved: _savedGame!,
                  onResume: () => _resumeGame(_savedGame!),
                  onDiscard: _confirmDiscardSavedGame,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              index: _savedGame != null ? 2 : 1,
              child: _DashboardStatsRow(statsAsync: statsAsync),
            ),
            const SizedBox(height: AppSpacing.xxl),
            FadeSlideIn(
              index: 3,
              child: _SectionLabel(
                title: 'Grid size',
                trailing: _boardSize.subtitle,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FadeSlideIn(
              index: 3,
              child: GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: SudokuBoardSize.values.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: boardColumns,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: boardColumns >= 4 ? 2.35 : 2.6,
                ),
                itemBuilder: (context, i) {
                  final s = SudokuBoardSize.values[i];
                  final selected = _boardSize == s;
                  final tileColors = [
                    colorScheme.secondary,
                    colorScheme.tertiary,
                    gameColors.gold,
                    gameColors.pink,
                  ];
                  final tileColor = tileColors[i % tileColors.length];
                  return Tooltip(
                    message: s.subtitle,
                    child: _BoardSizeTile(
                      label: s.label,
                      color: tileColor,
                      selected: selected,
                      onTap: () => setState(() => _boardSize = s),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FadeSlideIn(
              index: 4,
              child: _SectionLabel(
                title: 'Difficulty',
                trailing: _difficulty.subtitle,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FadeSlideIn(
              index: 4,
              child: Row(
                children: [
                  for (final d in GameDifficulty.values)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: d == GameDifficulty.values.last
                              ? 0
                              : AppSpacing.sm,
                        ),
                        child: Tooltip(
                          message: d.subtitle,
                          child: PressableScale(
                            child: GestureDetector(
                              onTap: () => setState(() => _difficulty = d),
                              child: AnimatedContainer(
                                duration: AppMotion.quick,
                                // Do not use an overshooting curve here:
                                // BoxShadow interpolation scales shadows by
                                // (1 - t), which goes negative past t = 1.
                                curve: AppMotion.emphasized,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  gradient: _difficulty == d
                                      ? LinearGradient(
                                          colors: gameColors.heroGradient,
                                        )
                                      : null,
                                  color: _difficulty == d
                                      ? null
                                      : colorScheme.surfaceContainerHighest
                                            .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                  border: Border.all(
                                    color: _difficulty == d
                                        ? Colors.transparent
                                        : colorScheme.outlineVariant.withValues(
                                            alpha: 0.75,
                                          ),
                                  ),
                                  boxShadow: _difficulty == d
                                      ? AppShadows.buttonGlow(
                                          gameColors.heroGradient.last,
                                        )
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  d.title,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: _difficulty == d
                                        ? Colors.white
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (customClueTarget != null) ...[
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer.withValues(
                      alpha: 0.72,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color: colorScheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Custom difficulty: $customClueTarget clues for '
                          '${_boardSize.label}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            FadeSlideIn(
              index: 5,
              child: PremiumButton(
                label: 'Play',
                icon: Icons.play_arrow_rounded,
                onPressed: _openGame,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            FadeSlideIn(index: 6, child: _SectionLabel(title: 'Explore Cubby')),
            const SizedBox(height: AppSpacing.sm),
            FadeSlideIn(
              index: 6,
              child: GridView.count(
                padding: EdgeInsets.zero,
                crossAxisCount: isCompact ? 2 : 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisExtent: isCompact ? 132 : 130,
                children: [
                  _DashboardLink(
                    icon: Icons.emoji_events_rounded,
                    title: 'Trophy Room',
                    subtitle: 'Win history',
                    color: gameColors.gold,
                    onTap: () => context.push('/history'),
                  ),
                  _DashboardLink(
                    icon: Icons.bar_chart_rounded,
                    title: 'Statistics',
                    subtitle: 'Trends & records',
                    color: colorScheme.tertiary,
                    onTap: () => context.push('/stats'),
                  ),
                  _DashboardLink(
                    icon: Icons.person_rounded,
                    title: 'Profile',
                    subtitle: 'Your lounge',
                    color: colorScheme.primary,
                    onTap: () => context.push('/profile'),
                  ),
                  _DashboardLink(
                    icon: Icons.tune_rounded,
                    title: 'Settings',
                    subtitle: 'Gameplay & notes',
                    color: colorScheme.secondary,
                    onTap: () => context.push('/settings'),
                  ),
                  _DashboardLink(
                    icon: Icons.workspace_premium_rounded,
                    title: 'Cubby Pro & features',
                    subtitle: "See what's included",
                    color: gameColors.pink,
                    onTap: () => context.push('/premium'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (MotionConfig.isTest) return content;
    return UpgradeAlert(
      upgrader: _upgrader,
      showLater: false,
      showIgnore: false,
      barrierDismissible: false,
      child: content,
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gameColors = context.gameColors;
    return Floating3DCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gameColors.heroGradient,
      ),
      glowColor: gameColors.heroGradient.last,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 380;
          final character = Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
            ),
            padding: const EdgeInsets.all(6),
            child: Cubby3DCharacter(
              size: compact ? 78 : 96,
              mood: Cubby3DMood.idle,
              interactive: true,
            ),
          );
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Hey, puzzler! 👋',
                style:
                    (compact
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.titleLarge)
                        ?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cubby picked a fresh grid for you. Row, column, and box '
                'each need every digit once — no repeats.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.94),
                  height: 1.42,
                  fontSize: compact ? 12.5 : 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _HeroTag(icon: Icons.offline_bolt_rounded, label: 'Offline'),
                  _HeroTag(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Premium 3D',
                  ),
                ],
              ),
            ],
          );
          if (compact && constraints.maxWidth < 300) {
            return Column(
              children: [
                character,
                const SizedBox(height: AppSpacing.md),
                copy,
              ],
            );
          }
          return Row(
            children: [
              character,
              const SizedBox(width: AppSpacing.md),
              Expanded(child: copy),
            ],
          );
        },
      ),
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardStatsRow extends StatelessWidget {
  const _DashboardStatsRow({required this.statsAsync});

  final AsyncValue<SudokuStatsSummary> statsAsync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return statsAsync.when(
      loading: () => Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i == 2 ? 0 : AppSpacing.sm),
                child: GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        width: 54,
                        height: 14,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      error: (_, _) => GlassCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          'Your stats will appear here after your next puzzle.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      data: (summary) {
        final best = summary.bestWinTime == null
            ? '—'
            : SudokuWinRecord.formatSolveDuration(summary.bestWinTime!);
        final items = <_MiniStat>[
          _MiniStat(
            icon: Icons.emoji_events_rounded,
            label: 'Wins',
            value: '${summary.wins}',
            color: const Color(0xFFFFB100),
          ),
          _MiniStat(
            icon: Icons.timer_rounded,
            label: 'Best time',
            value: best,
            color: scheme.tertiary,
          ),
          _MiniStat(
            icon: Icons.local_fire_department_rounded,
            label: 'Streak',
            value: '${summary.currentWinStreak}',
            color: scheme.primary,
          ),
        ];
        return Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: i == items.length - 1 ? 0 : AppSpacing.sm,
                  ),
                  child: _MiniStatCard(
                    stat: items[i],
                    onTap: () => context.push('/stats'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MiniStat {
  const _MiniStat({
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

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({required this.stat, required this.onTap});

  final _MiniStat stat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      borderRadius: AppRadii.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: stat.color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(stat.icon, size: 16, color: stat.color),
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              stat.value,
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Text(
            stat.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.2,
            ),
          ),
        ),
        if (trailing != null)
          Flexible(
            child: Text(
              trailing!,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
              ),
            ),
          ),
      ],
    );
  }
}

class _BoardSizeTile extends StatelessWidget {
  const _BoardSizeTile({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedScale(
      scale: selected ? 1.03 : 1,
      duration: AppMotion.quick,
      curve: AppMotion.spring,
      child: AnimatedContainer(
        duration: AppMotion.quick,
        curve: AppMotion.emphasized,
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.18)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: selected
                ? color
                : scheme.outlineVariant.withValues(alpha: 0.7),
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.30),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color.lerp(color, Colors.white, 0.25)!, color],
                      ),
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(5),
                      child: Icon(
                        Icons.grid_view_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardLink extends StatelessWidget {
  const _DashboardLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderRadius: AppRadii.lg,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Prompts to continue a puzzle that was in progress when the app was last
/// closed (or crashed) — restores the same board, timer, and mistakes.
class _ResumeGameCard extends StatelessWidget {
  const _ResumeGameCard({
    required this.saved,
    required this.onResume,
    required this.onDiscard,
  });

  final SudokuSavedGame saved;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      borderRadius: AppRadii.lg,
      tint: colorScheme.secondaryContainer,
      borderColor: colorScheme.secondary.withValues(alpha: 0.4),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(colorScheme.secondary, Colors.white, 0.25)!,
                  colorScheme.secondary,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.secondary.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Icon(
              Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Resume your game',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${saved.dimension}×${saved.dimension} · '
                  '${saved.difficulty.title} · '
                  '${SudokuWinRecord.formatSolveDuration(saved.elapsed)} · '
                  '${saved.mistakes} mistake${saved.mistakes == 1 ? '' : 's'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSecondaryContainer.withValues(
                      alpha: 0.85,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PressableScale(
                  child: FilledButton.tonalIcon(
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Resume'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Discard saved game',
            onPressed: onDiscard,
            icon: Icon(
              Icons.close_rounded,
              color: colorScheme.onSecondaryContainer.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
