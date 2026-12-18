# Sudoku Premium — REA Analysis, Comparison and Upgrade Report

**Date:** 2026-12-18
**Reference artifact reviewed:** `D:\Yogesh\GIt Projects\suduko\com.http.sudoku_2.8.2.xapk`
**Flutter project updated:** `D:\Yogesh\GIt Projects\suduko\suduku`

> **Important correction to the original task input**
>
> The first reference file, `sudoku-brainatee.apk`, was **not a Sudoku application**.
> REA determined it was **Aptoide Games** (`com.aptoide.android.aptoidegames`, version `1.23.4`), an app-store/ad wrapper with no Flutter AOT payload and no Sudoku engine. That finding is recorded in §12. The document was subsequently updated to point at `com.http.sudoku_2.8.2.xapk`, which is the genuine reference Sudoku application analyzed below.

---

## 1. Reference application architecture

### 1.1 Identity and packaging

| Fact | Observed value | Evidence |
|---|---|---|
| Container | XAPK (APK + split configs + `manifest.json`) | Archive listing |
| Base APK | `com.http.sudoku.apk` (7,878,174 bytes) | XAPK listing |
| Package | `com.http.sudoku` | `manifest.json`, binary `AndroidManifest.xml` |
| App name | `Sudoku` | `manifest.json` |
| Version | `2.8.2` (versionCode `238`) | `manifest.json`, manifest string pool |
| SDK range | minSdk `23`, targetSdk `36` | `manifest.json` |
| Base APK SHA-256 | `df5dc2e5764bdd1e47392732aab21ee874e301052674f02530c009d57fcebaa2` | REA `identify_flutter_build` / `inspect_apk_signature` |
| XAPK SHA-256 | `bcb8d0661fc00f30e2ec292961f18ad808183b5f85ee1caa756fe03c0faccc61` | REA `identify_flutter_build` |
| Signer cert SHA-256 | `c455c74e2e0d638a1d9fc18e1ca8e8f8dcb42fef2e2b10483c9a9bf2db270e51` | REA `inspect_apk_signature` evidence `ev_6208bf455a4798c12a37923e17b2d932ddf3665af437808f446b75c911549cd7` |
| Signing schemes | v1, v2, v3 (v3.1 absent); source stamp present | Same evidence |

### 1.2 Technology stack (confirmed)

- **Native Android** — Kotlin/Java + Android Views/XML layouts (96 layouts in the base APK; no Flutter, React Native, Unity or Godot runtime).
- REA Flutter identification on both the XAPK and the extracted base APK returned `flutter_detected: false` with the limitation “No `lib/*/libapp.so` was found” (evidence `ev_18dccaf9c7b07e932ac443f41f248b3afa01cf7a55f67d998cc7700d01e59f48`).
- **Fork of Open Sudoku** — confirmed by class names `cz.romario.opensudoku.game.*`, `cz.romario.opensudoku.gui.*`, the “About Open Sudoku” string and `opensudoku@romanmasek.cz`. App-specific entry points are `com.http.sudoku.MainActivity`, `MainApplication` and `ModeSelectActivity`.
- **Layouts / custom UI**: `res/layout/sudoku_play.xml` (custom `SudokuBoardView` + `IMControlPanel`), `activity_main.xml`, `activity_mode_select.xml`, `activity_stats.xml`, `sd_dialog_about.xml`, `sd_dialog_well_done.xml`, `offline_ads_dialog.xml`, `sd_banner_slot*.xml`, `sd_native_ad*.xml`, `res/xml/game_settings.xml`. Custom design resources are prefixed `sd_*` (colors, chips, pills, splash, board colors, hue colors 1–9).
- **Persistence**: SQLite via Room/OpenSudoku helpers. DEX string constants include:
  - `CREATE TABLE IF NOT EXISTS sudoku (_id INTEGER PRIMARY KEY,folder_id INTEGER,created INTEGER,state INTEGER,time INTEGER,last_played INTEGER,data Text,puzzle_note Text);`
  - `CREATE TABLE IF NOT EXISTS game_result (_id INTEGER PRIMARY KEY,sudoku_id INTEGER,folder_id INTEGER,mode INTEGER,finished_at INTEGER,time_ms INTEGER,hints_used INTEGER,mistakes INTEGER);`
- **Monetization/analytics SDKs**: Google Mobile Ads (AdMob app id `ca-app-pub-9204421967503660~9653105376`, six ad unit ids `ca-app-pub-9204421967503660/...`), Firebase Analytics/Components, Play Games Services v2, Play Billing library artifacts (`billing.properties` → `version=8.3.0`, `client=billing`) with `com.android.vending.BILLING` permission and `ProxyBillingActivity` entries.
- **No custom native libraries in the base APK**; the only native split library is AndroidX DataStore's `libdatastore_shared_counter.so`.
- REA artifact inventory examined 2,204 entries with complete-within-view coverage (evidence `ev_cac88575f123545f7df7391ce0c5b4d1f68b634cca0c546afb7160c7477df3ba`).

### 1.3 Code-level visibility limitations

JADX and Apktool were not installed/configured (`REA_JADX_MCP_JAR` and `REA_APKTOOL_COMMAND` unset). Analysis was performed with REA static tools plus offline parsing of the binary `AndroidManifest.xml`, `resources.arsc` (string pool, key pool, resource map) and `classes.dex` strings. R8 obfuscation renames most non-component classes, so method bodies, control flow and some internal algorithms could not be decompiled. Findings below distinguish **confirmed** (direct string/resource/identifier evidence) from **unverified**.

---

## 2. Free feature inventory (reference)

All of the following are confirmed by resource strings/keys or DEX identifiers, and none has a paid-gating string in the artifact.

| Area | Feature | Evidence |
|---|---|---|
| Modes | Number Sudoku; Colour Sudoku (“Same rules, nine colours instead of digits. Its own set of puzzles.”); mode picker (`ModeSelectActivity`) | `sd_mode_number`, `sd_mode_color`, `sd_pick_mode`, `activity_mode_select` |
| Modes | Colour-blind symbols / glyphs | `Colour-blind symbols`, `color_glyphs`, `sd_glyphs`, `sd_glyphs_summary` |
| Difficulty | Four presets: Easy, Medium, Hard, Hardest; pick difficulty screen | `difficulty_*`, `select_difficulty`, `sd_pick_level` |
| Input | Three input modes: Popup, Single number, Numpad; toggle button; per-mode onboarding hints | `intro_modes`, `im_popup`, `im_numpad`, `input_methods`, `intro_*` |
| Input | Keyboard/trackball support; Alt/Shift + number enters notes | `im_disable_modes_hint` |
| Notes | Manual candidate notes (Pencil toggle, Edit note, note number button) | `sd_tool_notes`, `edit_note`, `im_popup_edit_note` |
| Notes | **Auto-fill notes** (“Fill in notes” menu item, enable toggle) | `fill_in_notes`, `fill_in_notes_enabled`, DEX `FillInNotesCommand`, `fillInNotes` |
| Notes | Clear all notes (with confirmation) | `clear_all_notes`, `clear_all_notes_confirm`, DEX `ClearAllNotesCommand` |
| Undo | Undo one move; Set checkpoint; Undo to checkpoint (confirmed) | `undo`, `set_checkpoint`, `undo_to_checkpoint`, `undo_to_checkpoint_confirm`; DEX `CommandStack`, `setCheckpoint`, `setUndoCheckpoint`, `undoToCheckpoint`, `hasCheckpoint` |
| Hints | Hint fills one cell; earned via rewarded ads plus a daily quota | `hint`, `sd_tool_hint`, `first_run_hint`, `hint_offer_*`, `hint_none_left_*`, `hint_ad_unavailable_*`, `Watch a short ad...` |
| Board feedback | Highlight wrong values (rule breaks turn red); highlight completed numbers; highlight touched cell + row/column; highlight same value; remaining count on keys; show time | `highlight_wrong_values*`, `highlight_completed_values*`, `highlight_touched_cell*`, `show_number_totals*`, `show_time*`; `sd_board_conflict`, `sd_board_peer`, `sd_board_same_value`, `sd_board_selected` |
| Themes | Board themes incl. Slate, Warm paper, Wood, High contrast, Blue ink; `theme_names` / `theme_codes` arrays | `theme`, `select_theme`, `Slate`, `Warm paper`, `Wood`, `High contrast`, `Blue ink`, `theme_codes`, `theme_names` |
| Audio/haptics | Sound tones; vibration | `sd_sound`, `sd_sound_summary`, `sd_vibrate`, `sd_vibrate_summary`, `sound_enabled`, `vibrate_enabled` |
| Statistics | “Your progress” screen: solved counts, Best time, Form trend (`% faster/slower than before`), Spread, need-more-data state, mode filter, leaderboard entry; best-time SQL excludes hinted solves | `stats_*`, `stats_title`, `button_leaderboard`, `stats_list`, `stats_mode`, `activity_stats`; SQL `SELECT MIN(time_ms) FROM game_result WHERE folder_id=? AND hints_used=0` |
| Play Games | Sign in with Google / Play Games SDK; leaderboard IDs (empty in resources) | `common_signin_button_text*`, `stats_leaderboard`, `play_games_sdk_version=20.1.2`, `leaderboard_*` |
| Puzzle management | Folders, list, add/edit/delete/export/import, online puzzles, filters by game state, replay, new puzzle, reset/restart | `about`, `folder_*`, `export*`, `import*`, `filter_by_gamestate`, `Replay this one`, `sd_new_puzzle`, `sd_reset_puzzle`, `sudoku_edit`, `sudoku_list`, `sudoku_play_multiplayer` layout |
| Settings | First-launch hints, fill-in-notes menu toggle, input modes hiding, screen border size, numpad move-right, privacy options | `res/xml/game_settings.xml` keys: `fill_in_notes_enabled`, `highlight_*`, `im_numpad_move_right`, `screen_border_size`, `show_hints`, `show_number_totals`, `show_time`, `sound_enabled`, `theme`, `vibrate_enabled`, `color_glyphs` |
| Onboarding/About | First-launch walkthrough hints; About dialog; Rate game; version; privacy options | `show_hints`, `first_run_hint`, `intro_*`, `sd_chip_about`, `sd_rate_game`, `sd_version`, `privacy_options` |

**Ads (monetization backbone, not a user feature):** AdMob banner slots in `sudoku_play.xml`, native ad layout, “Ad” badge, offline ads dialog, DEX identifiers `create_interstitial_ad`, `load_interstitial_ad`, `show_interstitial_ad`, `create_rewarded_ad`, `load_rewarded_ad`, `show_rewarded_ad`.

---

## 3. Premium feature inventory

### 3.1 Verdict on paid premium

**No confirmed paid premium tier or in-app purchase product was found.**

Evidence:

- No resource string or DEX string contains a premium/subscription/remove-ads product name, SKU, price, “buy”, “restore purchase”, “unlock Pro” or “ad-free” purchase copy. The only purchase-related strings in DEX belong to the bundled advertising/Play Billing/Firebase libraries (`ecommerce_purchase`, `in_app_purchase`, generic billing logs).
- All purchase-adjacent UI strings present in the app are **hint reward** strings (`hint_offer_*`, `hint_none_left_*`, `hint_ad_unavailable_*`), which describe watching an ad, not paying.
- The Play Billing 8.3.0 library artifacts are packaged (`billing.properties`, `ProxyBillingActivity`, `ProxyBillingActivityV2`, BILLING permission), but no app-facing product ID, purchase screen, subscription screen or entitlement string exists in the readable string/resource tables. Whether the billing dependency is dead/transitive or obfuscated cannot be settled without JADX/Apktool decompilation.

The only “gated” capability is **hints**, gated by a **daily free quota + rewarded ads + ads-per-day cap**, not by money.

### 3.2 Investigation-target table

| Feature | Free / Premium (evidence) | Functionality observed | Implementation evidence | Priority | Verification |
|---|---|---|---|---|---|
| Advanced hints | **Free, ad/time-gated** (not paid) | Fills one cell when stuck; offer dialog to watch an ad for hints; daily reset at midnight; ads-left-today cap; “No ad ready” when offline/unavailable; hint-solved puzzles excluded from best time/leaderboard | `hint_offer_title/message/watch`, `hint_none_left_title/message`, `hint_ad_unavailable_title/message`, `hint_count`, `hint`, `sd_tool_hint`; DEX keys `hint_balance`, `hint_day`, `hint_ads_today`, `midnight_offset`, `ad_reward`, `show_rewarded_ad`, `load_rewarded_ad`, `create_rewarded_ad`; DB column `hints_used`; SQL excludes `hints_used > 0` | High | **Confirmed** copy/flow identifiers; exact cell-selection/solver algorithm **unverified** |
| Smart solver | **Not evidenced** | No step-by-step solver UI, technique names, explanations or solver screen strings found | No `naked single`, `hidden single`, `x-wing`, `candidate elimination` strings; no solver activity/layout | High | **Not found** in readable artifact; JADX check needed to rule out internal solver helper |
| Auto notes | **Free** | “Fill in notes” fills every note automatically; can be enabled/disabled from menu/settings; Clear all notes available | `fill_in_notes`, `fill_in_notes_summary`, `fill_in_notes_enabled`; `FillInNotesCommand`, `FillInNotesCommand$NoteEntry`, `ClearAllNotesCommand` | High | **Confirmed** |
| Mistake analysis | **Free** (highlighting; no textual analysis evidence) | Wrong values highlighted red; mistakes stored per game; error-count setting; stats/tables record `mistakes` | `highlight_wrong_values`, `highlight_wrong_values_summary`, `sd_error`, `sd_board_conflict`, `mistakes` column, `highlight_touched_cell` | High | **Highlighting/mistake counting confirmed**; explanations/detailed analysis **not found** |
| Themes | **Free** | Board color themes (Slate, Warm paper, Wood, High contrast, Blue ink) selected in settings; color-blind glyph mode | `theme_names`, `theme_codes`, `select_theme`, `theme_summary`, values in `resources.arsc`, `color_glyphs`, `sd_hue_1..9` | Medium | **Confirmed**, no premium gating found |
| Advanced statistics | **Free** | “Your progress” screen with solved counts, Best, Form comparison (faster/slower), Spread, mode filter, more-data notice; leaderboard integration | `activity_stats.xml`, `StatsActivity`, `stats_*`, `button_leaderboard`, `leaderboard_*`, SQL `MIN(time_ms) ... hints_used=0` | Medium | **Confirmed**, no paid gating found |
| Unlimited undo | **Free** | Undo last move; set checkpoint; undo all actions to checkpoint (confirmation dialog) | `undo`, `set_checkpoint`, `undo_to_checkpoint*`; DEX `CommandStack`, `hasCheckpoint`, `setUndoCheckpoint`, `undoToCheckpoint`, `CommandStack`; no limit or reward gating found | Medium | **Confirmed**. No “Redo” string found |
| Ad-free experience | **Not found** | App is ad-supported (banner/native/interstitial/rewarded). No remove-ads or ad-free purchase/entitlement string found | AdMob app/ad units, `sd_ad_badge`, `sd_banner_slot*`, `sd_native_ad*`, offline ads dialog; Billing artifacts present but no SKU/UI | Medium | **Not found**; billing use **unverified** |
| Custom difficulty | **Not evidenced** | Fixed four difficulty presets (Easy/Medium/Hard/Hardest); “Pick a difficulty” / “Select difficulty” | `difficulty_easy/medium/hard/hardest`, `sd_pick_level`, `select_difficulty`; no clue-count/custom-difficulty strings | Medium | **Not found** |
| Advanced animations | **Not evidenced / free standard UI** | Standard Android transitions/dialogs, custom splash/board colors, sound and vibration feedback; no premium animation strings or gating | `res/anim*` (35 XML, mostly AppCompat/Material), custom `sd_splash_*`, `sd_hue_*`, sound/vibration settings; no Lottie/JSON animation assets | Medium | **Not found as premium**; standard feedback confirmed |
| Bonus: Checkpoints | **Free** | Save checkpoint, undo back to checkpoint | See Unlimited undo | — | **Confirmed** |
| Bonus: Colour Sudoku + glyphs | **Free** | Nine colors instead of digits, color-blind symbols, separate puzzle set | `sd_mode_color*`, `sd_glyphs*`, `color_glyphs` | — | **Confirmed** |
| Bonus: Input modes | **Free** | Popup / Single number / Numpad | `intro_*`, `im_*`, `IMControlPanel` | — | **Confirmed** |

---

## 4. Premium access restrictions (reference)

- **Hint restriction (confirmed):**
  - Daily free hint allowance resets at midnight (`hint_none_left_title/message`, `hint_day`, `hint_balance`, `midnight_offset`).
  - Extra hints are obtained by watching a rewarded ad (`hint_offer_title/message/watch`, `Watch ad`, `show_rewarded_ad`, `onUserEarnedReward`, `ad_reward`).
  - Ads are capped per day (`hint_ads_today`, message “You have %2$d ads left today”).
  - If no ad is available (offline/not loaded), the app shows `hint_ad_unavailable_title/message` instead of granting hints.
  - Puzzles solved using a hint are excluded from best time and leaderboard (`hint_offer_message`; SQL `WHERE hints_used=0`).
  - Hinted games still record `hints_used` and `mistakes` in `game_result`.
- **No purchase/subscription restriction was evidenced.** There is no entitlement key, purchase dialog, SKU or restore flow in readable strings/resources. The billing library presence is recorded as an open question for decompilation.
- Offline behavior: ads/hints depend on connectivity for rewarded ads (“There is no ad available right now. Try again in a moment.”); core gameplay, saved games, history, themes and stats are local/SQLite.

---

## 5. Sudoku solving algorithms (reference vs upgraded app)

### Reference

- **Not recoverable statically with confidence** because decompilation was unavailable and the non-component code is obfuscated.
- Confirmed game-model pieces: `Cell`, `CellCollection`, `CellGroup`, `CellNote`, `SudokuGame`, and command classes `SetCellValueCommand`, `EditCellNoteCommand`, `FillInNotesCommand`, `ClearAllNotesCommand`, `CommandStack`.
- Database schema stores puzzle data only (`sudoku.data`, `puzzle_note`), not a solution column. Therefore the hint feature must produce the value at runtime (solver/backtracking or computed solution). The hint copy says it “fills one cell”; there is no evidence of an exposed technique solver or technique explanation UI.
- Marked as **unverified**: backtracking, MRV, uniqueness checking, technique set (naked singles, hidden singles, pairs, pointing, box-line, X-Wing) in the reference.

### Upgraded Flutter app

- Existing generation engines preserved:
  - 4×4 / 9×9 via `fludoku` in an isolate.
  - 6×6 custom generator (2×3 boxes), unique-solution checking.
  - 12×12 custom generator (3×4 boxes), isolate-run, unique-solution checking.
- Added **pure-Dart technique engine** (`lib/features/sudoku/domain/sudoku_logic.dart`) supporting every shape (square or rectangular boxes):
  - candidate computation from row/column/box;
  - naked single;
  - hidden single in row, column and box;
  - naked pair, naked triple, hidden pair;
  - pointing pair/triple (box → line);
  - box-line reduction (line → box);
  - X-Wing (row-based and column-based);
  - preferred-cell search (try to resolve selected cell, fall back to easiest next move);
  - conflict detection and mistake analysis;
  - explicit `solutionReveal` fallback when no technique can progress — labeled “Uses solution” in the UI.
- Custom difficulty: clue-count override for 6×6 (12–32 clues) and 12×12 (48–132 clues) with uniqueness preserved (6×6 covered by test). 4×4/9×9 use the three preset difficulty levels.

---

## 6. Advanced hint functionality (reference vs upgraded app)

### Reference flow (confirmed identifiers/strings)

1. Player triggers `Hint` (`sd_tool_hint` / `hint`).
2. App checks stored quota state (`hint_balance`, `hint_day`, `hint_ads_today`, `midnight_offset`).
3. If the daily free hint is available / balance > 0, the hint fills one cell.
4. Otherwise it shows the offer dialog (`hint_offer_title`, `hint_offer_message`, `hint_offer_watch`).
5. Tapping “Watch ad” calls rewarded-ad creation/load/show (`create_rewarded_ad`, `load_rewarded_ad`, `show_rewarded_ad`); on the reward callback (`onUserEarnedReward`, `ad_reward`) hints are granted.
6. If no ad is ready → `hint_ad_unavailable_title/message`; if daily allowance is exhausted → `hint_none_left_*`.
7. The solve is recorded with `hints_used > 0`, excluded from best time and leaderboard.

Whether the revealed cell is chosen by the user or by a solver, and whether it uses logical techniques or a stored/computed solution, could not be confirmed without decompilation. There is **no evidence** of technique-based explanations, candidate elimination, step-by-step solving, or mistake explanations in the reference.

### Upgraded Flutter app

- **Existing “Cubby hint” preserved:** reveals the selected empty cell from the stored solution, counts `hintsUsed`, stays unlimited, animates the target cell, and is undoable.
- **New Coach** (toolbar): computes a logical hint first, preferring the selected cell, and shows a card with:
  - technique name (Naked single, Hidden single, Naked pair, Hidden pair, Naked triple, Pointing pair/triple, Box-line reduction, X-Wing, or Solution reveal);
  - plain-language explanation and numbered step-by-step reasoning;
  - target/elimination summary;
  - animated board highlight of target/pattern/unit cells, with strike-through animation on eliminated candidates in notes;
  - Apply (place digit or remove candidates from notes) and Dismiss.
- **Solution preview** (game menu): read-only solved-grid preview; optional “Fill board” fills remaining cells and marks solved, counting empty cells as hints.
- **Mistake analysis:** when a move is rejected, the app records which row/column/box conflicts and with which cells; the feedback dialog shows the detailed analysis (gated by entitlement) and conflicting cells are highlighted on the board. Optional strict mode treats locally valid but solution-wrong digits as mistakes.
- **Algorithm honesty:** if logical techniques cannot progress, the fallback hint explicitly says it uses the stored solution and displays a “Uses solution” badge; the technique engine never silently claims a logical deduction.

---

## 7. Animation analysis

### Reference

- Confirmed standard Android animation XMLs (35 `res/anim*`, 28 `res/animator`, mostly AppCompat/Material components).
- Custom static/vector resources for splash (`sd_splash_bg`, `sd_splash_board`, `sd_splash_icon`, `sd_splash_tile`, `sd_splash_progress`), board state colors (`sd_board_*`), mode art (`sd_mode_art`, `sd_mode_color`, `sd_mode_number`), and custom dialogs.
- Sound and vibration feedback are user-configurable (`sound_enabled`, `vibrate_enabled`, `sd_sound`, `sd_vibrate`).
- No custom Lottie/AE JSON, no premium animation gating, no technique-step animations evidenced.
- Durations/curves are not practically recoverable from obfuscated code without decompilation.

### Upgraded Flutter app

Preserved existing composable effects (`PressableScale`, `PulseLoop`, `ShakeOnSignal`, `SignalFlash`, `ConfettiBurst`, `FadeSlideIn`, cell entrance cascade, placement pop, wave-on-win, error flash/shake, digit completion pulse, pause overlay) and added:

- hint reveal pulse/glow wave across target, related unit and elimination cells (`hintToken` → cell `_fxHint`);
- synchronous highlight card reveal (`AnimatedSize`);
- stale-pencil-mark strikethrough during elimination hints;
- notes candidate grid rendering;
- mistake conflict static tint + existing error flash/shake;
- animated coach card, toolbar states, settings controls, stats cards and premium hub.

Widget tests pump the grid through hint/error transitions and assert animations settle without exceptions.

---

## 8. Premium UI analysis

### Reference

- Original custom visual layer (`sd_*` resources): custom splash, mode-select cards, board palettes, pill/chip controls, bottom tool circles (`sd_circle_tool`), well-done dialog, about dialog, “Ad” badge, native ad slot.
- No premium paywall or subscription screen exists; the only offer UI is the rewarded-ad hint dialog (`hint_offer_*`).
- **Not copied** into the Flutter app.

### Upgraded Flutter app (original design, consistent with existing Cubby visual language)

- **Cubby Pro & features page** (`PremiumFeaturesPage`): original hub with feature catalog grouped by category, Free/Pro/locked badges, offline note, and explicit “Billing integration required” explanation. Never fakes a purchase.
- **Settings page** (`GameplaySettingsPage`): auto notes, error highlighting, strict mistake checking, custom clue sliders with gating badges.
- **Statistics page** (`SudokuStatsPage`): overview win rate/streak card, metric grid, per-difficulty and per-board breakdown.
- **Game toolbar + coach card + solution preview dialog**: compact bottom toolbar (Undo, Redo, Notes, Coach), explanatory coach card, read-only solution dialog.
- Home screen retains existing layout and adds Statistics, Settings and Cubby Pro entries.

---

## 9. Existing project comparison (Phase 7 audit)

### 9.1 Actual project state vs task assumptions

| Task assumption | Actual repository |
|---|---|
| Project path `D:\Yogesh\flutter_projects\suduku` | Actual path `D:\Yogesh\GIt Projects\suduko\suduku` |
| Riverpod state management | **No Riverpod**; single `ChangeNotifier` controller + `InheritedNotifier` for theme |
| Clean Architecture layers | Feature-first `domain/`, `data/`, `application/`, `presentation/` (clean separation, but no use-case/interactor layer) |
| Existing unlimited hints | **Yes** — solution-based `Cubby hint` on selected cell, no limit, counted in history |
| Existing tests | **None** before this change |
| Existing monetization | None |
| Existing notes | None |
| Existing undo/redo | None |
| Existing stats | Win/loss history page only (no aggregates) |
| Existing custom difficulty | Three presets only (`easy`, `medium`, `expert`) |
| Existing animation controllers | Rich composable animation widgets (entrance, pop, shake, flash, confetti, waves, pulses) |

**Preservation approach:** kept `ChangeNotifier` architecture, existing file layout, `shared_preferences` persistence, theme system, onboarding/tutorial flow, saved-game/win-history formats (backward compatible), Fludoku/6×6/12×12 engines, and the existing unlimited solution-based hint. Added features as separate domain/data/application modules rather than introducing Riverpod or rewriting screens.

### 9.2 Feature comparison

| Capability | Reference (`com.http.sudoku` 2.8.2) | Previous Flutter app | Now in Flutter app |
|---|---|---|---|
| Technique-based smart hints | Not evidenced (simple one-cell hint) | No | **Yes** (9 techniques + fallback + explanations) |
| Step-by-step coach + highlights | No | No | **Yes** |
| Solution preview / fill | Not evidenced | Only per-cell hint | **Yes** (preview read-only + fill) |
| Manual notes | Yes | No | **Yes** |
| Auto-fill notes | Yes | No | **Yes** (toggle + persistence) |
| Undo / redo | Undo + checkpoints; no redo string | No | **Yes** (undo, redo, set checkpoint, undo to checkpoint) |
| Error highlighting | Yes (wrong values) | Error flash only | **Yes** (conflict highlight + optional strict mode) |
| Mistake explanation | Not evidenced | Generic dialog | **Yes** (detailed conflict analysis) |
| Custom difficulty | Not evidenced | No | **Yes** (clue counts for 6×6/12×12) |
| Statistics | Yes (progress screen + Play Games) | History list | **Yes** (local advanced stats page) |
| Themes | Yes (5+ board themes) | Light/dark app theme | Light/dark (+ premium themes reserved) |
| Input modes | Popup / Single number / Numpad | Tap cell + number pad | Tap cell + number pad (unchanged) |
| Colour Sudoku mode | Yes | No | Not implemented (out of premium scope) |
| Hint quota / rewarded ads | Yes | No (unlimited hints) | Preserved unlimited hints; entitlement policy configurable |
| Paid IAP / subscription | Not found | None | Entitlement abstraction, no fake purchases |

---

## 10. Recommended implementation plan & status

### Implemented in this change

1. **Entitlement architecture** (`lib/features/premium/`):
   - `PremiumFeature` enum (12 configurable capabilities), `FeaturePolicy` (single place to mark features premium; default all free), `EntitlementRepository` + SharedPreferences implementation, `EntitlementController` (verified-store-only entitlement updates, offline persistence), `InheritedEntitlements`, `FeatureAccessBadge` / `ensureFeatureAccess` gate helper, `PremiumFeaturesPage` hub.
   - UI gates applied to smart hints/coach, auto notes, undo/redo/checkpoints, solution preview, mistake analysis detail, error highlighting, custom difficulty, hint animations, statistics page.
   - No payment SDK, no simulated purchase, no bypass.
2. **Sudoku technique engine** (see §5) with unit tests for every technique, candidates, conflicts, preferred-cell, and full logical solve of the sample 9×9 puzzle.
3. **Controller upgrades**: notes + notes mode + auto notes, undo/redo with 200-depth stack, checkpoint/undo-to-checkpoint, smart hints + elimination application, full solution reveal, mistake analysis, conflict highlighting, strict mistakes, custom clue targets for 6×6/12×12, backward-compatible saved-game notes persistence.
4. **UI upgrades**: toolbar, coach card, notes rendering with elimination strikethrough, hint/error/hint animation signals, solution preview dialog, checkpoint menu items, settings page, statistics page, premium hub, home entries, updated How-to-play copy.
5. **Persistence/settings**: `GameplaySettings` (auto notes, error highlighting, strict mistakes, custom difficulty/clue counts) in `shared_preferences`; saved game notes added without breaking legacy JSON; existing theme/history/save keys unchanged.
6. **Tests**: logic, controller, entitlements, stats, settings, engines, persistence/offline repos, widget animation transitions, premium UI. `dart format`, `flutter analyze` (no errors/warnings; only pre-existing info-level deprecation/unnecessary-import notices), `flutter test`.

### Deferred / not implemented (with reason)

| Item | Reason / integration note |
|---|---|
| Real billing / subscriptions | Not configured; document prohibits adding payment SDK without approval. To enable: set `FeaturePolicy(premiumFeatures: {...})`, add an approved billing+restore adapter, call `EntitlementController.applyVerifiedStoreEntitlement(active: ...)` only after verified store confirmation. |
| Premium themes | Reserved entitlement (`PremiumFeature.premiumThemes`) and policy support exist; no additional theme definitions created. |
| Ad-free experience | Reserved entitlement flag (`adFreeExperience`); app currently has no ads to remove. |
| Custom clue count for 4×4 / 9×9 | `fludoku` exposes fixed difficulty presets; custom clue targets apply to 6×6 and 12×12 engines. |
| Colour Sudoku mode, 3 input modes, folders/import/export/online puzzle list, Play Games leaderboard, rewarded ads/hint quota | Confirmed reference features but outside the premium-feature scope; can be ported in follow-up work. |
| Reference technique solver / billing usage verification | Blocked by missing JADX (`REA_JADX_MCP_JAR`) and Apktool (`REA_APKTOOL_COMMAND`); no fabrication made in this report. |
| Continuous wrong-value highlighting of non-conflicting solution mismatches | Not added by default because it would reveal solution information; available via optional strict mistake mode. |
| Checkpoint persistence across app restarts | Checkpoints live in memory for the current session (undo/redo snapshots and saved game notes persist). |

---

## 11. Technical limitations

1. **APK decompilation unavailable**: `inspect_android_package`, `search_android_classes`, `decode_android_resources` failed because `REA_JADX_MCP_JAR` and `REA_APKTOOL_COMMAND` are not configured. Binary `AndroidManifest.xml`/`resources.arsc`/DEX string pools were parsed with local scripts; control-flow-level claims about the reference are marked unverified.
2. **Obfuscation**: R8 obfuscates most non-component classes; only manifest-kept components (`com.http.sudoku.*`, `cz.romario.opensudoku.*` components/commands) remain readable. Custom helper classes (`z5.a`, `y2.u`, etc.) cannot be identified by name.
3. **Play Billing presence is ambiguous**: `billing.properties` (`version=8.3.0`), `ProxyBillingActivity/V2`, and `com.android.vending.BILLING` are present, but no SKU, product ID, purchase/restore UI or entitlement key appears in any readable string/resource table. Treat as unused/transitive until decompiled.
4. **No runtime/device observation performed**: no emulator or device capture was used; reference behavior is inferred from static resources/strings.
5. **Flutter analysis baseline warnings**: the repository already reports info-level deprecation notices (`package:flutter/material.dart` deprecated in this Flutter SDK) and one unnecessary import; these are informational and not errors.
6. **No on-device UI smoke test** was run for the Flutter app; verification is via `flutter analyze` and the test suite.

---

## 12. Evidence log

### 12.1 First (mislabeled) artifact — `sudoku-brainatee.apk` (historical, file removed by user)

- SHA-256: `657522176b1c481645efea69d9d8c0ae1d13512cb392d3f0246447003d8cf0ec`.
- REA `identify_flutter_build` (evidence `ev_74701124a1b1fa21c88bbbfcee0228bddea2d399f2699c6fe8d0866054c30316`): `flutter_detected: false`, limitation “No `lib/*/libapp.so` was found”.
- Binary manifest string pool: package `com.aptoide.android.aptoidegames`; application `com.aptoide.android.aptoidegames.AptoideApplication`; main activity `com.aptoide.android.aptoidegames.MainActivity`; versionName `1.23.4`.
- Resource string pool: “Aptoide Games”, “Aptoide Wallet”, “GameGenie”, Play & Earn strings.
- DEX package histogram: Google/AppLovin/Unity Ads/InMobi/MBridge/Aptoide packages; zero `sudoku` or `brainatee` string matches across `classes*.dex`, `resources.arsc`, and manifest.
- Conclusion: not a Sudoku app; no Sudoku engine/premium features could be analyzed from it.

### 12.2 New reference artifact — `com.http.sudoku_2.8.2.xapk`

- XAPK SHA-256: `bcb8d0661fc00f30e2ec292961f18ad808183b5f85ee1caa756fe03c0faccc61`.
- REA `identify_flutter_build` on XAPK (evidence `ev_c533436c2a06520a08303311af9f1e78a1a7511f815b6c63bdb5d2b47028bd0a`): `flutter_detected: false`.
- Extracted base APK `com.http.sudoku.apk` SHA-256: `df5dc2e5764bdd1e47392732aab21ee874e301052674f02530c009d57fcebaa2`.
- REA `identify_flutter_build` on base APK (evidence `ev_18dccaf9c7b07e932ac443f41f248b3afa01cf7a55f67d998cc7700d01e59f48`): `flutter_detected: false`, no `lib/*/libapp.so`.
- REA `inspect_artifact` (evidence `ev_cac88575f123545f7df7391ce0c5b4d1f68b634cca0c546afb7160c7477df3ba`): 2,204 entries examined (complete-within-view).
- REA `inspect_apk_signature` (evidence `ev_6208bf455a4798c12a37923e17b2d932ddf3665af437808f446b75c911549cd7`): v1/v2/v3 signers agree, cert SHA-256 `c455c74e...270e51`, source stamp present, `self_consistent: true`.
- `manifest.json`: `package_name=com.http.sudoku`, `name=Sudoku`, `version_name=2.8.2`, `version_code=238`, `min_sdk_version=23`, `target_sdk_version=36`, permissions include `com.android.vending.BILLING`, `com.google.android.gms.permission.AD_ID`, `INTERNET`, `ACCESS_NETWORK_STATE`, `VIBRATE`, adservices permissions.
- APK contents: `classes.dex` (6,751,620 bytes), `AndroidManifest.xml`, `resources.arsc`, 96 layouts, 203 drawables, `billing.properties` (`version=8.3.0`), Google Mobile Ads/Firebase/Play Games properties; no custom `.so` libraries in base; no Lottie/audio assets.
- Custom classes retained in DEX: `com.http.sudoku.{MainActivity,MainApplication,ModeSelectActivity}`, `cz.romario.opensudoku.game.*` (`Cell`, `CellCollection`, `CellGroup`, `CellNote`, `FolderInfo`, `SudokuGame`), commands (`AbstractCommand`, `AbstractCellCommand`, `SetCellValueCommand`, `EditCellNoteCommand`, `FillInNotesCommand`, `ClearAllNotesCommand`, `CommandStack`), GUI activities (`SudokuPlayActivity`, `SudokuListActivity`, `StatsActivity`, `GameSettingsActivity`, `SudokuBoardView`, `IMControlPanel`, import/export/file/folder activities).
- SQLite DDL strings: `sudoku` table (`data Text`, `puzzle_note Text`) and `game_result` table (`mode`, `finished_at`, `time_ms`, `hints_used`, `mistakes`).
- Hint strings/resources (from `resources.arsc` map):
  - `hint_offer_title` = “Need a hint?”
  - `hint_offer_message` = “Watch a short ad to get %1$d hints. You have %2$d ads left today.\n\nPuzzles solved with a hint do not count towards your best time or the leaderboard.”
  - `hint_offer_watch` = “Watch ad”
  - `hint_none_left_title` = “That is all for today”; `hint_none_left_message` = “You have used every hint available today. A free one arrives at midnight.”
  - `hint_ad_unavailable_title` = “No ad ready”; `hint_ad_unavailable_message` = “There is no ad available right now. Try again in a moment.”
- Hint state identifiers in DEX strings: `hint_balance`, `hint_day`, `hint_ads_today`, `midnight_offset`, `ad_reward`, `create_rewarded_ad`, `load_rewarded_ad`, `show_rewarded_ad`, `create_interstitial_ad`, `load_interstitial_ad`, `show_interstitial_ad`, `show_welcome_popup`.
- Stats SQL in DEX: `SELECT MIN(time_ms) FROM game_result WHERE folder_id=? AND hints_used=0`.
- Settings resource XML keys: `fill_in_notes_enabled`, `highlight_wrong_values`, `highlight_completed_values`, `highlight_touched_cell`, `im_numpad_move_right`, `screen_border_size`, `show_hints`, `show_number_totals`, `show_time`, `sound_enabled`, `vibrate_enabled`, `theme`, `color_glyphs`.
- Theme values in string pool: `Slate`, `Warm paper`, `Wood`, `High contrast`, `Blue ink`; keys `theme_names`, `theme_codes`.
- Stats/mode/notes strings: `fill_in_notes`, `fill_in_notes_summary`, `clear_all_notes`, `clear_all_notes_confirm`, `set_checkpoint`, `undo_to_checkpoint`, `undo_to_checkpoint_confirm`, `stats_title` = “Your progress”, `stats_best`, `stats_form`, `stats_spread`, `stats_faster`, `stats_slower`, `stats_need_more` = “Play a few more to see a trend”, `stats_leaderboard`, `sd_mode_color` = “Colour Sudoku”, `sd_mode_number` = “Number Sudoku”, `sd_pick_mode` = “Choose how you want to play”.
- Ad units in DEX: `ca-app-pub-9204421967503660/3533950399`, `/4988037837`, `/7181991566`, `/7565998087`, `/8671167202`; manifest app id `ca-app-pub-9204421967503660~9653105376`.

### 12.3 Flutter implementation evidence

- New/modified source files and tests listed in the final implementation summary; all tests pass via `flutter test`.
- Test coverage includes: candidate computation, all placement/elimination techniques, preferred-cell hinting, logical solve correctness, mistake analysis and conflict highlighting, undo/redo/checkpoint, manual/auto notes and persistence, smart-hint and elimination application, solution reveal, completion via hint and digit, strict mistakes, entitlements (free/premium/verified/persisted), statistics aggregation/streaks, gameplay settings persistence/clamping/corruption tolerance, 6×6 custom clue uniqueness, saved-game backward compatibility/offline repositories, widget animation state transitions, notes-mode pad copy, and premium hub rendering.
- Verification run: `dart format .` (0 changed after formatting), `flutter analyze` (0 errors, 0 warnings; 34 info-level notices, mostly Flutter SDK `material.dart` deprecation notices and one pre-existing unnecessary import), `flutter test` (44/44 passed).

### 12.4 Modified and added files

**Modified**
- `lib/main.dart`
- `lib/app.dart`
- `lib/features/sudoku/application/sudoku_game_controller.dart`
- `lib/features/sudoku/data/sudoku_six_engine.dart`
- `lib/features/sudoku/data/sudoku_twelve_engine.dart`
- `lib/features/sudoku/domain/sudoku_saved_game.dart`
- `lib/features/sudoku/presentation/pages/sudoku_game_page.dart`
- `lib/features/sudoku/presentation/pages/sudoku_home_page.dart`
- `lib/features/sudoku/presentation/widgets/how_to_play.dart`
- `lib/features/sudoku/presentation/widgets/mistake_and_game_over_dialogs.dart`
- `lib/features/sudoku/presentation/widgets/number_pad.dart`
- `lib/features/sudoku/presentation/widgets/sudoku_grid.dart`
- Formatting-only (via `dart format .`): `lib/features/sudoku/presentation/widgets/animated_success_dialog.dart`, `confetti_burst.dart`, `mascot.dart`, `rule_example_demo.dart`, `lib/theme/app_theme.dart`
- Note: `analysis_options.yaml` had an `analyzer.exclude` block present in the working tree from outside this task; it was left as-is.

**Added**
- `SUDOKU_PREMIUM_REA_ANALYSIS.md`
- `lib/features/sudoku/domain/sudoku_logic.dart`
- `lib/features/sudoku/domain/sudoku_stats.dart`
- `lib/features/sudoku/presentation/pages/gameplay_settings_page.dart`
- `lib/features/sudoku/presentation/pages/sudoku_stats_page.dart`
- `lib/settings/gameplay_settings.dart`
- `lib/features/premium/domain/premium_feature.dart`
- `lib/features/premium/domain/feature_policy.dart`
- `lib/features/premium/data/entitlement_repository.dart`
- `lib/features/premium/application/entitlement_controller.dart`
- `lib/features/premium/presentation/premium_gate.dart`
- `lib/features/premium/presentation/premium_features_page.dart`
- `test/entitlement_test.dart`, `test/gameplay_settings_test.dart`, `test/persistence_test.dart`, `test/sudoku_engines_test.dart`, `test/sudoku_game_controller_test.dart`, `test/sudoku_logic_test.dart`, `test/sudoku_stats_test.dart`, `test/widget_animation_test.dart`, `test/support/fixtures.dart`
