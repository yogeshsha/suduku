import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suduko/features/onboarding/presentation/onboarding_page.dart';
import 'package:suduko/features/profile/presentation/profile_page.dart';
import 'package:suduko/features/sudoku/presentation/pages/gameplay_settings_page.dart';
import 'package:suduko/features/sudoku/presentation/pages/sudoku_history_page.dart';
import 'package:suduko/features/sudoku/presentation/pages/sudoku_home_page.dart';
import 'package:suduko/features/sudoku/presentation/pages/sudoku_stats_page.dart';

import 'support/premium_harness.dart';

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('onboarding renders and advances on phone and tablet sizes', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create();
    await _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(harness.wrapPage(const OnboardingPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Sudoku, reimagined in 3D'), findsOneWidget);
    expect(find.text("Let's play"), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('A coach that explains every move'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Your premium puzzle lounge'), findsOneWidget);
    expect(find.text("Let's play"), findsOneWidget);

    // Landscape/tablet layout should not overflow either.
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('home dashboard renders across sizes with seeded stats', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(
      onboardingCompleted: true,
      records: [
        winningRecord(id: 'a', durationMs: 85000, completedAtEpochMs: 3),
        winningRecord(
          id: 'b',
          durationMs: 125000,
          completedAtEpochMs: 2,
          difficultyKey: 'easy',
          dimension: 4,
        ),
      ],
    );
    for (final size in const [Size(360, 640), Size(1024, 768)]) {
      await _setSize(tester, size);
      await tester.pumpWidget(harness.wrapPage(const SudokuHomePage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'home at $size');
      expect(find.text('Grid size'), findsOneWidget);
      expect(find.text('Difficulty'), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Trophy Room'), findsOneWidget);
      expect(find.text('Cubby Pro & features'), findsOneWidget);
    }
    // Switching difficulty animates a gradient + glow shadow between states;
    // this must not trip BoxShadow's non-negative blur assertion.
    await tester.tap(find.textContaining('Sprout'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('Explorer'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('home grids do not inherit extra status-bar padding', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(onboardingCompleted: true);
    await _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(
      harness.wrapPage(
        const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 48, bottom: 24),
          ),
          child: SudokuHomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final headerBottom = tester.getBottomLeft(find.text('Grid size')).dy;
    final gridTop = tester.getTopLeft(find.byType(GridView).first).dy;
    expect(gridTop - headerBottom, lessThan(40));
  });

  testWidgets('profile shows name, stats, achievements and 3D showcase', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(
      onboardingCompleted: true,
      displayName: 'Ada',
      records: [
        winningRecord(id: 'a', durationMs: 65000, completedAtEpochMs: 5),
        winningRecord(id: 'b', durationMs: 72000, completedAtEpochMs: 4),
        winningRecord(id: 'c', durationMs: 95000, completedAtEpochMs: 3),
      ],
    );
    await _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(harness.wrapPage(const ProfilePage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Wins'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Achievements'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('3-streak'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Cubby Tile in 3D'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cubby Tile in 3D'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Rate on Play Store'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rate on Play Store'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Replay Cubby tour'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Replay Cubby tour'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile shows an empty state when no history exists', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(onboardingCompleted: true);
    await _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(harness.wrapPage(const ProfilePage()));
    await tester.pumpAndSettle();
    expect(find.text('Your trophy shelf is waiting'), findsOneWidget);
    expect(find.text('Start playing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first-run app routes through onboarding to home and profile', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(onboardingCompleted: false);
    await _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(harness.buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Sudoku, reimagined in 3D'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Grid size'), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Your trophy shelf is waiting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completed onboarding launches straight into the dashboard', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(onboardingCompleted: true);
    await _setSize(tester, const Size(412, 915));
    await tester.pumpWidget(harness.buildApp());
    await tester.pumpAndSettle();
    expect(find.text('Grid size'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats, history and settings render across phone and tablet', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(
      onboardingCompleted: true,
      records: [
        winningRecord(id: 'a', durationMs: 61000, completedAtEpochMs: 9),
        winningRecord(
          id: 'b',
          durationMs: 144000,
          completedAtEpochMs: 8,
          difficultyKey: 'expert',
          dimension: 12,
        ),
      ],
    );
    final pages = <Widget>[
      const SudokuStatsPage(),
      const SudokuHistoryPage(),
      const GameplaySettingsPage(),
    ];
    for (final size in const [Size(360, 640), Size(1024, 768)]) {
      await _setSize(tester, size);
      for (final page in pages) {
        await tester.pumpWidget(harness.wrapPage(page));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${page.runtimeType} at $size',
        );
        if (page is GameplaySettingsPage) {
          expect(
            tester.getSize(find.text('System')).height,
            lessThan(32),
            reason: 'System label should stay on one line at $size',
          );
        }
      }
    }
  });

  testWidgets('premium screens render in dark mode without errors', (
    tester,
  ) async {
    final harness = await PremiumTestHarness.create(
      onboardingCompleted: true,
      displayName: 'Nova',
      records: [winningRecord(id: 'a', durationMs: 80000)],
    );
    await _setSize(tester, const Size(390, 844));
    for (final page in const [SudokuHomePage(), ProfilePage()]) {
      await tester.pumpWidget(
        harness.wrapPage(page, themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
