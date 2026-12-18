import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_providers.dart';
import 'features/premium/application/entitlement_controller.dart';
import 'router/app_router.dart';
import 'settings/gameplay_settings.dart';
import 'theme/app_theme.dart';
import 'theme/theme_settings.dart';

class SudokuApp extends ConsumerWidget {
  const SudokuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSettings = ref.watch(themeSettingsProvider);
    final gameplaySettings = ref.watch(gameplaySettingsProvider);
    final entitlements = ref.watch(entitlementsProvider);
    final router = ref.watch(routerProvider);

    return ListenableBuilder(
      listenable: Listenable.merge([
        themeSettings,
        gameplaySettings,
        entitlements,
      ]),
      builder: (context, _) {
        return MaterialApp.router(
          title: 'Sudoku',
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: themeSettings.themeMode,
          builder: (context, child) {
            return InheritedThemeSettings(
              notifier: themeSettings,
              child: InheritedGameplaySettings(
                notifier: gameplaySettings,
                child: InheritedEntitlements(
                  notifier: entitlements,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
