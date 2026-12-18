import 'package:flutter/material.dart';

import '../../../../theme/theme_mode_picker_button.dart';
import '../../data/win_history_repository.dart';
import '../../domain/sudoku_stats.dart';
import '../../domain/sudoku_win_record.dart';
import '../navigation/page_transitions.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/how_to_play.dart';
import '../widgets/mascot.dart';
import '../widgets/pressable_scale.dart';

/// Advanced statistics derived from the local game history.
class SudokuStatsPage extends StatefulWidget {
  const SudokuStatsPage({super.key});

  static Route<void> route() => slideFadeRoute<void>(const SudokuStatsPage());

  @override
  State<SudokuStatsPage> createState() => _SudokuStatsPageState();
}

class _SudokuStatsPageState extends State<SudokuStatsPage> {
  SudokuStatsSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = await WinHistoryRepository.instance();
    final records = repo.readAllSync();
    if (!mounted) return;
    setState(() {
      _summary = SudokuStatsCalculator.compute(records);
      _loading = false;
    });
  }

  static String _formatDuration(Duration d) =>
      SudokuWinRecord.formatSolveDuration(d);

  static String _formatTotalTime(Duration d) {
    if (d.inMinutes < 1) return '${d.inSeconds}s';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${m}m ${d.inSeconds.remainder(60)}s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final summary = _summary;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: Text(
          'Statistics',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'How to play',
            onPressed: () => showHowToPlay(context),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          const ThemeModePickerButton(),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _loading || summary == null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 140),
                    Center(child: CircularProgressIndicator()),
                  ],
                )
              : summary.isEmpty
              ? _EmptyStats(
                  onRefresh: _load,
                  colorScheme: colorScheme,
                  theme: theme,
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  children: [
                    FadeSlideIn(
                      index: 0,
                      child: _OverviewCard(
                        summary: summary,
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      index: 1,
                      child: GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.65,
                        children: [
                          _MetricCard(
                            icon: Icons.emoji_events_rounded,
                            label: 'Wins',
                            value: '${summary.wins}',
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                          _MetricCard(
                            icon: Icons.highlight_off_rounded,
                            label: 'Losses',
                            value: '${summary.losses}',
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                          _MetricCard(
                            icon: Icons.timer_rounded,
                            label: 'Best win time',
                            value: summary.bestWinTime == null
                                ? '—'
                                : _formatDuration(summary.bestWinTime!),
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                          _MetricCard(
                            icon: Icons.av_timer_rounded,
                            label: 'Average win',
                            value: summary.averageWinTime == null
                                ? '—'
                                : _formatDuration(summary.averageWinTime!),
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                          _MetricCard(
                            icon: Icons.hourglass_bottom_rounded,
                            label: 'Total play time',
                            value: _formatTotalTime(summary.totalPlayTime),
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                          _MetricCard(
                            icon: Icons.lightbulb_outline_rounded,
                            label: 'Hints per game',
                            value: summary.averageHintsPerGame.toStringAsFixed(
                              1,
                            ),
                            colorScheme: colorScheme,
                            theme: theme,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      index: 2,
                      child: _GroupSection(
                        title: 'By difficulty',
                        groups: summary.byDifficulty,
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                    ),
                    const SizedBox(height: 18),
                    FadeSlideIn(
                      index: 3,
                      child: _GroupSection(
                        title: 'By board size',
                        groups: summary.byDimension,
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats({
    required this.onRefresh,
    required this.colorScheme,
    required this.theme,
  });

  final Future<void> Function() onRefresh;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.14),
        const Center(child: Mascot(mood: MascotMood.oops, size: 72)),
        const SizedBox(height: 18),
        Text(
          'No statistics yet',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Finish a puzzle and your win rate, best times, streaks and '
          'per-difficulty breakdown will appear here.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: PressableScale(
            child: OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.summary,
    required this.colorScheme,
    required this.theme,
  });

  final SudokuStatsSummary summary;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final percent = summary.winRatePercent.clamp(0, 100);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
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
              Expanded(
                child: Text(
                  'Your solving record',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              Text(
                '${summary.totalGames} game${summary.totalGames == 1 ? '' : 's'}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${percent.toStringAsFixed(0)}%',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: colorScheme.onPrimaryContainer,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  'win rate',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer.withValues(
                      alpha: 0.85,
                    ),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: summary.winRate.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: colorScheme.onPrimaryContainer.withValues(
                alpha: 0.15,
              ),
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InlineStat(
                  label: 'Current streak',
                  value: '${summary.currentWinStreak} 🔥',
                  colorScheme: colorScheme,
                  theme: theme,
                ),
              ),
              Expanded(
                child: _InlineStat(
                  label: 'Best streak',
                  value: '${summary.bestWinStreak}',
                  colorScheme: colorScheme,
                  theme: theme,
                ),
              ),
              Expanded(
                child: _InlineStat(
                  label: 'Avg mistakes',
                  value: summary.averageMistakesPerGame.toStringAsFixed(1),
                  colorScheme: colorScheme,
                  theme: theme,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({
    required this.label,
    required this.value,
    required this.colorScheme,
    required this.theme,
  });

  final String label;
  final String value;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.colorScheme,
    required this.theme,
  });

  final IconData icon;
  final String label;
  final String value;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: colorScheme.secondaryContainer,
            child: Icon(
              icon,
              size: 18,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _GroupSection extends StatelessWidget {
  const _GroupSection({
    required this.title,
    required this.groups,
    required this.colorScheme,
    required this.theme,
  });

  final String title;
  final List<SudokuStatsGroup> groups;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        for (final g in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.label,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${g.wins}/${g.totalGames} wins',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: g.winRate.clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      _GroupStat(
                        label: 'Best',
                        value: g.bestWinTime == null
                            ? '—'
                            : _SudokuStatsPageState._formatDuration(
                                g.bestWinTime!,
                              ),
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                      _GroupStat(
                        label: 'Average',
                        value: g.averageWinTime == null
                            ? '—'
                            : _SudokuStatsPageState._formatDuration(
                                g.averageWinTime!,
                              ),
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                      _GroupStat(
                        label: 'Hints',
                        value: '${g.totalHints}',
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                      _GroupStat(
                        label: 'Mistakes',
                        value: '${g.totalMistakes}',
                        colorScheme: colorScheme,
                        theme: theme,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _GroupStat extends StatelessWidget {
  const _GroupStat({
    required this.label,
    required this.value,
    required this.colorScheme,
    required this.theme,
  });

  final String label;
  final String value;
  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
