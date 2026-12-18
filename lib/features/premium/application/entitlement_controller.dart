import 'package:flutter/widgets.dart';

import '../data/entitlement_repository.dart';
import '../domain/feature_policy.dart';
import '../domain/premium_feature.dart';

/// Single source of truth for premium access.
///
/// Entitlements are resolved as `free feature OR verified premium active`.
/// The controller never simulates a purchase: only a verified billing or
/// restore adapter should call [applyVerifiedStoreEntitlement]. Until billing
/// is integrated, the default [FeaturePolicy] keeps every feature free and
/// all gameplay stays offline.
class EntitlementController extends ChangeNotifier {
  EntitlementController({
    FeaturePolicy policy = FeaturePolicy.defaults,
    EntitlementRepository? repository,
  }) : _policy = policy,
       _repository = repository ?? SharedPreferencesEntitlementRepository();

  final FeaturePolicy _policy;
  final EntitlementRepository _repository;

  bool _premiumActive = false;
  bool _loaded = false;

  bool get premiumActive => _premiumActive;
  bool get loaded => _loaded;
  FeaturePolicy get policy => _policy;

  /// Billing is intentionally not wired into this project.
  bool get billingConfigured => false;

  bool isPremiumFeature(PremiumFeature feature) => _policy.isPremium(feature);

  bool isUnlocked(PremiumFeature feature) =>
      !_policy.isPremium(feature) || _premiumActive;

  Future<void> load() async {
    _premiumActive = await _repository.readPremiumActive();
    _loaded = true;
    notifyListeners();
  }

  /// Called by a verified store/billing adapter only.
  ///
  /// Do not connect this to a local "unlock" button or a simulated purchase.
  /// The value is persisted so premium access remains available offline after
  /// a verified purchase or restore.
  Future<void> applyVerifiedStoreEntitlement({required bool active}) async {
    if (_premiumActive == active) return;
    _premiumActive = active;
    notifyListeners();
    await _repository.writePremiumActive(active);
  }

  /// Re-reads the last verified entitlement state (for example after a store
  /// restore check or app restart).
  Future<void> refresh() async {
    final next = await _repository.readPremiumActive();
    if (_premiumActive == next) return;
    _premiumActive = next;
    notifyListeners();
  }
}

/// Exposes [EntitlementController] to the widget tree.
class InheritedEntitlements extends InheritedNotifier<EntitlementController> {
  const InheritedEntitlements({
    super.key,
    required EntitlementController super.notifier,
    required super.child,
  });

  static EntitlementController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<InheritedEntitlements>();
    assert(scope != null, 'InheritedEntitlements not found');
    return scope!.notifier!;
  }
}
