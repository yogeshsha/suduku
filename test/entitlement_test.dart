import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suduko/features/premium/application/entitlement_controller.dart';
import 'package:suduko/features/premium/data/entitlement_repository.dart';
import 'package:suduko/features/premium/domain/feature_policy.dart';
import 'package:suduko/features/premium/domain/premium_feature.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default policy makes every feature free', () async {
    final controller = EntitlementController(
      repository: InMemoryEntitlementRepository(),
    );
    await controller.load();
    expect(controller.premiumActive, isFalse);
    expect(controller.billingConfigured, isFalse);
    for (final feature in PremiumFeature.values) {
      expect(controller.isPremiumFeature(feature), isFalse);
      expect(controller.isUnlocked(feature), isTrue);
    }
  });

  test('premium features unlock only with a verified entitlement', () async {
    const policy = FeaturePolicy(
      premiumFeatures: {PremiumFeature.smartHints, PremiumFeature.autoNotes},
    );
    final repo = InMemoryEntitlementRepository();
    final controller = EntitlementController(policy: policy, repository: repo);
    await controller.load();

    expect(controller.isPremiumFeature(PremiumFeature.smartHints), isTrue);
    expect(controller.isUnlocked(PremiumFeature.smartHints), isFalse);
    expect(controller.isUnlocked(PremiumFeature.autoNotes), isFalse);
    // Features outside the policy remain free.
    expect(controller.isUnlocked(PremiumFeature.advancedStatistics), isTrue);

    await controller.applyVerifiedStoreEntitlement(active: true);
    expect(controller.premiumActive, isTrue);
    expect(controller.isUnlocked(PremiumFeature.smartHints), isTrue);
    expect(await repo.readPremiumActive(), isTrue);

    // A fresh controller loads the persisted verified state (offline restore).
    final restored = EntitlementController(policy: policy, repository: repo);
    await restored.load();
    expect(restored.premiumActive, isTrue);
    expect(restored.isUnlocked(PremiumFeature.autoNotes), isTrue);

    await controller.applyVerifiedStoreEntitlement(active: false);
    expect(controller.isUnlocked(PremiumFeature.smartHints), isFalse);
    expect(await repo.readPremiumActive(), isFalse);
  });

  test('shared preferences repository persists the entitlement flag', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = SharedPreferencesEntitlementRepository();
    expect(await repo.readPremiumActive(), isFalse);
    await repo.writePremiumActive(true);
    expect(await repo.readPremiumActive(), isTrue);
    // A second repository instance reads the same local flag.
    final another = SharedPreferencesEntitlementRepository();
    expect(await another.readPremiumActive(), isTrue);
    await another.writePremiumActive(false);
    expect(await repo.readPremiumActive(), isFalse);
  });
}
