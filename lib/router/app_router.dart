import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_providers.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/premium/presentation/premium_features_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/sudoku/domain/game_difficulty.dart';
import '../features/sudoku/domain/sudoku_board_size.dart';
import '../features/sudoku/domain/sudoku_saved_game.dart';
import '../features/sudoku/presentation/pages/gameplay_settings_page.dart';
import '../features/sudoku/presentation/pages/sudoku_game_page.dart';
import '../features/sudoku/presentation/pages/sudoku_history_page.dart';
import '../features/sudoku/presentation/pages/sudoku_home_page.dart';
import '../features/sudoku/presentation/pages/sudoku_stats_page.dart';
import '../route_observer.dart';

/// Typed payload passed through GoRouter's `extra` when pushing `/play`.
class PlayRouteArgs {
  const PlayRouteArgs({
    this.difficulty = GameDifficulty.medium,
    this.boardSize = SudokuBoardSize.dim9,
    this.customClueTarget,
    this.resumeData,
  });

  final GameDifficulty difficulty;
  final SudokuBoardSize boardSize;
  final int? customClueTarget;
  final SudokuSavedGame? resumeData;
}

final _rootNavigatorKey = GlobalKey<NavigatorState>();

CustomTransitionPage<void> _slideFadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.05, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final onboardingDone = ref.read(onboardingControllerProvider);

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboardingDone ? '/' : '/onboarding',
    observers: [appRouteObserver],
    routes: [
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _slideFadePage(
          state,
          OnboardingPage(isReplay: state.uri.queryParameters['replay'] == '1'),
        ),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const SudokuHomePage(),
        ),
      ),
      GoRoute(
        path: '/play',
        pageBuilder: (context, state) {
          final extra = state.extra;
          final args = extra is PlayRouteArgs ? extra : const PlayRouteArgs();
          final page = args.resumeData != null
              ? SudokuGamePage.resuming(args.resumeData!)
              : SudokuGamePage(
                  difficulty: args.difficulty,
                  boardSize: args.boardSize,
                  customClueTarget: args.customClueTarget,
                );
          return _slideFadePage(state, page);
        },
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) =>
            _slideFadePage(state, const SudokuHistoryPage()),
      ),
      GoRoute(
        path: '/stats',
        pageBuilder: (context, state) =>
            _slideFadePage(state, const SudokuStatsPage()),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) =>
            _slideFadePage(state, const GameplaySettingsPage()),
      ),
      GoRoute(
        path: '/premium',
        pageBuilder: (context, state) =>
            _slideFadePage(state, const PremiumFeaturesPage()),
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (context, state) =>
            _slideFadePage(state, const ProfilePage()),
      ),
    ],
    errorBuilder: (context, state) => const SudokuHomePage(),
  );

  ref.onDispose(router.dispose);
  return router;
});
