import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suduko/app.dart';
import 'package:suduko/app_providers.dart';
import 'package:suduko/features/onboarding/data/onboarding_repository.dart';
import 'package:suduko/features/premium/application/entitlement_controller.dart';
import 'package:suduko/features/profile/data/profile_repository.dart';
import 'package:suduko/features/sudoku/data/win_history_repository.dart';
import 'package:suduko/features/sudoku/domain/sudoku_win_record.dart';
import 'package:suduko/settings/gameplay_settings.dart';
import 'package:suduko/theme/app_theme.dart';
import 'package:suduko/theme/theme_settings.dart';

/// Builds the real app dependencies with mocked SharedPreferences for widget
/// tests covering onboarding, dashboard, profile and routing.
class PremiumTestHarness {
  PremiumTestHarness._({
    required this.themeSettings,
    required this.gameplaySettings,
    required this.entitlements,
    required this.onboarding,
    required this.profile,
  });

  final ThemeSettings themeSettings;
  final GameplaySettings gameplaySettings;
  final EntitlementController entitlements;
  final OnboardingRepository onboarding;
  final ProfileRepository profile;

  static Future<PremiumTestHarness> create({
    Map<String, Object> prefs = const {},
    bool onboardingCompleted = false,
    String displayName = ProfileRepository.defaultName,
    List<SudokuWinRecord> records = const [],
  }) async {
    SharedPreferences.setMockInitialValues({
      'sudoku_premium_onboarding_completed_v1': onboardingCompleted,
      'sudoku_profile_display_name_v1': displayName,
      ...prefs,
    });
    final themeSettings = ThemeSettings();
    final gameplaySettings = GameplaySettings();
    final entitlements = EntitlementController();
    await Future.wait([
      themeSettings.load(),
      gameplaySettings.load(),
      entitlements.load(),
    ]);
    final onboarding = await OnboardingRepository.create();
    final profile = await ProfileRepository.create();
    final history = await WinHistoryRepository.instance();
    await history.clearAll();
    for (final record in records) {
      await history.addRecord(record);
    }
    return PremiumTestHarness._(
      themeSettings: themeSettings,
      gameplaySettings: gameplaySettings,
      entitlements: entitlements,
      onboarding: onboarding,
      profile: profile,
    );
  }

  List<Override> get overrides => [
    themeSettingsProvider.overrideWithValue(themeSettings),
    gameplaySettingsProvider.overrideWithValue(gameplaySettings),
    entitlementsProvider.overrideWithValue(entitlements),
    onboardingRepositoryProvider.overrideWithValue(onboarding),
    profileRepositoryProvider.overrideWithValue(profile),
  ];

  /// Wraps a single page with the theme + inherited settings it expects.
  Widget wrapPage(Widget page, {ThemeMode themeMode = ThemeMode.light}) {
    return ProviderScope(
      overrides: overrides,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          themeSettings,
          gameplaySettings,
          entitlements,
        ]),
        builder: (context, _) {
          return MaterialApp(
            theme: buildLightTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: themeMode,
            home: InheritedThemeSettings(
              notifier: themeSettings,
              child: InheritedGameplaySettings(
                notifier: gameplaySettings,
                child: InheritedEntitlements(
                  notifier: entitlements,
                  child: page,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Full app (GoRouter + Riverpod + Inherited wrappers).
  Widget buildApp() {
    return ProviderScope(overrides: overrides, child: const SudokuApp());
  }
}

SudokuWinRecord winningRecord({
  required String id,
  int durationMs = 92000,
  String difficultyKey = 'medium',
  int dimension = 9,
  int completedAtEpochMs = 1700000000000,
}) {
  return SudokuWinRecord(
    id: id,
    completedAtEpochMs: completedAtEpochMs,
    durationMs: durationMs,
    difficultyKey: difficultyKey,
    mistakes: 0,
    hintsUsed: 0,
    outcomeKey: 'win',
    dimension: dimension,
  );
}
