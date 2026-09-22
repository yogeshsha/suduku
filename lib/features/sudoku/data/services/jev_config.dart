import 'jev_local_secrets.dart';

/// Configuration for the Jev (TypeSafe System One) integration.
///
/// SECURITY NOTE — read before changing this file:
/// This is a frontend-only prototype. The API key ends up inside the
/// compiled app bundle and can be extracted by anyone with the APK/IPA, so
/// it MUST NOT be treated as a secret. The primary way to provide it is
/// `--dart-define`, never a literal string checked into a normal tracked
/// file, and it is never logged. `jevApiKeyLocalOverride` (below) is a
/// narrow, deliberate exception documented in jev_local_secrets.dart — it
/// only exists so a real key never has to be typed into a *tracked* diff;
/// see README.md before pasting a key into that file. Before shipping this
/// to real users, replace direct client → Jev calls with a thin backend
/// proxy that holds the real key and rate-limits/authenticates the app
/// instead.
class JevConfig {
  const JevConfig._();

  static const String _dartDefineApiKey = String.fromEnvironment(
    'JEV_API_KEY',
  );

  /// `--dart-define=JEV_API_KEY=...` wins when provided; otherwise falls
  /// back to the local-only override for convenience during development.
  ///
  ///   flutter run --dart-define=JEV_API_KEY=YOUR_KEY
  static const String apiKey = _dartDefineApiKey == ''
      ? jevApiKeyLocalOverride
      : _dartDefineApiKey;

  /// TypeSafe's System One HTTP endpoint. Overridable for testing/self-hosted
  /// proxies via `--dart-define=JEV_BASE_URL=...`.
  static const String baseUrl = String.fromEnvironment(
    'JEV_BASE_URL',
    defaultValue: 'https://api.typesafe.ai',
  );

  /// Early-access model route per TypeSafe's docs.
  static const String model = String.fromEnvironment(
    'JEV_MODEL',
    defaultValue: 'jev-latest',
  );

  /// Whether a key was supplied at build time. When false, the AI layer
  /// short-circuits and the game runs exactly as it does without Jev.
  static bool get isConfigured => apiKey.isNotEmpty;

  static const Duration requestTimeout = Duration(seconds: 6);

  /// Deadline for the hint button specifically. Tapping "Hint" is a direct,
  /// latency-sensitive user action — it must never feel like it's hanging,
  /// so it gets a much shorter budget than ambient/background calls
  /// (stuck-detection, post-puzzle difficulty) which the player never
  /// consciously waits on. Past this, [SudokuAiController.resolveHintType]
  /// falls back to an instant reveal rather than keep the player waiting.
  static const Duration interactiveRequestTimeout = Duration(
    milliseconds: 1200,
  );

  /// Minimum time between two Jev requests, regardless of feature, so
  /// gameplay events can never spam the API.
  static const Duration minRequestCooldown = Duration(seconds: 20);
}
