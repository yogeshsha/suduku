import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'app_providers.dart';
import 'features/onboarding/data/onboarding_repository.dart';
import 'features/premium/application/entitlement_controller.dart';
import 'features/profile/data/profile_repository.dart';
import 'settings/gameplay_settings.dart';
import 'theme/theme_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeSettings = ThemeSettings();
  final gameplaySettings = GameplaySettings();
  final entitlements = EntitlementController();
  final onboardingFuture = OnboardingRepository.create();
  final profileFuture = ProfileRepository.create();
  await Future.wait([
    themeSettings.load(),
    gameplaySettings.load(),
    entitlements.load(),
  ]);
  final onboarding = await onboardingFuture;
  final profile = await profileFuture;

  runApp(
    ProviderScope(
      overrides: [
        themeSettingsProvider.overrideWithValue(themeSettings),
        gameplaySettingsProvider.overrideWithValue(gameplaySettings),
        entitlementsProvider.overrideWithValue(entitlements),
        onboardingRepositoryProvider.overrideWithValue(onboarding),
        profileRepositoryProvider.overrideWithValue(profile),
      ],
      child: const SudokuApp(),
    ),
  );
}
