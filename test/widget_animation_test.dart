import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suduko/features/premium/application/entitlement_controller.dart';
import 'package:suduko/features/premium/data/entitlement_repository.dart';
import 'package:suduko/features/premium/domain/feature_policy.dart';
import 'package:suduko/features/premium/domain/premium_feature.dart';
import 'package:suduko/features/premium/presentation/premium_features_page.dart';
import 'package:suduko/features/sudoku/presentation/widgets/number_pad.dart';
import 'package:suduko/features/sudoku/presentation/widgets/sudoku_grid.dart';

void main() {
  testWidgets('grid renders notes, highlights and hint/error transitions', (
    tester,
  ) async {
    Widget buildGrid({required int hintToken, Set<int> errors = const {}}) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 320,
              child: SudokuGrid(
                dimension: 4,
                boxRows: 2,
                boxCols: 2,
                valueAt: (r, c) => r == 0 && c == 0 ? 1 : 0,
                selectedRow: null,
                selectedCol: null,
                highlightDigit: null,
                isGiven: (r, c) => r == 0 && c == 0,
                onCellTap: (_, _) {},
                notesAt: (r, c) =>
                    r == 0 && c == 1 ? const {2, 3} : const <int>{},
                hintTargetCells: const {0},
                hintRelatedCells: const {1, 2},
                hintToken: hintToken,
                errorCellIndexes: errors,
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildGrid(hintToken: 1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Changing the hint token replays the highlight animation.
    await tester.pumpWidget(buildGrid(hintToken: 2));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Error state transitions settle cleanly too.
    await tester.pumpWidget(buildGrid(hintToken: 2, errors: {1}));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('number pad switches to pencil-mark copy in notes mode', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NumberPad(
            maxDigit: 4,
            notesMode: true,
            onDigit: taps.add,
            onErase: () {},
            onHint: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Pencil marks'), findsOneWidget);
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(taps, [2]);
  });

  testWidgets('premium hub shows configured access state offline', (
    tester,
  ) async {
    const policy = FeaturePolicy(premiumFeatures: {PremiumFeature.smartHints});
    final controller = EntitlementController(
      policy: policy,
      repository: InMemoryEntitlementRepository(),
    );
    await controller.load();
    await tester.pumpWidget(
      MaterialApp(
        home: InheritedEntitlements(
          notifier: controller,
          child: const PremiumFeaturesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cubby Pro'), findsOneWidget);
    expect(find.textContaining('configured as Cubby Pro'), findsOneWidget);
    expect(find.text('Smart hints'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Automatic notes'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Automatic notes'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Billing integration required'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Billing integration required'), findsOneWidget);
  });
}
