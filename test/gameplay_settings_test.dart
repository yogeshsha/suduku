import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suduko/settings/gameplay_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('loads safe defaults when nothing is stored', () async {
    final settings = GameplaySettings();
    await settings.load();
    expect(settings.autoNotes, isFalse);
    expect(settings.errorHighlighting, isTrue);
    expect(settings.strictMistakes, isFalse);
    expect(settings.customDifficultyEnabled, isFalse);
    expect(settings.customClues6, 24);
    expect(settings.customClues12, 96);
  });

  test('persists preferences and clamps custom clue counts', () async {
    final settings = GameplaySettings();
    await settings.load();
    await settings.setAutoNotes(true);
    await settings.setErrorHighlighting(false);
    await settings.setStrictMistakes(true);
    await settings.setCustomDifficultyEnabled(true);
    await settings.setCustomClues6(18);
    await settings.setCustomClues12(70);

    final restored = GameplaySettings();
    await restored.load();
    expect(restored.autoNotes, isTrue);
    expect(restored.errorHighlighting, isFalse);
    expect(restored.strictMistakes, isTrue);
    expect(restored.customDifficultyEnabled, isTrue);
    expect(restored.customClues6, 18);
    expect(restored.customClues12, 70);

    await restored.setCustomClues6(999);
    expect(restored.customClues6, GameplaySettings.maxClues6);
    await restored.setCustomClues6(-5);
    expect(restored.customClues6, GameplaySettings.minClues6);
    await restored.setCustomClues12(999);
    expect(restored.customClues12, GameplaySettings.maxClues12);
    await restored.setCustomClues12(0);
    expect(restored.customClues12, GameplaySettings.minClues12);
  });

  test('survives corrupt stored data', () async {
    SharedPreferences.setMockInitialValues({'gameplay_settings_v1': '{oops'});
    final settings = GameplaySettings();
    await settings.load();
    expect(settings.autoNotes, isFalse);
    expect(settings.errorHighlighting, isTrue);
  });
}
