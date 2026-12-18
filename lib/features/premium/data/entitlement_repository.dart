import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence boundary for the verified premium entitlement flag.
///
/// A real billing adapter should only call
/// `EntitlementController.applyVerifiedStoreEntitlement` after the store
/// confirms a purchase or restore.
abstract interface class EntitlementRepository {
  Future<bool> readPremiumActive();

  Future<void> writePremiumActive(bool active);
}

class SharedPreferencesEntitlementRepository implements EntitlementRepository {
  SharedPreferencesEntitlementRepository({this.storageKey = defaultKey});

  static const String defaultKey = 'premium_entitlement_active_v1';

  final String storageKey;

  @override
  Future<bool> readPremiumActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(storageKey) ?? false;
  }

  @override
  Future<void> writePremiumActive(bool active) async {
    final prefs = await SharedPreferences.getInstance();
    if (active) {
      await prefs.setBool(storageKey, true);
    } else {
      await prefs.remove(storageKey);
    }
  }
}

/// Simple in-memory repository for tests and previews.
class InMemoryEntitlementRepository implements EntitlementRepository {
  InMemoryEntitlementRepository({bool premiumActive = false})
    : _premiumActive = premiumActive;

  bool _premiumActive;

  @override
  Future<bool> readPremiumActive() async => _premiumActive;

  @override
  Future<void> writePremiumActive(bool active) async {
    _premiumActive = active;
  }
}
