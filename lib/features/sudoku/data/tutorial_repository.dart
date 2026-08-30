import 'package:shared_preferences/shared_preferences.dart';

/// Tracks whether the new-player interactive walkthrough on the game page
/// has already been shown, so it only auto-starts once per install.
class TutorialRepository {
  TutorialRepository._(this._prefs);

  final SharedPreferences _prefs;

  static const _seenGameTutorialKey = 'sudoku_seen_game_tutorial_v1';

  static TutorialRepository? _instance;

  static Future<TutorialRepository> instance() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = TutorialRepository._(prefs);
    return _instance!;
  }

  bool get hasSeenGameTutorial => _prefs.getBool(_seenGameTutorialKey) ?? false;

  Future<void> markGameTutorialSeen() async {
    await _prefs.setBool(_seenGameTutorialKey, true);
  }
}
