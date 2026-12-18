import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../design_system/tokens.dart';
import '../../../design_system/widgets/aurora_background.dart';
import '../../../design_system/widgets/cubby_3d_character.dart';
import '../../../design_system/widgets/glass_card.dart';
import '../../../design_system/widgets/premium_button.dart';
import '../../../design_system/widgets/rive_cubby.dart';

class _OnboardingStep {
  const _OnboardingStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.features,
    required this.mood,
    required this.accentIcon,
  });

  final String eyebrow;
  final String title;
  final String body;
  final List<String> features;
  final Cubby3DMood mood;
  final IconData accentIcon;
}

const _steps = <_OnboardingStep>[
  _OnboardingStep(
    eyebrow: 'WELCOME TO CUBBY',
    title: 'Sudoku, reimagined in 3D',
    body:
        'Meet Cubby — your glossy little puzzle buddy. Pick a grid, settle '
        'in and watch every tap come alive with depth, glow and tactile '
        'feedback.',
    features: [
      '4×4, 6×6, 9×9 and 12×12 boards',
      'Fresh unique-solution puzzles offline',
      'Glassy 3D dashboards that feel alive',
    ],
    mood: Cubby3DMood.idle,
    accentIcon: Icons.auto_awesome_rounded,
  ),
  _OnboardingStep(
    eyebrow: 'PLAY SMARTER',
    title: 'A coach that explains every move',
    body:
        'Stuck? Ask the Coach for a logical technique with plain-language '
        'steps, highlighted cells and candidate eliminations — or fill '
        'pencil notes automatically.',
    features: [
      'Singles, pairs, pointing & X-Wing techniques',
      'Step-by-step reasoning with board highlights',
      'Undo, redo and checkpoints for fearless guesses',
    ],
    mood: Cubby3DMood.thinking,
    accentIcon: Icons.school_rounded,
  ),
  _OnboardingStep(
    eyebrow: 'MAKE IT YOURS',
    title: 'Your premium puzzle lounge',
    body:
        'Track streaks, celebrate personal bests and unlock achievements in '
        'your profile. Everything is stored on this device and works '
        'beautifully offline.',
    features: [
      'Aurora-lit backgrounds, soft glass and floating cards',
      'Personal profile, stats and achievements',
      'Light and dark themes tuned for every size',
    ],
    mood: Cubby3DMood.cheer,
    accentIcon: Icons.workspace_premium_rounded,
  ),
];

/// Character-led first-run experience. Shown once on first launch (store in
/// [OnboardingRepository]) and replayable from the profile screen.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skipped = false}) async {
    if (_finishing) return;
    _finishing = true;
    if (!widget.isReplay) {
      await ref.read(onboardingControllerProvider.notifier).complete();
    }
    if (!mounted) return;
    if (widget.isReplay) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    } else {
      context.go('/');
    }
  }

  void _next() {
    if (_page >= _steps.length - 1) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: AppMotion.medium,
      curve: AppMotion.emphasized,
    );
  }

  void _previous() {
    if (_page == 0) return;
    _pageController.previousPage(
      duration: AppMotion.medium,
      curve: AppMotion.emphasized,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 780;
    final step = _steps[_page];
    final isLast = _page == _steps.length - 1;

    return AuroraBackground(
      intensity: 1.15,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.md,
                      0,
                    ),
                    child: Row(
                      children: [
                        _BrandPill(accentIcon: step.accentIcon),
                        const Spacer(),
                        if (!isLast || widget.isReplay)
                          TextButton(
                            onPressed: () => _finish(skipped: true),
                            child: Text(
                              widget.isReplay ? 'Close' : 'Skip',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _steps.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, index) {
                        final item = _steps[index];
                        return _OnboardingStepView(step: item, isWide: isWide);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      AppSpacing.lg,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PageDots(count: _steps.length, index: _page),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            if (_page > 0)
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.md,
                                ),
                                child: IconButton.filledTonal(
                                  tooltip: 'Back',
                                  onPressed: _previous,
                                  icon: const Icon(Icons.arrow_back_rounded),
                                ),
                              ),
                            Expanded(
                              child: PremiumButton(
                                label: isLast
                                    ? (widget.isReplay
                                          ? 'Back to profile'
                                          : "Let's play")
                                    : 'Next',
                                icon: isLast
                                    ? Icons.play_arrow_rounded
                                    : Icons.arrow_forward_rounded,
                                onPressed: _finishing ? null : _next,
                                loading: _finishing,
                              ),
                            ),
                          ],
                        ),
                      ],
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

class _BrandPill extends StatelessWidget {
  const _BrandPill({required this.accentIcon});

  final IconData accentIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderRadius: AppRadii.pill,
      boxShadow: const [],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(accentIcon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            "Cubby's Sudoku",
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingStepView extends StatelessWidget {
  const _OnboardingStepView({required this.step, required this.isWide});

  final _OnboardingStep step;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final character = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    scheme.primary.withValues(alpha: 0.22),
                    scheme.secondary.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Cubby3DCharacter(size: 172, mood: step.mood, interactive: true),
            Positioned(
              right: 8,
              bottom: 6,
              child: RiveCubby(
                asset: 'assets/animations/cubby_rocket.riv',
                width: 76,
                height: 76,
                fallback: _RocketFallback(accent: scheme.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tap Cubby to say hi',
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    final copy = GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            step.eyebrow,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            step.title,
            style:
                (isWide
                        ? theme.textTheme.headlineMedium
                        : theme.textTheme.headlineSmall)
                    ?.copyWith(fontWeight: FontWeight.w900, height: 1.1),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            step.body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final feature in step.features)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.tertiaryContainer,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      feature,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.sm,
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 5, child: character),
                const SizedBox(width: AppSpacing.xxl),
                Expanded(flex: 6, child: copy),
              ],
            )
          : Column(
              children: [
                character,
                const SizedBox(height: AppSpacing.lg),
                copy,
              ],
            ),
    );
  }
}

class _RocketFallback extends StatelessWidget {
  const _RocketFallback({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.9),
            accent.withValues(alpha: 0.55),
          ],
        ),
        boxShadow: AppShadows.buttonGlow(accent),
      ),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 34),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppMotion.quick,
            curve: AppMotion.emphasized,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            height: 8,
            width: i == index ? 28 : 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              color: i == index
                  ? scheme.primary
                  : scheme.onSurfaceVariant.withValues(alpha: 0.28),
            ),
          ),
      ],
    );
  }
}
