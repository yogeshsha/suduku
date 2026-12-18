import 'package:flutter/foundation.dart';

import '../../domain/ai/sudoku_ai_decision.dart';
import '../../domain/ai/sudoku_ai_state.dart';
import '../services/jev_service.dart';

/// Sudoku-specific Jev questions. Builds the `questions` payload for each of
/// the three features and parses the typed decision back out.
///
/// Every method swallows [JevException] (and any other failure) and returns
/// `null` — the AI controller decides what "no answer" means for gameplay.
/// This repository never throws.
class SudokuAiRepository {
  SudokuAiRepository({JevService? service}) : _service = service ?? JevService();

  final JevService _service;

  Future<StuckDecision?> detectStuck(SudokuAiState state) async {
    try {
      final answers = await _service.ask(
        state: state.toJson(),
        questions: {
          'is_stuck': {
            'type': 'noul',
            'instructions':
                'Is this Sudoku player currently stuck or struggling, based '
                'on their recent mistakes, hint usage, and lack of progress?',
            'criteria': {
              'true': 'Behavior indicates the player is stuck and could use '
                  'help (repeated mistakes, hints already used, little '
                  'progress for the elapsed time).',
              'false': 'The player is making steady progress with few '
                  'mistakes.',
            },
          },
        },
      );
      final answer = answers['is_stuck'];
      if (answer is! Map<String, dynamic>) return null;
      final decision = StuckDecision.fromAnswer(answer);
      _log(
        'detectStuck → isStuck=${decision.isStuck} '
        '(probability=${decision.probability.toStringAsFixed(2)})',
      );
      return decision;
    } catch (e) {
      _logFailure('detectStuck', e);
      return null;
    }
  }

  Future<SmartHintDecision?> chooseHintType(
    SudokuAiState state, {
    Duration? timeout,
  }) async {
    try {
      final answers = await _service.ask(
        state: state.toJson(),
        timeout: timeout,
        questions: {
          'hint_type': {
            'type': 'choice',
            'instructions':
                'The player asked for a hint on this Sudoku puzzle. Choose '
                'the lightest level of assistance that fits their current '
                'behavior — do not over-help a player who is doing fine.',
            'criteria': {
              'none': 'Player does not really need assistance right now.',
              'subtle': 'Give a very small directional nudge only.',
              'logic': 'Explain which Sudoku concept/technique to look for.',
              'elimination': 'Point toward candidate elimination in a row, '
                  'column, or box.',
              'cell': 'Identify a specific cell worth inspecting.',
              'reveal': 'The player is struggling enough that revealing a '
                  'value is appropriate.',
            },
          },
        },
      );
      final answer = answers['hint_type'];
      if (answer is! Map<String, dynamic>) return null;
      final decision = SmartHintDecision.fromAnswer(answer);
      _log(
        'chooseHintType → ${decision.type.name} '
        '(confidence=${decision.confidence.toStringAsFixed(2)})',
      );
      return decision;
    } catch (e) {
      _logFailure('chooseHintType', e);
      return null;
    }
  }

  Future<DifficultyDecision?> adjustDifficulty(SudokuAiState state) async {
    try {
      final answers = await _service.ask(
        state: state.toJson(),
        questions: {
          'difficulty_adjustment': {
            'type': 'choice',
            'instructions':
                'This player just finished a Sudoku puzzle. Based on how the '
                'puzzle went, should the next puzzle be easier, the same, or '
                'harder?',
            'criteria': {
              'easier': 'They struggled: many mistakes, many hints, or a '
                  'long completion time for the difficulty.',
              'same': 'Performance was roughly in line with expectations for '
                  'the difficulty.',
              'harder': 'They finished quickly and cleanly with few mistakes '
                  'or hints.',
            },
          },
        },
      );
      final answer = answers['difficulty_adjustment'];
      if (answer is! Map<String, dynamic>) return null;
      final decision = DifficultyDecision.fromAnswer(answer);
      _log(
        'adjustDifficulty → ${decision.adjustment.name} '
        '(confidence=${decision.confidence.toStringAsFixed(2)})',
      );
      return decision;
    } catch (e) {
      _logFailure('adjustDifficulty', e);
      return null;
    }
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[JevRepository] $message');
    }
  }

  void _logFailure(String feature, Object error) {
    if (kDebugMode) {
      debugPrint('[JevRepository] $feature failed, continuing without AI: $error');
    }
  }

  void dispose() => _service.dispose();
}
