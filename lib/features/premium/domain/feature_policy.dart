import 'premium_feature.dart';

/// Maps capabilities to free or premium access.
///
/// Change [defaults] (or pass a custom policy to `EntitlementController`) to
/// decide which features require a verified premium entitlement. Keep this
/// configuration separate from widgets so product decisions do not leak into
/// UI code.
class FeaturePolicy {
  const FeaturePolicy({this.premiumFeatures = const <PremiumFeature>{}});

  final Set<PremiumFeature> premiumFeatures;

  bool isPremium(PremiumFeature feature) => premiumFeatures.contains(feature);

  /// Current product configuration: every feature is free out of the box.
  ///
  /// Example of marking features premium:
  /// `FeaturePolicy(premiumFeatures: {PremiumFeature.smartHints, ...})`.
  /// Gating works immediately; see `SUDOKU_PREMIUM_REA_ANALYSIS.md` for the
  /// billing adapter integration needed before shipping paid access.
  static const FeaturePolicy defaults = FeaturePolicy();

  static const FeaturePolicy allFree = FeaturePolicy();
}
