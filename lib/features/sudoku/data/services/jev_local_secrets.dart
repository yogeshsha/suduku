/// Local-only fallback for `JEV_API_KEY` so `flutter run` works without
/// typing `--dart-define` every time.
///
/// This file IS committed to git (so a fresh checkout still compiles), but
/// after checkout it is marked `--skip-worktree` locally (see README.md /
/// scripts/set_jev_local_secret.sh), so git stops tracking further edits to
/// it on this machine and a real key pasted in here won't show up in
/// `git status`/`git diff` or get committed.
///
/// `--dart-define=JEV_API_KEY=...` always takes priority over this value
/// (see JevConfig.apiKey) — this is only a fallback for local convenience,
/// never the primary mechanism.
const String jevApiKeyLocalOverride = '';
