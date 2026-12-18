import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/onboarding/data/onboarding_repository.dart';
import 'features/premium/application/entitlement_controller.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/sudoku/data/win_history_repository.dart';
import 'features/sudoku/domain/sudoku_stats.dart';
import 'features/sudoku/domain/sudoku_win_record.dart';
import 'settings/gameplay_settings.dart';
import 'theme/theme_settings.dart';

/// Existing ChangeNotifier controllers exposed through Riverpod so new
/// dashboard/profile/onboarding features can consume them while the legacy
/// InheritedWidget wrappers stay intact for existing screens and tests.
final themeSettingsProvider = Provider<ThemeSettings>(
  (ref) => throw UnimplementedError('themeSettingsProvider must be overridden'),
);

final gameplaySettingsProvider = Provider<GameplaySettings>(
  (ref) =>
      throw UnimplementedError('gameplaySettingsProvider must be overridden'),
);

final entitlementsProvider = Provider<EntitlementController>(
  (ref) => throw UnimplementedError('entitlementsProvider must be overridden'),
);

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) => throw UnimplementedError(
    'onboardingRepositoryProvider must be overridden',
  ),
);

/// Synchronous initial completion state, loaded before `runApp`.
final onboardingCompletedProvider = Provider<bool>(
  (ref) => ref.watch(onboardingRepositoryProvider).completed,
);

class OnboardingController extends Notifier<bool> {
  @override
  bool build() => ref.watch(onboardingCompletedProvider);

  Future<void> complete() async {
    if (state) return;
    state = true;
    await ref.read(onboardingRepositoryProvider).markCompleted();
  }

  Future<void> reset() async {
    state = false;
    await ref.read(onboardingRepositoryProvider).reset();
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, bool>(OnboardingController.new);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) =>
      throw UnimplementedError('profileRepositoryProvider must be overridden'),
);

class ProfileState {
  const ProfileState({required this.displayName});

  final String displayName;

  ProfileState copyWith({String? displayName}) =>
      ProfileState(displayName: displayName ?? this.displayName);
}

class ProfileController extends Notifier<ProfileState> {
  @override
  ProfileState build() => ProfileState(
    displayName: ref.watch(profileRepositoryProvider).displayName,
  );

  Future<void> updateDisplayName(String name) async {
    final saved = await ref
        .read(profileRepositoryProvider)
        .setDisplayName(name);
    state = state.copyWith(displayName: saved);
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);

final historyRecordsProvider = FutureProvider<List<SudokuWinRecord>>((
  ref,
) async {
  final repo = await WinHistoryRepository.instance();
  return repo.readAllSync();
});

final sudokuStatsProvider = FutureProvider<SudokuStatsSummary>((ref) async {
  final records = await ref.watch(historyRecordsProvider.future);
  return SudokuStatsCalculator.compute(records);
});
