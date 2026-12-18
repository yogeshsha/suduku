import 'package:shared_preferences/shared_preferences.dart';

/// Local, offline player profile (display name shown on the profile screen).
class ProfileRepository {
  ProfileRepository._(this._prefs, this._displayName);

  static const _nameKey = 'sudoku_profile_display_name_v1';
  static const defaultName = 'Puzzler';
  static const maxNameLength = 24;

  final SharedPreferences _prefs;
  String _displayName;

  String get displayName => _displayName;

  static Future<ProfileRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_nameKey)?.trim();
    final name = (stored == null || stored.isEmpty) ? defaultName : stored;
    return ProfileRepository._(prefs, name);
  }

  Future<String> setDisplayName(String raw) async {
    final trimmed = raw.trim();
    final next = trimmed.isEmpty
        ? defaultName
        : (trimmed.length > maxNameLength
              ? trimmed.substring(0, maxNameLength)
              : trimmed);
    _displayName = next;
    await _prefs.setString(_nameKey, next);
    return next;
  }
}
