import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKeyGameplay = 'gameplay_settings_v1';

/// User preferences that change how a puzzle is played.
///
/// Stored locally so every preference works offline and survives restarts.
class GameplaySettings extends ChangeNotifier {
  GameplaySettings();

  bool _autoNotes = false;
  bool _errorHighlighting = true;
  bool _strictMistakes = false;
  bool _customDifficultyEnabled = false;
  int _customClues6 = 24;
  int _customClues12 = 96;

  bool get autoNotes => _autoNotes;
  bool get errorHighlighting => _errorHighlighting;

  /// When true, locally valid digits that disagree with the stored solution
  /// also count as mistakes.
  bool get strictMistakes => _strictMistakes;

  bool get customDifficultyEnabled => _customDifficultyEnabled;
  int get customClues6 => _customClues6;
  int get customClues12 => _customClues12;

  static const int minClues6 = 12;
  static const int maxClues6 = 32;
  static const int minClues12 = 48;
  static const int maxClues12 = 132;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKeyGameplay);
    if (raw == null || raw.isEmpty) return;
    try {
      final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _autoNotes = json['autoNotes'] as bool? ?? _autoNotes;
      _errorHighlighting =
          json['errorHighlighting'] as bool? ?? _errorHighlighting;
      _strictMistakes = json['strictMistakes'] as bool? ?? _strictMistakes;
      _customDifficultyEnabled =
          json['customDifficultyEnabled'] as bool? ?? _customDifficultyEnabled;
      _customClues6 =
          (json['customClues6'] as num?)?.toInt().clamp(minClues6, maxClues6) ??
          _customClues6;
      _customClues12 =
          (json['customClues12'] as num?)?.toInt().clamp(
            minClues12,
            maxClues12,
          ) ??
          _customClues12;
    } catch (_) {
      // Ignore corrupt preferences and keep safe defaults.
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKeyGameplay,
      jsonEncode({
        'autoNotes': _autoNotes,
        'errorHighlighting': _errorHighlighting,
        'strictMistakes': _strictMistakes,
        'customDifficultyEnabled': _customDifficultyEnabled,
        'customClues6': _customClues6,
        'customClues12': _customClues12,
      }),
    );
  }

  Future<void> setAutoNotes(bool value) async {
    if (_autoNotes == value) return;
    _autoNotes = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setErrorHighlighting(bool value) async {
    if (_errorHighlighting == value) return;
    _errorHighlighting = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setStrictMistakes(bool value) async {
    if (_strictMistakes == value) return;
    _strictMistakes = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setCustomDifficultyEnabled(bool value) async {
    if (_customDifficultyEnabled == value) return;
    _customDifficultyEnabled = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setCustomClues6(int value) async {
    final next = value.clamp(minClues6, maxClues6);
    if (_customClues6 == next) return;
    _customClues6 = next;
    notifyListeners();
    await _persist();
  }

  Future<void> setCustomClues12(int value) async {
    final next = value.clamp(minClues12, maxClues12);
    if (_customClues12 == next) return;
    _customClues12 = next;
    notifyListeners();
    await _persist();
  }
}

/// Injected via [MaterialApp.builder] so every route can read gameplay
/// preferences without introducing a new state-management package.
class InheritedGameplaySettings extends InheritedNotifier<GameplaySettings> {
  const InheritedGameplaySettings({
    super.key,
    required GameplaySettings super.notifier,
    required super.child,
  });

  static GameplaySettings of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<InheritedGameplaySettings>();
    assert(scope != null, 'InheritedGameplaySettings not found');
    return scope!.notifier!;
  }
}
