/// Typed decisions parsed out of Jev `answers`. Every parser is defensive:
/// an unexpected choice, a missing field, or an out-of-range probability
/// falls back to the safest default instead of throwing, because gameplay
/// must never depend on Jev being available or well-formed.
library;

/// Feature A — is the player currently stuck or struggling?
class StuckDecision {
  const StuckDecision({required this.isStuck, required this.probability});

  final bool isStuck;

  /// 0..1, near 1 = confidently stuck.
  final double probability;

  factory StuckDecision.fromAnswer(Map<String, dynamic> answer) {
    final raw = answer['noul'];
    final p = (raw is num && raw.isFinite) ? raw.toDouble().clamp(0.0, 1.0) : 0.0;
    return StuckDecision(isStuck: p >= 0.6, probability: p);
  }

  static const StuckDecision notStuck = StuckDecision(
    isStuck: false,
    probability: 0,
  );
}

/// Feature B — what level/type of assistance should the hint button give.
///
/// Jev only ever chooses the *level*; the Sudoku solver still computes the
/// mathematically correct value for [SmartHintType.reveal].
enum SmartHintType { none, subtle, logic, elimination, cell, reveal }

SmartHintType smartHintTypeFromWire(String? value) {
  for (final t in SmartHintType.values) {
    if (t.name == value) return t;
  }
  // Unknown/missing choice from Jev: fall back to the pre-existing
  // behavior (a direct reveal) rather than inventing a new UX state.
  return SmartHintType.reveal;
}

class SmartHintDecision {
  const SmartHintDecision({required this.type, required this.confidence});

  final SmartHintType type;
  final double confidence;

  factory SmartHintDecision.fromAnswer(Map<String, dynamic> answer) {
    final type = smartHintTypeFromWire(answer['choice'] as String?);
    final rawConfidence = answer['confidence'];
    final confidence = (rawConfidence is num && rawConfidence.isFinite)
        ? rawConfidence.toDouble().clamp(0.0, 1.0)
        : 0.0;
    return SmartHintDecision(type: type, confidence: confidence);
  }

  static const SmartHintDecision fallbackReveal = SmartHintDecision(
    type: SmartHintType.reveal,
    confidence: 0,
  );
}

/// Feature C — should the next generated puzzle be easier, the same, or
/// harder than the one just finished.
enum DifficultyAdjustment { easier, same, harder }

DifficultyAdjustment difficultyAdjustmentFromWire(String? value) {
  for (final v in DifficultyAdjustment.values) {
    if (v.name == value) return v;
  }
  return DifficultyAdjustment.same;
}

class DifficultyDecision {
  const DifficultyDecision({
    required this.adjustment,
    required this.confidence,
  });

  final DifficultyAdjustment adjustment;
  final double confidence;

  factory DifficultyDecision.fromAnswer(Map<String, dynamic> answer) {
    final adjustment = difficultyAdjustmentFromWire(
      answer['choice'] as String?,
    );
    final rawConfidence = answer['confidence'];
    final confidence = (rawConfidence is num && rawConfidence.isFinite)
        ? rawConfidence.toDouble().clamp(0.0, 1.0)
        : 0.0;
    return DifficultyDecision(adjustment: adjustment, confidence: confidence);
  }

  static const DifficultyDecision fallbackSame = DifficultyDecision(
    adjustment: DifficultyAdjustment.same,
    confidence: 0,
  );
}
