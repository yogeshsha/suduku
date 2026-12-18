import 'package:flutter/material.dart';

import 'features/premium/application/entitlement_controller.dart';
import 'features/sudoku/presentation/pages/sudoku_home_page.dart';
import 'route_observer.dart';
import 'settings/gameplay_settings.dart';
import 'theme/app_theme.dart';
import 'theme/theme_settings.dart';

class SudokuApp extends StatelessWidget {
  const SudokuApp({
    super.key,
    required this.themeSettings,
    required this.gameplaySettings,
    required this.entitlements,
  });

  final ThemeSettings themeSettings;
  final GameplaySettings gameplaySettings;
  final EntitlementController entitlements;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        themeSettings,
        gameplaySettings,
        entitlements,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Sudoku',
          debugShowCheckedModeBanner: false,
          navigatorObservers: [appRouteObserver],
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
          home: const SudokuHomePage(),
        );
      },
    );
  }
}
