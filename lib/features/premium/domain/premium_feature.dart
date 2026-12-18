/// Features that can be configured as free or premium through
/// [FeaturePolicy]. The enum is the single list of entitlement-gated
/// capabilities used by the UI and tests.
enum PremiumFeature {
  smartHints(
    'Smart hints',
    'Technique-based next-move suggestions with step-by-step reasoning.',
    'Assistance',
  ),
  techniqueCoach(
    'Technique coach',
    'Highlights the pattern on the board and explains each deduction.',
    'Assistance',
  ),
  solutionPreview(
    'Solution preview',
    'Preview the completed grid or fill it in from the solution.',
    'Assistance',
  ),
  autoNotes(
    'Automatic notes',
    'Keeps candidate pencil marks up to date after every move.',
    'Gameplay',
  ),
  undoRedo(
    'Undo & redo',
    'Step backward and forward through your moves and pencil marks.',
    'Gameplay',
  ),
  mistakeAnalysis(
    'Mistake analysis',
    'Explains exactly which row, column or box conflicts with a move.',
    'Gameplay',
  ),
  errorHighlighting(
    'Error highlighting',
    'Marks conflicting cells on the board when a move breaks a rule.',
    'Gameplay',
  ),
  customDifficulty(
    'Custom difficulty',
    'Choose your own clue count for 6×6 and 12×12 puzzles.',
    'Gameplay',
  ),
  advancedStatistics(
    'Advanced statistics',
    'Win rate, streaks, best times and per-difficulty breakdowns.',
    'Statistics',
  ),
  hintAnimations(
    'Hint animations',
    'Animated highlights and candidate-elimination feedback.',
    'Experience',
  ),
  premiumThemes(
    'Premium themes',
    'Additional visual themes for the board and app chrome.',
    'Experience',
  ),
  adFreeExperience(
    'Ad-free experience',
    'Reserved entitlement flag for builds that include advertising.',
    'Experience',
  );

  const PremiumFeature(this.title, this.description, this.category);

  final String title;
  final String description;
  final String category;

  /// Reserved entitlements that are ready to be configured but do not yet
  /// have a feature implementation in this build.
  bool get isImplemented => switch (this) {
    PremiumFeature.premiumThemes || PremiumFeature.adFreeExperience => false,
    _ => true,
  };
}
