import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Spacing scale used across the premium UI. Keeping these as named tokens
/// instead of ad-hoc numbers keeps dense puzzle controls and spacious
/// dashboards visually consistent.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
  static const double xxxl = 36;
  static const double huge = 48;
}

/// Corner radii for glass cards, floating tiles, sheets and pills.
class AppRadii {
  const AppRadii._();

  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double xxl = 34;
  static const double pill = 999;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Motion durations and curves shared by interactive premium widgets.
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration quick = Duration(milliseconds: 240);
  static const Duration medium = Duration(milliseconds: 420);
  static const Duration slow = Duration(milliseconds: 700);

  static const Curve emphasized = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;
}

/// Responsive breakpoints and layout helpers.
class AppBreakpoints {
  const AppBreakpoints._();

  static const double compact = 600;
  static const double medium = 900;
  static const double expanded = 1200;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compact;

  static bool isMediumOrLarger(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= compact;

  /// Maximum content width so large tablets and landscape phones keep a
  /// readable, centered dashboard instead of stretching controls edge-to-edge.
  static double contentMaxWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= expanded) return 1040;
    if (width >= medium) return 860;
    return 680;
  }

  static int gridColumns(
    BuildContext context, {
    int compactColumns = 2,
    int wideColumns = 4,
    double breakpoint = 700,
  }) {
    return MediaQuery.sizeOf(context).width >= breakpoint
        ? wideColumns
        : compactColumns;
  }
}

/// Shadow recipes for depth without hard-coded blur values in pages.
class AppShadows {
  const AppShadows._();

  static List<BoxShadow> card(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.34 : 0.08),
        blurRadius: dark ? 26 : 24,
        offset: const Offset(0, 12),
        spreadRadius: -4,
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.18 : 0.04),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
    ];
  }

  static List<BoxShadow> floating(ColorScheme scheme, {Color? glow}) {
    return [
      ...card(scheme),
      if (glow != null)
        BoxShadow(
          color: glow.withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.34 : 0.24,
          ),
          blurRadius: 32,
          offset: const Offset(0, 16),
          spreadRadius: -8,
        ),
    ];
  }

  static List<BoxShadow> buttonGlow(Color glow) {
    return [
      BoxShadow(
        color: glow.withValues(alpha: 0.42),
        blurRadius: 22,
        offset: const Offset(0, 10),
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.14),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
    ];
  }
}

/// Runtime motion/platform guards.
///
/// Widget tests run with repeating animations and native platform views
/// disabled so `pumpAndSettle` stays deterministic; the same guards keep the
/// Rive and 3D viewers off desktop hosts where their native libraries aren't
/// bundled. Real Android/iOS builds get the full experience.
class MotionConfig {
  const MotionConfig._();

  static const bool _compiledForTest = bool.fromEnvironment('FLUTTER_TEST');

  static bool get isTest {
    if (_compiledForTest) return true;
    if (kIsWeb) return false;
    return Platform.environment['FLUTTER_TEST'] == 'true';
  }

  static bool get animationsEnabled => !isTest;

  static bool get supportsNative3D {
    if (isTest || kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static bool get supportsRive {
    if (isTest || kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }
}

/// Convenience accessors for the existing theme's game palette and tokens.
extension DesignContextX on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  EdgeInsets get pagePadding => const EdgeInsets.symmetric(
    horizontal: AppSpacing.xl,
    vertical: AppSpacing.lg,
  );
}
