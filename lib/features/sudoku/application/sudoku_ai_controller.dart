import 'package:flutter/foundation.dart';

import '../data/repositories/sudoku_ai_repository.dart';
import '../data/services/jev_config.dart';
import '../domain/ai/sudoku_ai_decision.dart';
import '../domain/ai/sudoku_ai_state.dart';

enum AiRequestStatus { idle, loading, success, error }

/// Thin gameplay-facing wrapper around [SudokuAiRepository] that adds the
/// triggering policy the integration spec calls for: a shared cooldown
/// across all three features, no overlapping requests, and a status stream
/// that never blocks or fails gameplay.
///
/// This intentionally is NOT a Riverpod provider: the rest of the app
/// (`SudokuGameController`) is a plain `ChangeNotifier` owned per-page, so
/// this controller follows the same pattern instead of introducing a second
/// state-management approach.
class SudokuAiController extends ChangeNotifier {
  /// [configured] defaults to [JevConfig.isConfigured]; tests override it
  /// directly instead of depending on `--dart-define` being set for the
  /// test runner.
  SudokuAiController({SudokuAiRepository? repository, bool? configured})
    : _repository = repository ?? SudokuAiRepository(),
      _configured = configured ?? JevConfig.isConfigured;

  final SudokuAiRepository _repository;
  final bool _configured;

  DateTime? _lastRequestAt;
  bool _requestInFlight = false;

  /// Separate from [notifyListeners] so a loading/error blip doesn't force a
  /// rebuild of the board — mirrors [SudokuGameController.elapsedLabelNotifier].
  final ValueNotifier<AiRequestStatus> statusNotifier = ValueNotifier(
    AiRequestStatus.idle,
  );

  /// Flips true when Feature A decides the player looks stuck, so the UI can
  /// offer (not force) a smart hint. Reset on every new game.
  final ValueNotifier<bool> smartHintAvailableNotifier = ValueNotifier(false);

  bool get isConfigured => _configured;

  bool get _cooledDown {
    final last = _lastRequestAt;
    if (last == null) return true;
    return DateTime.now().difference(last) >= JevConfig.minRequestCooldown;
  }

  void resetForNewGame() {
    smartHintAvailableNotifier.value = false;
  }

  /// Feature A. Ambient/periodic — only actually calls Jev when configured,
  /// not already in flight, and past the shared cooldown. Safe to call
  /// often; most calls will just no-op.
  Future<void> checkIfStuck(SudokuAiState state) async {
    if (!isConfigured) {
      _log('checkIfStuck skipped: JEV_API_KEY not configured');
      return;
    }
    if (_requestInFlight) {
      _log('checkIfStuck skipped: another Jev request is already in flight');
      return;
    }
    if (!_cooledDown) {
      _log('checkIfStuck skipped: still within ${JevConfig.minRequestCooldown} cooldown');
      return;
    }
    _requestInFlight = true;
    _lastRequestAt = DateTime.now();
    statusNotifier.value = AiRequestStatus.loading;
    try {
      final decision = await _repository.detectStuck(state);
      if (decision == null) {
        statusNotifier.value = AiRequestStatus.error;
        return;
      }
      statusNotifier.value = AiRequestStatus.success;
      if (decision.isStuck) {
        _log('player flagged as stuck → offering a smart hint');
        smartHintAvailableNotifier.value = true;
      }
    } finally {
      _requestInFlight = false;
    }
  }

  /// Feature B. Triggered explicitly by the Hint button. Always resolves —
  /// falls back to [SmartHintDecision.fallbackReveal] (today's existing
  /// direct-reveal behavior) if Jev is unavailable, mid-cooldown, or errors,
  /// so the button never feels broken.
  Future<SmartHintDecision> resolveHintType(SudokuAiState state) async {
    smartHintAvailableNotifier.value = false;
    if (!isConfigured) {
      _log('resolveHintType: JEV_API_KEY not configured, falling back to reveal');
      return SmartHintDecision.fallbackReveal;
    }
    if (_requestInFlight) {
      _log('resolveHintType: request already in flight, falling back to reveal');
      return SmartHintDecision.fallbackReveal;
    }
    _requestInFlight = true;
    _lastRequestAt = DateTime.now();
    statusNotifier.value = AiRequestStatus.loading;
    try {
      final decision = await _repository.chooseHintType(
        state,
        timeout: JevConfig.interactiveRequestTimeout,
      );
      statusNotifier.value = decision == null
          ? AiRequestStatus.error
          : AiRequestStatus.success;
      return decision ?? SmartHintDecision.fallbackReveal;
    } finally {
      _requestInFlight = false;
    }
  }

  /// Feature C. Triggered once per finished puzzle (win or loss), before the
  /// next puzzle is generated. Falls back to "same" difficulty.
  Future<DifficultyDecision> resolveDifficultyAdjustment(
    SudokuAiState state,
  ) async {
    if (!isConfigured) {
      _log('resolveDifficultyAdjustment: JEV_API_KEY not configured, falling back to same');
      return DifficultyDecision.fallbackSame;
    }
    if (_requestInFlight) {
      _log('resolveDifficultyAdjustment: request already in flight, falling back to same');
      return DifficultyDecision.fallbackSame;
    }
    _requestInFlight = true;
    _lastRequestAt = DateTime.now();
    statusNotifier.value = AiRequestStatus.loading;
    try {
      final decision = await _repository.adjustDifficulty(state);
      statusNotifier.value = decision == null
          ? AiRequestStatus.error
          : AiRequestStatus.success;
      return decision ?? DifficultyDecision.fallbackSame;
    } finally {
      _requestInFlight = false;
    }
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[JevController] $message');
    }
  }

  @override
  void dispose() {
    statusNotifier.dispose();
    smartHintAvailableNotifier.dispose();
    _repository.dispose();
    super.dispose();
  }
}
