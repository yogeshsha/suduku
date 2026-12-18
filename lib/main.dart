import 'package:flutter/material.dart';

import 'app.dart';
import 'features/premium/application/entitlement_controller.dart';
import 'settings/gameplay_settings.dart';
import 'theme/theme_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeSettings = ThemeSettings();
  final gameplaySettings = GameplaySettings();
  final entitlements = EntitlementController();
  await Future.wait([
    themeSettings.load(),
    gameplaySettings.load(),
    entitlements.load(),
  ]);
  runApp(
    SudokuApp(
      themeSettings: themeSettings,
      gameplaySettings: gameplaySettings,
      entitlements: entitlements,
    ),
  );
}
