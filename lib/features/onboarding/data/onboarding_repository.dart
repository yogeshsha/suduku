import 'package:shared_preferences/shared_preferences.dart';

/// Persists whether the premium character-led onboarding has been completed.
class OnboardingRepository {
  OnboardingRepository._(this._prefs, this._completed);

  static const _completedKey = 'sudoku_premium_onboarding_completed_v1';

  final SharedPreferences _prefs;
  bool _completed;

  bool get completed => _completed;

  static Future<OnboardingRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    return OnboardingRepository._(prefs, prefs.getBool(_completedKey) ?? false);
  }

  Future<void> markCompleted() async {
    _completed = true;
    await _prefs.setBool(_completedKey, true);
  }

  Future<void> reset() async {
    _completed = false;
    await _prefs.setBool(_completedKey, false);
  }
}
