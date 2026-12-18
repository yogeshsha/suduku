# sudoku

Flutter Sudoku game with difficulty selection, win history (persisted with `shared_preferences`), and light/dark theming. **4×4** and **9×9** puzzles use [`fludoku`](https://pub.dev/packages/fludoku); **6×6** and **12×12** use small built-in generators (2×3 and 3×4 blocks).

## Project structure

```
sudoku/
├── android/                          # Android Gradle project, manifests, launcher assets
├── ios/                              # Xcode workspace, Runner, icons, launch screen
├── assets/
│   └── branding/
│       └── app_icon.png              # Source branding asset (see tool/)
├── lib/
│   ├── main.dart                     # App entrypoint
│   ├── app.dart                      # Root widget / MaterialApp wiring
│   ├── route_observer.dart           # Route observation helper
│   ├── theme/
│   │   ├── app_theme.dart
│   │   ├── theme_settings.dart
│   │   └── theme_mode_picker_button.dart
│   └── features/
│       └── sudoku/
│           ├── application/
│           │   └── sudoku_game_controller.dart   # Game state & logic orchestration
│           ├── data/
│           │   └── win_history_repository.dart   # Persisted win history
│           ├── domain/
│           │   ├── game_difficulty.dart
│           │   ├── sudoku_board_size.dart
│           │   └── sudoku_win_record.dart
│           └── presentation/
│               ├── navigation/
│               │   └── page_transitions.dart
│               ├── pages/
│               │   ├── sudoku_home_page.dart
│               │   ├── sudoku_game_page.dart
│               │   └── sudoku_history_page.dart
│               └── widgets/
│                   ├── animated_success_dialog.dart
│                   ├── fade_slide_in.dart
│                   ├── how_to_play.dart
│                   ├── number_pad.dart
│                   └── sudoku_grid.dart
├── tool/
│   └── generate_app_icon.dart        # Icon generation script
├── analysis_options.yaml
└── pubspec.yaml
```

## Run locally

```bash
flutter pub get
flutter run
```

For Flutter setup and docs, see [https://docs.flutter.dev/](https://docs.flutter.dev/).

## Premium UI, 3D & navigation

The app shell follows the premium UI/3D design brief while keeping the
existing puzzle engines, storage keys and gameplay logic intact:

- **State management** — `flutter_riverpod` (`ProviderScope` in
  `lib/main.dart`). `lib/app_providers.dart` exposes the existing
  `ThemeSettings`, `GameplaySettings` and `EntitlementController` plus
  `OnboardingController`, `ProfileController`, `historyRecordsProvider` and
  `sudokuStatsProvider`. Legacy `Inherited*` wrappers remain for existing
  screens and tests.
- **Navigation** — `go_router` with routes in `lib/router/app_router.dart`:
  `/onboarding`, `/` (home dashboard), `/play`, `/history`, `/stats`,
  `/settings`, `/premium` and `/profile`. First launch opens onboarding;
  completion is persisted in `OnboardingRepository` and managed by Riverpod.
- **Design tokens & reusable widgets** — `lib/design_system/tokens.dart`
  (spacing, radii, motion, shadows, responsive breakpoints, motion/test
  guards) and `lib/design_system/widgets/`:
  `AuroraBackground`, `GlassCard`, `Floating3DCard`, `PremiumButton`,
  `PremiumScaffold`, `Cubby3DCharacter`, `Cubby3DModel`, `RiveCubby`,
  `CubbyLoader`, `PremiumLoadingView` and `PremiumEmptyState`.
- **3D backgrounds & shaders** — `shaders/aurora.frag` renders the animated
  aurora/glow scene through `FragmentProgram`; a custom-painted gradient,
  glow orbs and floating shapes act as fallback and add interactive parallax.
- **Rive** — `RiveCubby` loads `assets/animations/cubby_rocket.riv`
  (onboarding/loading) and `cubby_rating.riv` (profile) through
  `RiveWidgetBuilder`. See `assets/animations/README.md` for attribution.
- **3D models** — the profile card shows a lightweight touch-tiltable painted
  tile; tapping **3D viewer** opens a dedicated full-screen page that uses
  `flutter_3d_controller` on Android/iOS to display
  `assets/models/cubby_tile.glb` (drag to orbit). Keeping the WebView viewer
  off the scrolling profile list avoids platform-view jank. Regenerate the
  lightweight model with `dart run tool/generate_cubby_model.dart`; a painted
  isometric fallback is used in tests/unsupported hosts.
- **Screens** — character-led onboarding, glass/3D home dashboard with quick
  stats, profile (stats, achievements, interactive Rive + 3D showcase, name
  editing, onboarding replay), restyled statistics/history/settings/premium
  screens, and loading/empty states throughout.

`MotionConfig` disables repeating animations and native Rive/3D viewers under
`flutter test` so widget tests remain deterministic; responsive widget tests in
`test/premium_ui_test.dart` exercise phone, tablet and dark-mode layouts.

## Jev AI integration

The game optionally talks to [Jev](https://docs.typesafe.ai/concepts/system-one) (TypeSafe's "System One" model) directly from the Flutter app over HTTPS — there is no backend, no Firebase Function, and no database change. Jev is used for a few small, non-deterministic gameplay decisions; **it is never allowed to invent Sudoku numbers or touch the board** — the existing puzzle generator/solver remains the only source of truth for Sudoku itself. If Jev is unreachable, unconfigured, or returns something unexpected, the game plays exactly as it did before this integration.

### Providing `JEV_API_KEY`

The key is read at build time via `String.fromEnvironment` (`lib/features/sudoku/data/services/jev_config.dart`) and is **never** hardcoded or committed:

```bash
flutter run --dart-define=JEV_API_KEY=YOUR_KEY
```

This also works for release builds (`flutter build apk --dart-define=JEV_API_KEY=YOUR_KEY`, etc.). Optional overrides, both with sensible defaults:

```bash
--dart-define=JEV_BASE_URL=https://api.typesafe.ai   # TypeSafe's endpoint
--dart-define=JEV_MODEL=jev-latest                    # early-access model route
```

If you'd rather not retype `--dart-define` every time: `lib/features/sudoku/data/services/jev_local_secrets.dart` is committed with an empty `jevApiKeyLocalOverride` placeholder (so a fresh checkout always compiles), and `JevConfig.apiKey` falls back to it whenever `--dart-define=JEV_API_KEY=...` isn't passed. To use it without the key ever showing up in `git status`/`git diff`/a commit from your machine:

```bash
git update-index --skip-worktree lib/features/sudoku/data/services/jev_local_secrets.dart
# then edit that file locally and set jevApiKeyLocalOverride to your real key
```

`--dart-define` still always wins when both are present. To undo: `git update-index --no-skip-worktree lib/features/sudoku/data/services/jev_local_secrets.dart`.

Either way, a value baked in like this ends up inside the compiled app bundle — see the security note below.

If no key is provided by any of the above, `JevConfig.isConfigured` is `false` and every AI feature silently no-ops — the app requires no setup to be fully playable.

### What Jev is used for

Three features, all "behind the scenes" — there is no chat/AI UI:

1. **Player-stuck detection** — periodically (subject to the cooldown below), Jev is asked whether the player looks stuck based on mistakes, hints used, and how long it's been since the empty-cell count last went down. If it says yes, a small "smart hint is ready" snackbar with a *Hint* action appears; nothing is forced on the player.
2. **Smart hint type** — when the player taps the existing hint button, Jev is asked which *level* of help fits their recent behavior: `none | subtle | logic | elimination | cell | reveal`. Only `reveal` calls `SudokuGameController.applyHint()` (the deterministic solver value); the other levels just change the message shown in a snackbar. If Jev is unavailable, the button falls back to today's behavior (`reveal`), so it never feels broken.
3. **Adaptive next-puzzle difficulty** — right when a puzzle ends (win or loss), Jev is asked whether the *next* puzzle should be `easier | same | harder` based on time, mistakes, and hints used. The answer only nudges `GameDifficulty` up/down by one step before the existing puzzle generator runs — Jev never generates or influences the puzzle itself.

### When requests are actually made

Jev is **not** called on every move. See `SudokuAiController` (`lib/features/sudoku/application/sudoku_ai_controller.dart`):

* Stuck-detection checks are gated by a shared cooldown (`JevConfig.minRequestCooldown`, 20s by default) and only fire once simple heuristics suggest the player might be struggling (repeated mistakes, no progress for a while, or a hint already used without progress since).
* The explicit hint-button and post-puzzle difficulty calls are user/event-triggered (not on a timer) and never overlap a request already in flight.
* Every call has its own request timeout (`JevConfig.requestTimeout`, 6s) via `JevService`.

### What stays deterministic

`SudokuGameController` and the three puzzle engines (`fludoku` for 4×4/9×9, the hand-rolled 6×6/12×12 engines) are completely unchanged and untouched by this integration. They remain solely responsible for: valid/invalid moves, conflict detection, puzzle solving, puzzle generation, the timer, and win/loss detection. `SudokuAiState` (the payload sent to Jev) only ever contains counts and flags — difficulty, mistakes, hints used, cells remaining, elapsed seconds — never board contents or the solution.

### Frontend API-key security limitation

**This is a prototype architecture.** The Jev API key is compiled into the client app via `--dart-define` and is not a secret in any real sense — anyone with the APK/IPA can extract it. Before shipping this to real users, replace direct client → Jev calls with a small backend proxy that holds the real key, authenticates/rate-limits the app, and forwards requests to TypeSafe — the `JevService`/`SudokuAiRepository` split in this codebase is deliberately structured so that swap only touches `JevService`'s HTTP details, not the rest of the app.
