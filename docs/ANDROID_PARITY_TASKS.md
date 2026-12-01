# Android parity: tasks

The [v2 audit](ANDROID_PARITY_AUDIT_V2.md), split into tasks an agent can pick up one at a time.
Phases are ordered by dependency. Within a phase, tasks can run in any order unless "Needs" says
otherwise.

Each task points at the audit section that has the detail, including `file:line` references:
- `shell` = [`v2/shell.md`](android-parity/v2/shell.md)
- `learning` = [`v2/learning.md`](android-parity/v2/learning.md)
- `tutor` = [`v2/tutor-skills.md`](android-parity/v2/tutor-skills.md)
- `making` = [`v2/making-work.md`](android-parity/v2/making-work.md)
- `icons` = [`icons.md`](android-parity/icons.md)
- `caps` = [`platform-capabilities.md`](android-parity/platform-capabilities.md) (iOS entitlements and
  background modes → Android permissions, service and job types)

Effort: S ≈ a day or two, M ≈ a few days to two weeks, L ≈ three weeks or more. L tasks list
their own sub-steps; take one sub-step per session.

## How to work a task

1. **Start.** Read this file, the audit section the task names, and the `swift-android-skip`
   skill. Check that no other session is in the worktree (`git status --short`, file mtimes).
2. **Branch and commits.** Work on `android-port` in `~/ws/die-kartei-android`. Kyle's docs-site
   work is staged in the same index, so commit with
   `git add <paths> && git commit --only <paths>`. Never use a bare `git commit`.
3. **iOS behaviour doesn't change.** iOS-side edits are moves: types into Foundation-only files,
   protocols with adapters. Shared logic goes into the core; don't copy an iOS flow into an Android
   view.
4. **Gates before every commit:**
   - iOS build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build …
     -skipPackagePluginValidation -skipMacroValidation`
   - the iOS tests that touch what you moved
   - `scripts/check_android.sh` (also run by pre-push)
   - the Android build
   - the app on the phone or emulator
5. **Check on a device.** Pixel 9a: `~/bin/hermes-android unlock`, raise the screen timeout,
   drive it with `docs/android-parity/tools/device/px.py`, then `hermes-android done`.
   - Take screenshots of what changed.
   - Check logcat for FATAL.
   - For anything that persists, restart the app and check it's still there.
6. **Person-only checks.** Anything only a person can verify (real voice, a second device, a file
   from iOS) goes into `android-parity/manual-tests.md` as a checklist entry.
7. **Finish.**
   - Tick the task in the table below with the commit hash.
   - Push.
   - Report to Kyle what runs, with screenshots, and anything left.

## Progress

| Task | Title | Effort | Needs | Done |
| --- | --- | --- | --- | --- |
| 0.1 | Merge main | S | – | eaeec1b, 2f7047c |
| 0.2 | Guardrails: icon check and accessibility in `check_android.sh` | S | 0.1 | 7113a7f |
| 0.3 | Icon licences, two new names, app images | S | 0.1 | 0d77d99 |
| 0.4 | Background-work module: notifications, jobs, foreground services | S–M | – | e6b5ded |
| 0.5 | Spike: llama.cpp on the Pixel's GPU (Vulkan) | S | – | a43321d |
| 1.1 | Model download survives the screen lock (a user-initiated job) | S–M | 0.4 | 9661abc |
| 1.2 | Card fronts don't show the gender | S | – | e0ed7e0 |
| 1.3 | Chat fixes: auto-play, due-word reviews, correction English | S | – | 061b39b |
| 1.4 | The voice reports when it really finishes | S | – | 4c5a30f |
| 1.5 | Accessibility pass on every Android screen | S | 0.2 | 1ee4e56 |
| 1.6 | Small mismatches: Coach thresholds, Galgenmännchen colours, Library level rows | S | – | 1ee4e56 |
| 2.1 | Shared-screens test: three iOS view files on Android | S | 0.1 | 88af402 |
| 2.2 | Shared theme tokens (`AppTheme`, `ThemedBackground`) | M | 2.1 | 0a8bb13 |
| 2.3 | Tutor status behind a protocol (`MLXModelManager`, `MLXGenerationService`) | M | 2.1 | d219a2c |
| 2.4 | `SpeechPlayer` in the core | M | 1.4 | 591a875 |
| 2.5 | Skip shims and the shared-views prune step | S | 2.1 | cf6f611 |
| 3.1 | Home: For You / All Activities, Up Next, the tutor card | M | 2.2 | 12b56bb |
| 3.2 | Settings shell as iOS | S–M | 2.2 | d036adf |
| 3.3 | Library as iOS | S–M | – | cce767d |
| 3.4 | Drills: answer colours, auto-advance, titles, navigation | S | – | 194a417 |
| 3.5 | Cards: Default and Leitner, counter, deck start | S–M | 1.2 | 9bac4a2 |
| 3.6 | Gespräch polish and an Interview option | S–M | 1.3 | fe9dcb2 |
| 3.7 | Zahlen-Diktat feedback as iOS | S | – | 5d2299f |
| 4.1 | Placement check in the core | S | 0.1 | 20792b6 |
| 4.2 | Onboarding and the placement UI | M | 4.1, 3.2 | dbb63c6 |
| 5.1 | Kasus value-type split | M | 0.1 | bf144f4 |
| 5.2 | Kasus path: units, drills, stories, progress | L | 5.1 | 166c99a, 5f37dfa, 3d95d90, 0ccf313, e8497d2 |
| 5.3 | Wortschatz hub | M | – | b9081a4 |
| 5.4 | Präpositionen depth | M | 5.1 | ccec683 |
| 5.5 | Endings reference and Die Tabelle | S–M | 5.1 | 4421966 |
| 5.6 | Der · Die · Das setup and stats; Card Matching | S–M | – | 678933e |
| 5.7 | 3D stills | S | – | 217f197 |
| 6.1 | XP, level card, goal ring | S–M | 3.1 | 5286341 |
| 6.2 | Badges, celebrations, streak calendar, Fortschritt | M | 6.1 | ef7cea1, 60a3466, c461a3d, 905a24c, 72a18da, 1fd0edf, c29da4f |
| 6.3 | Reminders | S–M | 0.4 | 0557359 |
| 7.1 | RAM check and model advice (the download moved to 1.1) | S | 1.1 | 6eea561 |
| 7.2 | Voices: system voice picker with in-app download | S–M | 2.4 | 3d2c4c2, da8f557 |
| 7.3 | Conversation setup depth | S–M | 2.3 | 7a39a53 |
| 7.4 | Stammtisch | S | 1.4, 7.3 | a15c799 |
| 7.5 | Chat report depth | S–M | – | 5b019c4 |
| 7.6 | Diktat and Hören stats | M | – | e36729e |
| 7.7 | Galgenmännchen setup, motifs, summary | S–M | – | 507c38b, 93178bf |
| 8.1 | Stories (Lesen) | L | 2.4 | 0255eb9, 55b0f71, 8238023, 7dbd091, af59602, deb11df, 3fa8af4, 2641b21, d8717f0, b4a3d55 (pictures, layouts: phase 9) |
| 8.2 | Schreiben typed | M | – | 24cfa6c |
| 8.3 | Schreibblatt on the phone | M | 0.1 | 926f7dd |
| 8.4 | Deutschkurs basics | M | – | 85ae34b |
| 8.5 | Job prep from pasted text, Lebenslauf | S → M | 3.6 | 8c02d25 |
| 9.x | Platform modules (text intake, ink, 3D, themes and fonts, Drive sync, pictures) | L | – | |

---

## Phase 0: line up

### 0.1 Merge main
- Merge `origin/main` into `android-port`; main has 3 Schreibblatt commits.
- Run `python3 scripts/core_sync.py --prune` to see whether the portable set changed.
  (Done: `ClozeSession`, `GermanBasicWords` and `GermanStem` joined; 119 core files.)
- **Done when:** all gates pass and the app runs on the phone.

### 0.2 Guardrails
- Add `python3 scripts/android_symbols.py --check` to `scripts/check_android.sh`.
- Add an accessibility lint to the same script: fail on an `Image(systemName:)` in
  `DieKarteiAndroid/Sources/DieKartei` that is neither decorative (`.accessibilityHidden(true)`)
  nor inside a labelled control. Start it as a warning, and make it an error after 1.5.
  (Done: `scripts/android_a11y_lint.py`; `ANDROID_A11Y_STRICT=1` or `--strict` makes it an error.
  It found 15 icons, the list for 1.5. `Label(_, systemImage:)` isn't linted, but TalkBack reads
  its symbol name too, e.g. "tray.and.arrow.down" next to Import deck in Library: 1.5 should
  cover Labels.)
- **Done when:** both run in pre-push, and a deliberately broken icon name fails the check.
- Detail: `icons` §6, audit v2 "Icons" items 3 and 1.

### 0.3 Icon licences, two new names, app images
- **Licences:** show `Resources/ICON_LICENSES.txt` in Settings ▸ Sources & Credits (Apache-2.0
  for Material, MIT/ISC for Phosphor, Lucide and Tabler).
- **Two new names:** add `plus.square.on.square` and `square.and.arrow.down.on.square` to
  `icon-map.csv` and regenerate.
- **App images:** copy into the Android `Module.xcassets`:
  - the model and source logos (`logo-*`, `github-mark`);
  - `figur-still`;
  - the `pyramid-icon-*` imagesets (34 in the iOS catalog, not 37).
- **Done when:** the licences screen shows the notices, `--check` passes, and a logo renders in
  Settings ▸ Tutor Model.
- Detail: audit v2 "Icons" items 2, 4 and 6.

### 0.4 Background-work module
Android's equivalents of the iOS entitlements and background modes, as one bridged Kotlin module
the features call. Which iOS key maps to what: `caps`.
- A transpiled module (like `GermanVoice`) with:
  - notification channels (downloads, reminders) and a `POST_NOTIFICATIONS` request helper,
    asked at the moment a feature needs it;
  - a user-initiated data transfer job on API 34+ (`RUN_USER_INITIATED_JOBS`), with a WorkManager
    `setForeground()` + `dataSync` fallback below 34;
  - a foreground-service helper for tutor work started by a tap (`specialUse`, with its reason).
- Manifest entries only for what this module uses. Check the merged manifest afterwards.
- **Done when:** a test job runs with the screen locked on the Pixel and shows its notification,
  and nothing is asked at launch.
- (Done: `BackgroundWork` in the GermanVoice module, Settings ▸ About ▸ Background check in debug
  builds; results in `caps` § Status.)

### 0.5 Spike: the tutor on the GPU
- Build llama.cpp's Vulkan backend as one more `GGML_BACKEND_DL` library and load it on the Pixel
  (Mali GPU; the OpenCL backend is for Adreno).
- Compare tokens/s and first-token time with the CPU (~11 tok/s, E2B Q4_K_M).
- **Done when:** the numbers are in `caps` § GPU with a keep-or-drop call. There's no permission to
  add either way.
- (Done: GPU prefill +35 %, generation −13 %, same output; the call is to keep the CPU and revisit
  for long fresh prompts. `caps` § GPU, scripts in `android-parity/tools/gpu/`.)

## Phase 1: bugs (each S)

### 1.1 Model download survives the screen lock
- Run the download as 0.4's user-initiated job, with progress in its notification and in the row.
- Auto-resume with backoff when the connection drops, instead of stopping at "Could not resolve
  host" (the `.part` resume already exists).
- Show the download state in the row (paused, how much is saved, tap to continue).
- **Done when:** on the Pixel, a model download started and left to lock the screen finishes
  without a tap.
- Detail: `tutor` "Model download", `shell` "Model & Downloads"; `TutorStore.swift:70-89`,
  `GGUFDownloader.swift:38`.

### 1.2 Card fronts don't show the gender
- Hide the article and the gender tint on the front, and speak the bare noun.
- Keep iOS's „der · die · das?“ prompt behaviour (`FlashCardView.swift:163-179`).
- **Done when:** a noun card front shows only the word, and the back shows the article in its
  colour.
- Detail: `learning` "A review"; `DeckViews.swift:326-335`.

### 1.3 Chat fixes
- **Auto-play:** pass `autoPlayReplies` from `ChatPrefs` into `MemoryConversationHost`
  (`TutorViews.swift:284`).
- **Reviews:** pass the review tracker into the session, so due words used in a chat count as
  reviews (`TutorViews.swift:299`).
  - Found in the 1.2 session: iOS's tracker (`ConversationReviewTracker`,
    `Services/SpacedReviewService.swift`) holds SwiftData `SavedCard`s, so Android has none yet.
    Move its pending/match/credit logic into the core behind a closure that advances a card, then
    back it on Android with `StudyStore`'s due words (and add the due words to the config).
- **Correction English:** show it when the setting is on.
- **Done when:** with Auto-play on, replies are read aloud; using a due word moves its due date;
  corrections show the English when the setting is on.
- Detail: `tutor` "Gespräch", "Bericht".

### 1.4 The voice reports when it really finishes
- `GermanVoice` gets an `UtteranceProgressListener`: start, word ranges (`onRangeStart`) and done.
- `AndroidSpeechOutput` calls `onFinish` and `onWord` from it instead of right away
  (`TutorViews.swift:172-175`).
- **Done when:** auto-play waits for one reply to finish before the next starts, and the speaking
  state clears when the voice stops.
- Detail: `tutor` "Speech out and voices".

### 1.5 Accessibility pass
- Label every icon-only button: speaker, mic and keyboard, pin and archive, ⓘ.
- Mark decorative icons hidden.
- Give the Galgenmännchen keys their letter as the label.
- **Done when:** the lint from 0.2 is an error and passes. With TalkBack on the Pixel, Home,
  Karten, Spiele and Gespräch read words, never symbol names.
- Detail: audit v2 "Fix first" item 5, `shell` cheap fix 1, `tutor` cheap fix 2.
- **Notes (done):** SkipUI reads a symbol's asset name, and an `.accessibilityLabel` on the icon
  or its Button only adds a node next to it. So icon-only controls use `.spokenAs("…")` and
  labelled ones `Label(_, decorativeSystemImage:)` (both in Palette.swift); the lint enforces
  both and is now an error in check_android. `tools/device/a11y_dump.py` lists what a screen
  exposes and flags symbol names: Home, Karten, Spiele, Gespräch, Library, Coach read 0.

### 1.6 Small mismatches
- **Coach's Notes:** use iOS's thresholds and labels (0.15 / 0.4; "Solid / Getting there / Needs
  work").
- **Galgenmännchen keyboard:** no green for hits (the app's no-green/red rule).
- **Library:** stop showing "gelernt" per Goethe level. The levels share words, so the counts
  mislead. Move them to Vocabulary, as iOS does.
- Detail: `tutor` "Coach's Notes", "Galgenmännchen"; `shell` "Library".
- **Notes (done):** the bands live in the core as `GrammarStanding` (iOS's row uses it too), and
  Android's row is laid out like iOS's (names, status, bar, sample; not the mini-lesson). The
  keyboard follows iOS: accent for a hit, faded for a miss. Library lists decks, chats and
  phrases; the per-level counts stay in Karteikarten and Settings ▸ Wortschatz.

## Phase 2: one set of screens

Read the audit's "The bigger lever: one set of screens" first. If 2.1 doesn't work out, skip
2.5, port phase 3 as Android views, and record why in the audit.

### 2.1 Shared-screens test
- Symlink `FilterPill`, `HangmanKeyboardView` and `ArticleRulesSheet` from `german-ai-flashcards/`
  into the Android `DieKartei` module.
- Replace Android's own versions with them: the Library chat filters, the Galgenmännchen keys, and
  the der/die/das rules sheet.
- **Done when:** the three render on the Pixel and behave as on iOS, and iOS still builds
  unchanged. Write the result, with screenshots, into the audit section.
- Candidates: `v2/shared-views-ranked.md` (score 0).
- **Notes (done):** it works; what it took (implicit core import, a shim file for theme and API
  gaps, small iOS-file edits, a SkipFuseUI crash on `AccessibilityTraits` literals) is in the
  audit's "Result of the test". Linked files live in `Sources/DieKartei/SharedViews/`.

### 2.2 Shared theme tokens
- Move `AppTheme` and `ThemedBackground` (used by 55 view files) into files both apps compile.
- Only System, Light and Dark need to work on Android at first.
- **Done when:** the score-1 views that only needed these compile on Android. Re-run
  `tools/shared_views.py` and paste the new counts into the audit.
- **Notes (done):** shared files plus a platform file per side (`AppTheme+Platform.swift`);
  light/dark colours via generated colour assets (`scripts/android_colors.py`). Wortschatz ▸ ⓘ
  shows iOS's sheet; `GestureHelpSheet` compiles; `ReflexivPronounTable` needs `Grid` (2.5).
  Details and counts: the audit's "The theme on Android".

### 2.3 Tutor status behind a protocol
- Add a protocol for what views read from `MLXModelManager` and `MLXGenerationService`:
  - the loaded model;
  - the download state;
  - "is a tutor available";
  - the selected model id.
- iOS adapts its managers to it, and Android's `TutorStore` adopts it.
- **Done when:** a shared view that shows tutor state (e.g. `DocumentTutorPicker` or
  `ModelLoadingIndicator`) runs on both apps.
- **Notes (done):** `TutorStatus` (core) covers the runtime: loaded model, loading, download
  progress / info / bytes, start time, error, cancel, and `isTutorAvailable`.
  `MLXGenerationService` already had every member; `TutorStore` maps its download and load onto
  it. `ModelLoadingPanel`, `ModelLoadingIndicator` and the chat's `ModelLoadingBanner` (moved out
  of ConversationView.swift) run on both apps: Settings ▸ Tutor Model while loading, and the chat.
  The *selected* model isn't in it: iOS keeps four choices on `MLXModelManager` with its other
  settings, so it moves with those (the settings object is the next blocker, 45 uses of
  `germanLevel` alone).

### 2.4 `SpeechPlayer` in the core
- Put iOS's `SpeechService` behind a shared `SpeechPlayer` protocol, with no change for iOS users.
- Android backs it with `GermanVoice` (after 1.4).
- Detail: v1 audit "Voices", "How it works underneath".
- **Notes (done):** `SpeechPlayer` (core) is `speak(text, slow, onWord, onFinish)` and `stop()`;
  the chat's `SpeechOutput` now extends it instead of repeating them. iOS: `SpeechService` conforms
  in `SpeechPlayer+Platform.swift`; Android: `GermanVoicePlayer` (was `AndroidSpeechOutput`) in a
  file of the same name. Each side has `AppVoice.player`. The shared flow is the Hören room's
  `HoerenPlayer` (now in the core, with tests): iOS's Zahlen-Diktat and Diktat use it unchanged,
  and Android's Zahlen-Diktat now plays through it (Stopp while speaking, no auto-advance on a
  stop). Left: no iOS *view* file got linked: the ten that call `SpeechService` all have bigger
  blockers (MLX, SwiftData, `ConversationEngine`). They switch to `AppVoice.player` when they're
  linked. Segments, pause and the lock screen stay on `SpeechService` (iOS's segment play is an
  iOS-only `HoerenPlayer` extension) until stories (8.1) need them on Android.

### 2.5 Skip shims and the prune step
- **Shims:** `karteiPulse` and other no-op stand-ins for `symbolEffect`, `contentTransition` and
  `sensoryFeedback` (pattern in `icons` §6). Adopt them in the iOS files with no visible change.
  Also an Android `Grid`/`GridRow` (SkipUI has none; 24 iOS files use it, `ReflexivPronounTable`
  among them). Shims go in `SharedViews/IOSViewShims.swift`.
- **Mechanical iOS edits the prune step should make or report** (found in 2.1/2.2): no `private`
  on view types and their state, `#Preview` under `#if !os(Android)`, `Label(_, systemImage:)` →
  `decorativeSystemImage:`, no `AccessibilityTraits` array literals.
- **List:** a `shared_views.txt` list.
- **Prune step:** a `core_sync.py --views --prune` (or a sibling script) that links the listed
  iOS view files, builds for Android and drops failures.
- **Done when:** it runs in `check_android.sh`, and the score-0 and score-1 views are linked.
- **Notes (done):** `DieKarteiAndroid/shared_views.txt` lists the linked iOS files;
  `scripts/shared_views_sync.py` relinks them, `--check` (in `check_android.sh` and the pre-push
  hook) fails when links and list disagree, `--fix FILE` makes the safe edits (`private` off view
  state, `#Preview` guarded), and `--prune` (slow, by hand) adds candidates, builds with
  `skip android build` (~30 s a round), drops what fails and writes each drop's first error into
  the list. 42 files are linked now (14 before). The shims (`IOSViewShims.swift`) gained a real
  `Grid`/`GridRow`: columns are measured, as wide as their widest cell, stretchy cells share
  what's left. Die vier Fälle now shows iOS's `CaseEndingsTable` with its three lenses in place of
  Android's copy. No-op stand-ins: `symbolEffect`, `contentTransition`, `symbolRenderingMode`,
  `accessibilityElement`, `accessibilityHint`, `textSelection`, `contentShape`,
  `Binding.animation`, plus `.quaternary` and Font's `monospacedDigit()`. `sensoryFeedback` and
  `ViewThatFits` were never missing (SkipFuseUI has them), and the ranker's `Grid(` also matched
  `LazyVGrid(`, so "24 files" was 8. The iOS files need no `karteiPulse`: the stand-ins carry
  SwiftUI's names. Moves (behaviour-neutral): `WordClass`, `StoryGenre` and `KasusTableCell` into
  core files; `CEFRLevelChip` and `CaseEndingsTable` (with `CaseLabel`, `GenderTag`) into files of
  their own; `spokenAs` shared; a `ThemeSystemColor.separator` token. Not linked, with the reason:
  `TappableText` (no `backgroundColor` attribute in SkipFuseUI), `ModelEmphasisUI` /
  `ModelGuideSheet` / `JobContextInfoSheet` (`MLXModel+Descriptors` and `MemorySaver`, which
  import MLX),
  `KasusReference` (`safeAreaInset` is unavailable), `MeasurementsView`, `StoryListFilterBar`,
  `KarteikastenChart`, `ConversationListFilterBar`, `CardDeckView+Validation`,
  `IllustratingDeckView` (SwiftData behind them), `StammtischBar` (`ConversationEngine`),
  `KasusMnemonicsView` / `PrepositionRulesSheet` (the RealityKit scene). Debug builds have
  Settings ▸ About ▸ Shared views to look at linked views no screen shows yet.

## Phase 3: look like iOS

Where an iOS file can be shared (phase 2), share it instead of editing the Android copy.
Detail for each item: the audit's "Cheap UI differences" and the area files.

### 3.1 Home
- For You / All Activities picker and tile grid.
- "Up Next" with Start, from `TodayPlanner`. Split its SwiftUI parts so the planner joins the core.
- The "Kein Tutor geladen" card.
- Icons and subtitles from `ActivityCategory` / `HoerenTile`.
- Detail: `shell` "Home".
- **Notes (done):** Home is iOS's hub: the For You / All Activities picker (iOS's key
  `home.showAllActivities`), the tutor card, Up Next with Start and "Also good right now", the
  category tiles and the wide Hören card. Shared now: `TodayPlanner` (into the core: the row colour
  is a `TodayAccent` name, `Foerderplan`'s value types and `RoomSymbol` moved out so it imports
  Foundation only), `ModelReadiness` (core; `current` is per app in `ModelReadiness+Platform.swift`),
  and three linked view files: `TodayRows.swift` (the Up Next card and rows), `ActivityCategoryTile.swift`
  (`ActivityCategory`, its tile and `ActivityRow`) and `ModelNudgeBanner.swift` (the tutor card's
  wording and look; iOS's `ModelUpgradeNudge` uses it). Android feeds the planner from its stores
  (the Goethe deck's due and new words, the coach's shaky grammar, the streak) and drops picks it
  has no screen for; a weak spot opens Android's drill where there is one (Artikel, Präpositionen,
  Perfekt), else iOS's 30-second lesson. "Get the teacher" opens Settings ▸ Tutor Model; the card
  quotes the GGUF size and picks the tutor by RAM as iOS does. Left: Reading and Batch tiles and
  the wide Job prep, Deutschkurs, Schreibblatt, Zeichnen and Schreiben cards (not ported); the
  Level card, streak calendar, This Week and Monatsbericht (6.1, 6.2); "Review N due cards" for
  imported decks (needs a review across decks); `listRowInsets` is unavailable in SkipFuseUI, so
  the picker row keeps the list's inset; `ActivityRow`'s chip loses its `.tint` background on
  Android. The tiles' subtitles are iOS's, so Vocabulary mentions matching and Spiele
  Kreuzworträtsel, which Android doesn't have yet.

### 3.2 Settings shell
- Panes from `SettingsPane`: icons, grey summaries and groups, plus a Model group with "Model &
  Downloads".
- Your Level as a push screen (A1–C1).
- A download badge on the tab.
- What's New, Feedback and Rate.
- Hide engine stats from learners.
- Footer listing the rooms that aren't on Android yet.
- **Notes (done):** Settings is iOS's list: the `SettingsHeader`, then iOS's groups in iOS's
  order, each row with iOS's icon and grey summary. The pane list (`SettingsPane`: cases, groups,
  titles, icons) moved into the core (`SettingsPaneCatalog.swift`); which panes each app has, their
  summaries and screens stay per app (`SettingsPane.swift` on iOS, `SettingsPane+Android.swift`).
  Shared view files: `SettingsPaneLabel` (the row; iOS's `SettingsPaneRow` uses it),
  `DownloadBadge` (out of NavBar.swift), `SettingsHeader`, `WhatsNewView` and `FeedbackSection`.
  The What's New value types moved to the core (`WhatsNewRelease.swift`); Android reads its own
  notes, `Resources/whats_new_android.json`, since iOS's describe iOS features. Your Level is a push
  screen with the shared `LevelChoiceList` (A1–C1, writes `german.level` and the declared flag; the
  Goethe screens clamp to B1). "Tutor Model" is now Model & Downloads in its own group; the Model row
  carries the pie while a model downloads or loads, and the Settings tab a small badge ("↓", or "…"
  while connecting or loading; a tab badge here holds text only, so no pie). The tabs became
  `tabItem` views for that: SkipFuseUI's `Tab` has no `badge`. Engine stats (threads, tokens/s) show
  in DEBUG builds only, on the model screen and under Satz prüfen. Appearance (System/Light/Dark),
  Voice, Flashcards, Conversation with Coach's Notes, Sources, and the DEBUG Background check and
  Shared views rows (under Developer) all stay. Each pushed screen wears the header, as on iOS.
  Left: Rate (the Android app isn't in a store; a Version row sits in its place), Your Level's
  "Not sure" section (needs the placement check, 4.2), iOS's themes, Reminders, Sync, Gamification,
  Stories, Speicher and the keyboard (named in the footer, with the rooms Home doesn't have),
  re-tap-to-root and Settings deep links beyond the model screen. SkipUI's List draws Sections
  made by a `ForEach` as single rows, so Android lists the five groups one call each.

### 3.3 Library
- Decks / Chats / Phrases segments.
- iOS deck rows ("Last: c/t — % — time") and empty states.
- Mix decks later (M).
- **Notes (done):** The Library has iOS's segments (Decks, Chats, Phrases) and iOS's rows. What a
  row says moved into the core (`LibraryRowFacts.swift`: `DeckRowFacts`, `DeckResultFacts`,
  `ConversationRowFacts`, `DeckSource`, `DeckKind.rowSymbol`, and builders from Android's records);
  iOS's `QuizResult`, `SavedDeck` and `ChatConversation` helpers now call it. Shared view files:
  `LibraryRows.swift` (the deck row, the Examples/Verbs/Conjugations legend, the mode icon and the
  ⓘ sheet's Overview and Quiz History list, out of `UnifiedLibraryView`), `ConversationRowContent`
  (the chat row; iOS's `ConversationRow` wraps it) and `ConversationListFilterBar` (its
  `FilterableChat` conformance moved to ChatConversation.swift). Android keeps its stores
  (`DeckLibrary`, `ChatHistory`, `PhraseBook`). Empty states are iOS's titles and icons; the
  descriptions say what Android can do (no deck generation yet, so "import or make from your
  phrases"). The Phrases segment got iOS's intro row, empty state and row layout. The picker sits
  at the top of each list, under the title, not in the top bar as on iOS: here the bar also holds
  Phrases' two buttons, and a segmented picker outside a list drew blank. Left: Mix decks (M), the
  Reading segment (stories, papers, scans, job postings, handouts aren't on Android), the Course
  swipe (no courses), deck sources and the picture-drawing line (no such decks on Android), the
  paused-session badge (Android has no pause), and iOS's floating + for phrases (Android keeps the
  toolbar +). Import deck stays as a row: iOS imports through open-in only.

### 3.4 Drills
- der/die/das and Präpositionen: fill the answer in its gender or case colour, and auto-advance on
  a correct tap.
- Titles: „Der · Die · Das“, „Grammatik · Grammar“.
- Lückensätze under Präpositionen ▸ Fill in the Blank.
- Lesson pager dots.
- Re-tapping a tab pops to its root.
- **Notes (done):** Der · Die · Das and the Kasus drill are now iOS's own views, linked
  (`ArticleGameView`, `PrepositionCaseGameView`), launched full screen as iOS launches them: answers
  fill in their gender or case colour, the rest dim, a right tap moves on by itself (iOS's 600 and
  700 ms), a miss shows the hint and waits for Weiter; timer, streak flame, progress bar and the
  round summary come with them. iOS-file edits to make them build: the Combine timer became a
  shared `onEverySecond` modifier (a task loop on Android), the two private `ShakeEffect`s one
  shared file (no shake on Android: SkipUI has no `GeometryEffect`), two `ThemeSystemColor` tokens
  (`gray5`, `tertiaryFill`) and `overlayCard` for the summary (iOS's material; Android's material
  draws see-through, so there it's the opaque surface). How a round is drawn (dedupe, minimum 4,
  tricky items up to half) moved to the core (`DrillRoundSampling.swift`, with
  `ArticleGameService.goetheQuestions` and both `session(…trickyKeys:)` builders); iOS's SwiftData
  `session` calls it. Präpositionen is a hub as on iOS: the three Kasus drill rounds, Fill in the
  Blank with the four Lückensätze sets (iOS's shared `GrammarMultipleChoiceView`, which on iOS too
  marks right/wrong in green/red), and the rules sheet (`PrepositionRulesSheet`, linked; its 3D
  scene is skipped through an Android `PrepositionScene` stand-in, and its four case sections are
  emitted one call each). Titles: „Grammatik · Grammar“, „Der · Die · Das“, „Lektion · Akkusativ“.
  The lesson pager has iOS's dots and Zurück / Weiter footer; the last card says Done, since iOS's
  „Üben · Practice: Rollen“ drill isn't on Android. Re-tapping Home, Grammar or Settings pops to the
  root, and Home pops on arrival, by iOS's rule (`MenuTab`, now in the core with
  `popsToRootOnReselect` / `popsToRootOnArrival`; iOS's ContentView reads them). Found on the way:
  the app lacked `VIBRATE`, so the first game buzz closed it. Left: per-noun and per-preposition
  history (so no tricky re-ask, personal best or lifetime "missed ×N"; the summary lists this
  round's misses), the setup screens and options (5.4, 5.6), the 3D scenes and stills (5.7), a
  Haptics setting (Android reads iOS's key, default All), the lesson's Merkhilfe card styling and
  3D scene (Android keeps its own lesson view until the Kasus split, 5.1). The Perfekt drill is
  Android-only and keeps its green/red buttons.

### 3.5 Cards
- "Default" in place of "Classic".
- Leitner mode (session number = saved results count).
- Tinted Anki buttons on user decks.
- "N / M" counter with elapsed time.
- Word-type pill.
- English-first, pause and resume, summary, and a deck start screen.
- **Notes (done):** One card player for decks and Wortschatz (`CardPlayerView`), laid out as iOS's
  `CardDeckView`; the session itself is the core's `DeckSession` (new `Models/DeckSession.swift`:
  dealing per style, pick a rating then Next or auto-advance, the re-queue, the "N / M" counter,
  Review Missed, Try Again, the pause snapshot), with core tests. iOS's player now calls the same
  pieces (`AnkiSessionRules.leitnerOrder` / `doneCount` / `firstOccurrences` / `clock`,
  `LeitnerRules`, which `LeitnerService` forwards to); `DeckSessionProgress` moved into that file.
  A deck opens full screen on iOS's start screen: topic and "N cards ready", the shared
  `FlashcardPreviewOptionsView` (Default / Anki / Leitner, front side, examples side, shuffle,
  auto-advance), due count or Leitner's box chips, Start / Start Review, or the paused session's
  Continue / Start Fresh. In a session: counter and clock, the card with German or English first
  (its label, „der · die · das?“ until the flip, the article shown on the back), the word-type
  pill, the example on the chosen side, Default's ✓ ✗, Anki's tinted buttons with intervals and the
  hint, Leitner's Wrong / Correct with "→ Box n" and the box badge, ‹ ›, pause with Resume / Start
  Over, a card-options menu (front side, der / die / das, examples side), and iOS's summary (Anki's
  breakdown bar, missed words, Review Missed Cards, Try Again, Done). Leitner's session number is
  the deck's saved results. A paused deck session is kept on the device per deck (SharedDefaults,
  as iOS keeps it on the deck, unsynced). A finished session saves its result and logs its cards
  and time once, as iOS does. Settings ▸ Flashcards gained iOS's Style, Auto-advance, Front side
  and Repeat missed cards (the deck's style picker is now the start screen's, local as on iOS).
  Wortschatz (Home ▸ Karteikarten) keeps its level picker, now with "N cards ready" and Start
  Review into the same player in Anki. Left: Wortschatz in Leitner, its paused session and the
  rest of its hub (5.3); the ruled-paper lines, the 3D flip, pictures, full screen, phrase gaps,
  the Wortliste link and the write-it sheet; the Goethe badge on cards. The player is an Android
  view, not iOS's file: `CardDeckView` is built on SwiftData, pictures and the tutor.

### 3.6 Gespräch polish and Interview
- Scenario name as the title, and "End & get my report" as a confirm.
- Slow replay and icon buttons on replies.
- Hear it / Slow under a correction.
- Umlaut key row.
- An Interview option with pasted job text; the prompts are already in the core,
  `ConversationPrompts.swift:26-60`.
- **Notes (done):** The chat is laid out as iOS's `ConversationView`: the chat's own name as the
  title (the scenario, the job, „Freies Gespräch“) with the running time beside it; a ••• menu
  (Speak / Type, Auto-play replies, End & summarize, New conversation); the flag beside the mic (a
  row above the field when typing) with iOS's "End this conversation?" confirm and "End & get my
  report". Replies have iOS's icon row: play / stop, slow, translate, copy. The correction is iOS's
  card above the learner's line ("Fast richtig! One small fix" / "Suggested correction" / "You
  fixed this yourself", tinted), with the English when the setting is on, the note, and Hear it /
  Slow (also under a revealed nudge). The learner's line shows iOS's marks (✓, used a hint, used,
  reviewed). The typed composer has the ä ö ü ß Ä Ö Ü row while the field has focus (letters go at
  the end of the line). The list now follows the newest turn, and a reply the app never got (closed
  mid-reply) shows iOS's "Get a reply" notice. Setup: iOS's type picker (Freestyle / Scenario /
  Interview), Surprise me for scenarios, and Interview with the pasted posting, title, company,
  location, iOS's round and format (remembered under iOS's keys), the budget meter, and Sie. The
  interview's fields are set by the core (`ConversationConfig.setInterview`, which iOS's setup now
  calls too), the budget's numbers are the core's (`JobContextBudget`, split: iOS's Memory Saver
  rule stays in its `+Platform` file; Android caps the posting at 3,000 characters for its
  3,072-token chat window, which held a full posting, six turns and the report on the emulator).
  The briefcase opens iOS's own `JobPostingSheet` (linked; the PDF copy moved to iOS's
  `JobPostingSheet+Platform.swift`). Left: the link clipper and its PDF (WebKit/PDFKit), the
  résumé (8.5), the recruiter warm-up overlay, From Decks and the rest of the setup (7.3), tap-a-word,
  gender colours and Ask why; the Round picker is a menu, since Material's segments wrap
  "Technical round". Seen on the way (not changed): Library's chat row leaves out the visit just
  closed until the app restarts (cause not looked into).

### 3.7 Zahlen-Diktat feedback
- "Nicht ganz", your answer struck through, the big number, the spelling in italics, and
  bilingual buttons, as iOS.
- **Notes (done):** The drill is now iOS's own `ZahlenDiktatView` (linked), presented full screen as
  iOS does: one play circle in the Hören ochre (the separate "Anhören" / "Langsam" buttons are gone,
  and with them the white-on-light-purple button the Pixel showed in dark mode), "Heard once.
  Replaying is allowed, and counted." and "Replayed 1×", iOS's field and format hint ("Digits only,
  e.g. …" instead of a wrong answer), "Richtig" / "Nicht ganz" with "You typed …" struck through,
  the number big and its spelling in italics, the mix-up tip, "Prüfen · Check" / "Weiter · Next" /
  "Fertig · Finish", and iOS's summary (score, first pass, replays, "Was dich erwischt hat", all
  items, another round). To share it, `HoerenItem`, `HoerenRoundKind` and `HoerenPlayback` moved out
  of `HoerenRound.swift` into `HoerenItem.swift` and `ZahlenConfig` into its own file (both in the
  core, with a core test); saving a round is each side's `ZahlenDiktatView+Platform.swift` (iOS: the
  `HoerenRound` as before; Android: the day's Hören items and seconds, as iOS credits them). The
  hub gained iOS's Single pass / Study mode picker, so the slow option is still there (Study mode's
  "Langsam · Slow" is a switch on Android: SkipFuseUI has no button toggle style). Two layout
  fixes in the shared file: `.readableWidth(560)` (new shared helper: SkipUI drew a finite
  `maxWidth` in a ScrollView at its full 560 points, so the column ran off both edges) and a plain
  text field (Material drew a box inside the card). Left: the rest of iOS's setup (several kinds at
  once, "In a sentence", the round size: `ZahlenSetupView` needs `MLXModelManager`), and saved
  rounds and stats (7.6). In dark mode the circle's white icon on the light ochre is iOS's own
  styling and still fairly light; changed on neither side.
  Also fixed (431a34f): the 3.6 note's stale chat row. Library ▸ Chats built its rows' facts once
  in `onAppear`, and a chat reopened from the list saves its last change after that, so the row
  moved up but kept its old time until a restart. `ChatHistory` now keeps the rows and updates a
  chat's row as it saves (`library-chats-after-visit`: 2:51 reopened, 3:17 at once after closing).

## Phase 4: onboarding and placement

### 4.1 Placement check in the core
- Add the four Placement services to `DieKarteiCore/core_files.txt`.
- Route `PlacementService`'s settings through `SharedDefaults.store`.
- Add a core test.
- **Done when:** `check_android.sh` passes with them in.
- **Notes (done):** The four services are in the core, plus `PlacementAdoption.swift`: what a
  finished check, the beginner door and the hard-select door do (save, record the run, set the
  level). iOS's `PlacementQuizView` and `OnboardingWizardView` call it instead of their own copies;
  the level is a small protocol (`GermanLevelAnchor`) that `MLXModelManager` conforms to. Moves
  for Android: settings through `SharedDefaults.store`, the DEBUG seeders in
  `PlacementService+Debug.swift` (iOS only; one resets the SwiftData coach hand-off), the attempts
  file found through `FileManager` (no `URL.applicationSupportDirectory` on Android). Core tests:
  `PlacementTests` (9). The audit's guess that the services "compile for Android unchanged" was
  close: only the file path and the DEBUG block needed moving.

### 4.2 Onboarding and placement UI
- The three-minute check and its result, saved to the learner profile.
- A two- or three-step wizard (welcome, tutor offer, check) on first launch.
- "Take the three-minute check" in Settings ▸ Your Level.
- Detail: `shell` "Erste Schritte".
- **Notes (done):** iOS's files, not Android copies: the wizard, the check's stages, the retake
  sheet, Your Level (now with "Nicht sicher?") and the answer review (`PlacementAttemptDetailView`,
  `PlacementQuestionDetailView`) are linked. They take protocols from the core's
  `OnboardingHost.swift` instead of `MLXModelManager` / `MLXGenerationService`; Android's
  `LearnerSettings` (iOS's level keys, plus the Goethe and Hören levels as before) and `TutorStore`
  (Download = choose the tutor and start its background download) conform. Per-platform parts are
  in `+Platform` files: Android shows a symbol for die Figur and the level climb, no Bauplan card
  and no picture-model row, its own short tutor pitch, no share button on an attempt, and copy
  without stories or the Lernpyramide (`PlacementCopy`). Who sees the wizard: `Onboarding.swift`
  marks a phone as onboarded at launch when it has no flag but shows earlier use (a second launch
  counted in the database, or the level, tab, tutor or appearance settings); otherwise it presents
  once, flag first, as iOS. Checked on the emulator by moving the database and settings aside (the
  wizard came up; a restart didn't repeat it; the data went back), and on the Pixel (opens on Home,
  level unchanged). Settings ▸ Developer ▸ Show onboarding again (DEBUG) runs it on demand.
  Two Skip fixes worth knowing: the question and finale stages need their own `.id` (a shared
  `sensoryFeedback` slot crashed on a type cast), and `safeAreaInset` is shimmed.
  Left: the Lernpyramide and its Bauplan, the review list of all checks and the coach hand-off
  (Gamification ▸ Placement on iOS), the attempt export, die Figur in 3D. The attempts file sits in
  `files/Placement/`, outside Auto Backup (the estimate itself is in the backed-up settings).

## Phase 5: grammar and vocabulary depth

### 5.1 Kasus value-type split
- Move the value types from `KasusService.swift` (from line 36: `KasusHintLevel`, `KasusStep`,
  `KasusPrefill`, …) into Foundation-only files.
- Add `GrammarArea`, `EndingBlocksState` and the 30-second lesson sheet to the core.
- Run `core_sync.py --prune` and record what else joined.
- Detail: `learning` "Grammatik", `ANDROID_PORT.md` "Kasus next".
- **Notes (done):** The core went from 146 to 197 files; the whole Kasus engine is in it now
  (stories, validator, marking, endings, Verstehen, gap choice, the planners, the drill round,
  `GrammarTopic`, `GrammarArea`, `EndingBlocksState`, `GrammarProgress`, `KasusConfusion`).
  iOS moves, no behaviour change (357 Grammar/sync tests pass):
  - `KasusService.swift` split three ways: the value types (`KasusTypes.swift`), the rules
    (`KasusService+Rules.swift`: blanks, grading, what counts, skill moves) and progress and the
    path (`KasusPath.swift`). The SwiftData writes stay; `KasusPath.next(profile:)` is a wrapper
    over the core's `next(shaky:)`.
  - Rounds are read through `KasusRoundFacts` (KasusRound's derived members moved there), and the
    article/preposition rounds through `GrammarRoundTotals`, so Android's `KasusRoundRecord`s can
    feed the same progress, path and Verwechslungs-Paare (5.2 adds the conformance).
  - `KasusDrillModule` is split: `KasusDrillGrading` (items, picks, grading) is Foundation-only and
    `KasusDrillRound` takes it; the views stay in the SwiftUI protocol.
  - Smaller moves: `KasusCaseTally` (was `KasusRound.CaseTally`, kept as an alias),
    `GrammarTopic.color` into GrammarPalette, `KasusReferenceContent` out of a view file, the
    verb-preposition JSON into `VerbPrepositionService+Content.swift`, `CEFRLevel`'s story shape
    into `CEFRLevel+Story.swift`, Verstehen's lesson-read writes into KasusService.swift.
  - Settings in the moved files read `SharedDefaults.store`; check_android now also rejects a
    `= .standard` default argument. `core_sync.py` never picks `X+Platform.swift`.
  - Android differs in one place: no Wiktionary database (42 MB) on Android, so
    `KasusWiktionary` (iOS: `+Platform`, core: `Platform/KasusWiktionary+Android.swift`) answers
    nothing and the lexicon uses the Goethe lists and suffix rules. All bundled stories still
    validate and grade as on iOS (core `KasusCoreTests`, 12 tests). Whether to ship the database is
    for 5.2 (the tutor-written stories' sentence checks need it).
  - Shared views: only `KasusConfusionCard` links so far (on the debug page, emulator and Pixel,
    `shared-views/*kasus-confusion-card.png`). The drill views wait on a custom `Layout` stand-in
    (`KasusFeedback.swift`'s chips and option grid, `KasusSentences.swift`), and then on
    `KasusConceptSentence`, `KasusCappedScroll`, `EndingBlocksInk` and `TappableText`'s
    `AttributedString.backgroundColor`. iOS's `KasusLessonView` compiles but clashes with
    Android's own lesson view of the same name: swapping it is 5.2.
  - Left out: the tutor-written stories (`KasusStoryGenerator`, `KasusStoryPrompt`, `KasusLab`
    need the MLX generation protocol) and `ArticleCrossCheck`. `training/kasus_cli` was already
    broken on this branch before 5.1 (its source list predates earlier splits); not fixed here.

### 5.2 Kasus path (L)
One sub-step per session:
1. units hub;
2. the drill types, a few at a time;
3. Kasus stories;
4. the case path;
5. grammar progress and history.

The data files already ship on Android.

- **Notes (part, step 1 and most of step 2):** The Grammar tab now opens on the case path as
  iOS's hub has it: Weiter · Up next, Die vier Fälle ①–⑤ with their dots and levels, and
  Nachschlagen (the endings table, Warum dieser Fall?). A unit screen has Die Regel (rules, the
  endings table, Lektion, Kasus-Check), Verstehen, Üben and Deine Runden. The old
  „Kasus-Lektionen“ list is gone; Android's lesson view is replaced by iOS's `KasusLessonView`.
  - Shared, not copied: iOS's drill shell, every drill module and the lesson, Verstehen, the
    explainers and the Merkhilfen are linked (24 more files in `shared_views.txt`). Android
    launches drills as `GrammarLaunch.kasusDrill` through iOS's `KasusDrillKind.makeView`.
  - The hub and unit screens are Android's (KasusPathViews.swift), laid out like iOS's and built
    from the shared rows; iOS's `GrammarHubView`/`KasusUnitView` read SwiftData and launch
    through iOS's router and tutor, so linking them needs a split first.
  - Rounds: `KasusRoundRecord` now adopts `KasusRoundFacts` and has `init(result:)`, the row
    iOS's `KasusService.round(for:)` stores (shared `KasusService.roundItems`; the record's raw
    JSON fields are `perCaseJSON`/`itemsJSON` now). A golden sample („drill“) and the core test
    `drillRoundMatchesIOS` hold the two to the same payload. `KasusRounds` saves a round, logs
    it as grammar time and feeds the dots, „Weiter“ and Deine Runden.
  - New shims (IOSViewShims+Layout.swift): a general `Layout` (measures each child, then places
    it with offsets), `Canvas` (records fills and strokes, draws them as `Path`s; the task
    drawings show), `keyframeAnimator` (no pop), NSRange→AttributedString ranges, an ignored
    `backgroundColor` attribute, `Angle +`, `kerning`, `layoutPriority`, `.pickerStyle(.inline)`,
    `UIImage(named:)` (nil), `dynamicTypeSize`. Android stand-ins: `EndingBlocksScene` (the flat
    blocks, iOS's Stills Only look), `AskTeacherButton` (hidden: no class notes), the Werkstatt
    row (`KasusExplainerView+Platform.swift`), `PrepositionScene.image/pose` (no stills yet).
  - iOS edits are moves or invisible: `@MainActor` on three concept modules, `nonisolated` on
    four value types, `.readableWidth` for `.frame(maxWidth: 640)`, a11y fixes, the dots' fixed
    size and the capped scroll on Android only, previews without a SwiftData container.
  - **For Kyle:** the drill shell shows the summary as soon as the last answer is in, so its
    `record()` (on „Ergebnis“) never runs: on Android no round was saved until the shell kept
    the last verdict up (`isPlaying`, Android only). The same code runs on iOS, so iOS likely
    doesn't record Schnellrunde, Bau das Wort, Rollen … rounds either (read from the code, not
    tried on the simulator; the Blitzrunde does record). Dropping the `#if` fixes both.
  - Played on the emulator: Schnellrunde (to the summary, saved, restart: Akkusativ 1 of 4,
    Deine Runden 3 / 10), Bau das Wort, the first step of Rollen. Looked at on the Pixel (no play).
    Screens: `shared-views/emu-kasus-*.png`, `px-kasus-*.png`.
  - Left: step 3 the stories (Lesen, Markieren, Endungen; the bank is left out of „Weiter“
    until then, but the dots count them as iOS does), the tutor-written stories, step 5 Verlauf,
    the round detail and the Fortschritt pane, the Verwechslungs-Paar card on the hub, „Mehr
    dazu“, the coach's skill moves from Kasus rounds (no Android drill applies them yet), the
    other drills played through (Rollen, Wer, Probe, Brücke, Fehler, Dativ-Verben, Blitz),
    Weitere Bereiche, and sharing iOS's hub and unit screens themselves.

- **Notes (done: 5f37dfa, 3d95d90, 0ccf313, e8497d2):**
  - **Stories (3d95d90).** A unit has Geschichten · Stories, and a story plays on iOS's own
    player (`KasusStoryView`, `KasusMarkView`, `KasusEndingsView`, `KasusText`, linked): Lesen with
    its question, Markieren, Endungen (Sofort / Am Ende, the hint levels, Lösung zeigen), Ergebnis.
    „Weiter“ runs on the whole story bank again, so it suggests stories as on iOS. The hero row,
    the unit dots and the stories section moved out of iOS's hub and unit screens into a shared
    `KasusHubRows.swift`; Android's copies are gone.
  - **Confusion card (3d95d90).** „Dein Verwechslungs-Paar“ sits under Weiter, as on iOS. It only
    shows once one mix-up stands out (6 misses and twice the runner-up); the emulator's test
    rounds gave das ↔ den 8 against keinem ↔ keinen 5, so the card itself was seen only on the
    debug page (5.1).
  - **Coach (3d95d90).** Every Kasus round now applies `KasusService.skillMoves` to the coach, as
    iOS's `recordRound`: after an Endungen round the Akkusativ skill moved, and the hero then
    said „Coach: Akkusativ braucht Übung“ and offered the Akkusativ story. Lösung zeigen after a
    round flags the saved round (`KasusRoundRecord.applyAnswersShown`, core test).
  - **Verlauf, round detail, Fortschritt (0ccf313).** The Grammar tab has iOS's Üben / Fortschritt
    picker; Fortschritt is iOS's pane (Grammatik-Tage, Zeit pro Übung, Pro Fall, the Verlauf
    row); Verlauf lists Kasus, der/die/das and preposition rounds with the pills and the all-time
    bars; a Kasus round opens iOS's `KasusRoundDetailView`. Shared: the rows, entries and formats
    moved into `KasusHistoryRows.swift`, the pane's sections into `GrammarProgressSections.swift`;
    iOS keeps only the screens that query SwiftData. Android's Verlauf screen is its own
    (`KasusHistoryViews.swift`): SkipUI draws a ForEach of Sections as plain rows, so its days are
    header rows in one section.
  - **Mehr dazu (e8497d2).** The preposition cards on the unit's group (with the stills), or der ·
    die · das, as iOS's `KasusMoreSection` (moved into `KasusHubRows.swift`).
  - **The drills, played to the end on the emulator:** Schnellrunde, Bau das Wort, Rollen (21
    steps), Wer macht was?, Die Probe, Pronomen-Brücke, Dativ-Verben, Finde den Fehler,
    Blitzrunde, two stories (Markieren with Lösung zeigen, Endungen to Ergebnis). Each one left a
    round in the store (checked in the SQLite file), study time and the dots; restart kept them.
    The Pixel was only looked at (hub, a unit's stories, a story's Lesen, Fortschritt, Verlauf).
  - **iOS bug, fixed (5f37dfa, own commit).** Confirmed on the simulator: a Schnellrunde · Dativ
    played to the summary left no `KasusRound` and no grammar time. The shell showed its summary
    on the last answer and only Weiter (which the summary replaces) recorded. Now the round is
    recorded on the tap that grades the last step (`KasusDrillRound.isReadyToRecord`, test in
    `KasusDrillShellTests`); after the fix the same round saved (1 round, 10 exercises, 47 s).
    Android's workaround is gone, so both apps go straight to the summary, as iOS always did.
  - Small Android differences: an icon inside a `Text` doesn't draw in SkipUI, so the story rows'
    ✓/○ and Verlauf's eye sit beside the text there; the step bar's pill has no tint behind it
    (a `.tint` background draws nothing); TalkBack reads Grammatik-Tage's cells one by one
    (`accessibilityElement(children: .ignore)` is a no-op in SkipUI).
  - Left on purpose: the tutor-written Kasus stories („Deine KI-Geschichten“, `KasusLab`): on iOS
    they're a developer toggle, off in release builds. Weitere Bereiche as iOS's rooms
    (Android's Grammar tab has the same rows under its own headings) and sharing iOS's hub and
    unit screens themselves (they read SwiftData and launch through iOS's router).
  Screens: `shared-views/emu52-*.png`, `px52-*.png`.

### 5.3 Wortschatz hub
- Get `WortschatzService` off the iOS card model.
- Then build scope chips, the Karteikasten chart, today, the paused session, and status in
  Browse.

- **Notes (done):** Home ▸ Vocabulary has one row, „Wortschatz · Goethe“, as on iOS; it and the
  Up Next pick open the hub (the old Karteikarten screen and word list are gone). The hub has
  Fällig heute with Start and „Learn 10 more“, the paused session with Resume, Heute, the level and
  word-class chips, Der Karteikasten, Options (Anki or Leitner, new per day, per session, front
  side, der/die/das first) and More (Browse, Der · Die · Das).
  - Core: `WortschatzService` is in DieKarteiCore, Foundation only, reading a card through the
    `WortschatzCard` protocol (`SavedCard` and `CardRecord` adopt it). Its colours moved to
    `WortschatzService+Colors.swift`. Core tests `WortschatzServiceTests`; iOS
    `StudyDayParityTests` checks „known“ is still the pyramid's rule.
  - Shared, not copied: iOS's hub sections and rows moved into `WortschatzHubSections.swift`,
    the browse list into `WortschatzBrowseList.swift`; both are linked with `KarteikastenChart`
    and the colours. iOS's `WortschatzHubView`/`WortschatzBrowseView` keep their SwiftData reads
    and pass counts in; Android's (WortschatzHubView.swift) read `StudyStore`. The only iOS
    difference is VoiceOver: decorative icons are hidden and today's ✓/✗ read Right / Missed.
  - Android sessions are built as iOS's `DeckStore.wortschatzSession` (scope, style, Leitner
    session number = results on the deck), Leitner answers are saved, and a session left half
    done is kept as on iOS. The player only offers a paused place on the same cards it was
    paused on, and goes straight back in from Resume.
  - Left: Vorschau (the player has no unscored browse mode), Perfekt Verbs, Card Matching (5.6),
    the word sheet from Browse, and „Tricky“ from the der/die/das and matching stats (Android
    keeps none per word, so Tricky means a lapse only). With no Heute section the gap above Scope
    is a little taller than on iOS.
  - Checked on the emulator: a Leitner session (Correct, Wrong), Close, the paused row, Resume at
    the same card, a fresh Start, scope chips, Anki/Leitner chart labels, Browse with Today and
    search, Der · Die · Das, a restart (scope, paused session and Today kept), TalkBack words. On
    the Pixel: the hub and Browse, looked at only. Screens: `shared-views/emu-ws-*.png`,
    `px-ws-*.png`.

### 5.4 Präpositionen depth
- Hub, progress, variants, cards, rules sheet, and the Verb + Präposition track.
- **Notes (done):** Grammar ▸ Präpositionen is now iOS's hub on both tracks. Ort & Zeit: Your
  Progress (rounds, first-try % over the last ten, tricky count, „Drill the ones you keep
  missing“ from four), Options (round size, tricky ones first, formal Genitiv, hints), the three
  Kasus drills, Fill in the Blank, Preposition Cards. Verb + Präposition: Verb-Karten, Wiederholen
  (the 42 pairs' SM-2 review box), Akkusativ oder Dativ?, Lückentext, Die Falle.
  - History: `PrepositionStatRecord` / `PrepositionRoundRecord` (the rows iOS syncs as
    `PrepositionStat` / `PrepositionRound`; golden samples and core round-trips). Android's
    `PrepositionHistory` folds a round in as iOS's `recordRound` does: per-word stats, the round,
    grammar time, the skill move and the coach hand-off (iOS's setting key). So rounds now bring
    tricky ones back, the summary says „missed ×N“, „You keep putting it in the Akkusativ“ and
    names a personal best.
  - Shared, not copied: the fold, tricky order, personal best and accuracy
    (`PrepositionStatFacts.swift`, `PrepositionStat` adopts it), the tracks and drill sources
    (`PrepositionDrill.swift`), the verb rounds, fill-in sets and the box's queue
    (`VerbPrepositionService+Rounds.swift`, over `WortschatzCard`), all in the core. iOS's hub
    sections moved into `PrepositionHubSections.swift`; it, `PrepositionCardsView`,
    `VerbPrepositionCardsView` and `VerbPrepositionReviewView` are linked (100 files). The review
    screen reads its box through `VerbReviewBox` (`makeBox()` in `+Platform` per side; Android's is
    the singleton deck as records, ids checked against iOS in `VerbPrepositionTests`).
  - iOS edits are moves or invisible: `private` dropped, previews under `#if`, the review preview in
    its `+Platform` file, TalkBack/VoiceOver labels on the cards' icon buttons. Two rules that only
    matter on Android: the verb deck and review keep no picture slot when no pair has a scene, and
    the verb rows say „each with its scene“ only when there are scenes.
  - Left, on purpose: Match the Meanings, the per-group match rows and Paare finden (Card Matching
    is 5.6; the rows come back by passing `onMatch`), the Pictures option and every scene (5.7 and
    9.x), the In Arbeit section (scene gallery and duplicates of the verb rows). The review card
    doesn't stretch to the full height on Android (some empty space under it).
  - Played on the emulator: All Prepositions ×2 and Akkusativ or Dativ? ×2 with misses (lifetime
    „missed ×4“, the repeated-case line), the tricky round with auto-advance, a verb round, a
    Wiederholen session to Fertig, Die Falle, both card decks flipped and filtered, a restart
    (track, progress and tricky count kept). Looked at on the Pixel only (hub, both decks, dark
    mode). Screens: `shared-views/emu-prep*.png`, `emu-verbcards-*`, `emu-review-done`,
    `emu-falle`, `px-prep*.png`, `px-verbcards-back`.

### 5.5 Endings reference and Die Tabelle
- ein-words, lenses, blocks, Werkstatt, the explainers, and Kasus-Check.
- Check first whether SkipUI supports drag-and-drop for Die Tabelle.
- **Notes (done):** Android now uses iOS's own `CaseEndingsView`, `EndungsWerkstattView` and
  `TabelleSetupView` (linked; Android's stand-in table screen is gone). The endings table has the
  lenses, the Kasus-Check rows, ein-words, Dativ plural and Genitiv; a tapped cell is built with the
  flat blocks (`EndingBlocksFlat`, iOS's Stills Only drawing), with der/ein/kein/mein/dieser. The
  explainers' library links the Werkstatt again (the `+Platform` split from 5.2 is folded back).
  Die Tabelle and Die 18 Regeln sit in Grammar ▸ Artikel & Fälle, as in iOS's Artikel room; the
  row shows iOS's done mark from the saved rounds. iOS's `ActivityRouter` exists on Android
  (`ActivityRouter.swift`, launching a `GrammarLaunch`; `kasusDrill` is now `grammarDrill` as on
  iOS), put in the environment by ContentView, which presents its drill.
  - Drag-and-drop: SkipUI's `DragGesture` works (the tile lifts and follows the finger, drops land
    and score). Two fixes were needed: SkipFuseUI traps on an optional gesture (`gesture(nil)`), so
    Android uses `gesture(_:isEnabled:)`; and the Grid stand-in's invisible measuring copies
    reported their own frames as drop targets, so the cells report through `onGlobalFrameChange`
    (IOSViewShims.swift), which drops the copies' frames.
  - The blocks' gender plate wasn't drawn on Android (a shape gets no width in a fixed-size stack);
    it now takes the word's measured width (Android branch in `EndingBlocksFlat`). The Schnellrunde
    and Bau das Wort get it too.
  - Left as is: the footer and close button still say „3D“ (iOS's words; Android draws the flat
    word, as iOS does under Stills Only). The two section headers with an icon (Dativ Plural,
    Genitiv) are centred on Android. The Adjektivendungen Lektion row of iOS's Artikel room isn't
    on the Grammar tab yet (Android has no Bereich screens). The play icon on Die Tabelle's „Starten“
    button draws dark on the blue.

### 5.6 Der · Die · Das setup and stats; Card Matching
- **der/die/das:** sources, tricky re-ask, timer, best score, and "Worth another look".
- **Matching:** one portable view plus a Combine → Task swap.
- **Notes (done):** Der · Die · Das now opens iOS's setup screen (Grammar ▸ Artikel & Fälle, the
  Wortschatz hub's More, Spiele): Your Progress (rounds, first-try % of the last ten, tricky
  nouns, „Drill your tricky nouns“ from four), Nouns per round, Bring back tricky nouns, the
  Goethe lists and the learner's decks with enough nouns. Card Matching is on Android: iOS's
  `MatchingGameView` (linked), its picker (Goethe levels, decks, progress) and Tricky Pairs
  (swipe to remove, reset), from Home ▸ Vocabulary, the Wortschatz hub and Spiele. The matching
  rounds 5.4 left out are back in Präpositionen (Match the Meanings, the four group rows, Paare
  finden, tinted by case). Settings ▸ Flashcards has iOS's Card Matching and Der · Die · Das
  options (same keys).
  - History: `ArticleWordStatRecord` / `ArticleRoundRecord` and `MatchingPairStatRecord` /
    `MatchingRoundRecord` (iOS's synced rows; golden samples and core round-trips). Android's
    `ArticleHistory` and `MatchingHistory` fold a round in as iOS's `recordRound`s do (stats,
    round, grammar or card time, the Artikel skill, the coach hand-off), so rounds bring tricky
    words back and the summaries say „missed ×N“, „You keep reaching for der“ / „You keep pairing
    it with …“ and name a personal best. A matching round also goes on its deck as a result row
    (Goethe rounds on the level's stats deck, as on iOS). The Wortschatz word list's Tricky filter
    now counts both games, as on iOS.
  - Shared, not copied: the folds and round rules (`ArticleStatFacts.swift`,
    `MatchingStatFacts.swift`), round building (`MatchingSession`, now Foundation-only: the deck
    id's type is per platform, a tile's tint is a `PrepositionCase`), the preposition matching
    rounds (`PrepositionMatching.swift`), deck nouns (`deckQuestions(from: [VocabCard])`). iOS's
    setup and picker sections moved into `ArticleGameSetupSections.swift` and
    `MatchingPickerSections.swift` (with the Tricky Pairs list); both apps keep a thin owner.
  - iOS edits are moves: the Combine timer became `onEverySecond`, UIKit colours theme tokens,
    the summary card `overlayCard` and `readableWidth(340)`, `private` dropped, the preview under
    `#if`. VoiceOver-only additions: Close and More labels, decorative icons hidden. New iOS test
    `GameHistoryTests`: the SwiftData `recordRound`s and Android's records fold the same rounds the
    same way.
  - Left, on purpose: Dictionary Shuffle and From Your Coach (both need the Wiktionary database,
    not shipped on Android yet), the AI topic (no noun-list prompt for the Android tutor yet), the
    Haptics picker. The close button's round backdrop (`.thinMaterial`) doesn't draw on Android,
    as in the other games.
  - Played on the emulator: Goethe A1 der/die/das ×3 (the same misses twice: „missed ×2“, „You
    keep reaching for „der““; the next round brought both back), a deck matching round ×2 with the
    same wrong pair, a Goethe matching round (6 pairs from Settings, the tricky pair mixed in,
    personal best), Paare finden and Match the Meanings boards, Tricky Pairs (swipe, reset menu,
    cancel), a restart (rounds, accuracy, tricky counts and the deck's „Last: 3/5“ kept). Looked
    at on the Pixel only (setup and picker, dark mode). Screens: `shared-views/emu-article-*`,
    `emu-matching-*`, `emu-tricky-pairs`, `emu-paare-board`, `emu-prep-match-rows`,
    `emu-settings-games`, `px-article-setup`, `px-matching-picker`.

### 5.7 3D stills
- Copy the 173 `*3d-*-dim.png` stills.
- Show them where iOS shows a scene, as iOS's own "Stills only" path does.
- Live 3D is 9.x.
- **Notes (done):** The 173 stills (`prep3d`/`verb3d`/`kasus3d-*-dim.png`, 512 px) are in
  `Module.xcassets/SceneStills`, plain copies kept by `scripts/android_images.py` (`--check` covers
  them). They add 18.4 MB to the APK. There's no smaller set to pick: `-dim` names the render's
  look, and it's the only one that ships.
  - Shared, not copied: the scene lookup (the three manifests, poses, `exists`) moved from iOS's
    RealityKit file into `PrepositionScene.swift` in the core (the manifests go to Android with
    `core_sync.py`; core tests check that every scene has its stills). iOS keeps `image(for:)` and
    the live view.
  - Android's `PrepositionSceneView` draws iOS's `stillFallback`, the path iOS takes under Reduce
    Motion: the neutral still on a question, the dat still once answered. `drawsLive` is false on
    Android, so no scene `animates` and the lesson's „Abspielen“ button stays hidden.
  - So the stills show wherever the shared screens show a scene: the Kasus drill, Preposition
    Cards, the rules sheet's two-way test, Verb-Karten, Wiederholen, the Kasus lessons, Merkhilfen,
    the concept drill's picture answers, and the Präpositionen row on the Grammar tab (iOS's hub
    row). iOS's Pictures option (Show pictures / Teaching mode / Text only, same key) is in the
    hub's Options; on Android it's a menu, since the segmented control wrapped its labels.
  - Found: SkipUI applies a named catalog image's modifiers twice (its `RenderAssetImage` reuses
    the caller's modifier), so `scaleEffect(1.5)` drew at 2.25 and the lesson cut off its cast.
    Android reads the stills as bitmaps (`SceneStills`, a small cache), which draw as on iOS.
  - Left, on purpose: live 3D (9.x); the In Arbeit scene gallery (a tool for tuning the live
    scenes); the „Mehr dazu“ tiles (Android's unit screen doesn't have them yet, 5.2). iOS's
    „Stills Only“ setting isn't on Android: there's nothing live to switch off yet.
  - In dark mode the dark-grey figures stand out little from the background. iOS uses the same
    stills, so it probably looks the same there; not changed.
  - Checked on the emulator: all three Pictures modes in a drill (and after a restart), the
    lesson, Merkhilfen, rules sheet, both card decks, TalkBack (no asset names read). Looked at on
    the Pixel: the Grammar tab and Preposition Cards in dark mode. Screens:
    `shared-views/emu-stills-*.png`, `px-stills-*.png`.

## Phase 6: progress and habit

### 6.1 XP, level card, goal ring
- Make `ExperienceService` generic over `StudyDayCounts` (already in the core).
- Add the level card and the Tagesziel ring to Home.
- **Notes (done):** XP, levels and the goal are in the core now: `ExperienceService` reads any
  `StudyDayCounts` row by its payload names (iOS's `StudyDay`, Android's `StudyDayRecord`),
  `LearnerLevel` is Foundation-only (the rank colour moved to `LearnerRank+Tint.swift`), and the
  goal caption, the stored-goal check and the Settings summary moved there from iOS's views. Like
  iOS, nothing is stored: XP is read off every logged day, so a phone with history starts at the
  level that history earned (the Pixel shows Level 1 · Neuling with its short Android history) and
  no record kind was needed. Shared views: `LevelCardRows.swift` (the level card's label, the
  Tagesziel row and ring; iOS's `LevelCardSection` uses them too) and `GamificationSettingsView`
  (typed on the core's `GamificationHost`; `MLXModelManager` and Android's `LearnerSettings`
  conform, iOS's keys and defaults). Android's Home shows the Fortschritt section in For You when
  Settings ▸ Gamification is on; the pane has the master switch and the daily goal. Its feature
  switches and placement section are in `GamificationSettingsView+Platform.swift`: Android leaves
  them out (no celebrations, badges or pyramid yet; the placement check is under Your Level).
  `PlacementReviewView` takes `any PlacementLearner` now (it used nothing else). Small iOS
  difference: the level card's star and the ring's check are hidden from VoiceOver (the ring
  already read as „Daily goal, N percent“). Left for 6.2: the Fortschritt screen the card opens
  on iOS (Android's card is a plain row), the pyramid teaser, the level-up and goal celebrations.
  Checked on the emulator: 20 cards rated put „+300“ to „+326“ (20 cards + 6 minutes), switch off
  hides the section and survives a restart, goal 30 min persists. On the Pixel (look only): the
  section in dark mode with a part-filled ring, and the pane. Screens:
  `shared-views/emu61-*.png`, `px61-*.png`.

### 6.2 Badges, celebrations, streak calendar, Fortschritt
- The 16 badges, celebrations, the month grid with the day sheet, and the Fortschritt screen.
- The Lernpyramide uses the pyramid images from 0.3.
- **Notes (part):** The rules are in the core now: the badge catalog and its earned dates
  (`AchievementService`, `Achievement`), the celebration triggers and their dedupe
  (`CelebrationCenter`, typed on `GamificationHost` and any `StudyDayCounts` log), and the streak
  calendar's ranges, shade bands, calendar maths and day-sheet facts (StreakCalendar.swift, with
  `StudyTimeFormat` moved out of the SwiftData file). `PyramidLayerID` came along (Celebration
  names it); colours moved to `+Tint` files. As on iOS, nothing new is synced: earned dates and
  the „fired once“ keys sit in the app's defaults, so no record kind. One Android difference:
  Data put in Android's defaults came back unreadable, so the earned dates are kept there as a
  JSON string (iOS unchanged). *(Later, in 6.3: that was a misreading. The value was stored
  fine; the terminal tool hid the base64, which starts with „eyJ“ like a token. Badge dates are
  Data again on both apps, and the string still reads.)* Shared views: StreakCalendarView.swift (Week/Month/3 Mo/Year, the
  legend with Items/Time, the range summary), DayDetailSheet.swift, FortschrittSections.swift
  (level and badge grid) and CelebrationOverlay.swift (the card). Each app has its own owner
  (`StreakCalendarSection`, `FortschrittView`, `CelebrationOverlayHost`) and its own day-sheet
  loader. Android: Home ▸ For You has Your Streak, the level card opens Fortschritt, the card
  shows over every tab, and Settings ▸ Gamification has the Celebrations and Badges switches.
  Android-only bits: week rows instead of a `LazyVGrid` (SkipUI draws nothing for one inside a
  List row), plain falling shapes for the confetti (no animated Canvas), a wider Items/Time
  picker, an opaque ground under the card. iOS: the decorative icons are hidden from VoiceOver
  and the pager's chevrons read „Previous“/„Next“.
  Left: the Lernpyramide, its teaser and „Der Weg“ (Gespräche, Dein Weg, the coach's verdicts),
  This Week and Monatsbericht; the day sheet on Android lists the day's totals per activity, not
  each round with its time (iOS reads its round records); the Year grid started at the oldest
  week (fixed in 6.3: a LazyHStack on Android); stories and the pyramid
  aren't on Android, so their three badges wait. To decide: iOS counts every card of the Goethe
  box once it exists, so „Wortsammler“, „Wortschmied“ and „Lexikon“ come with the first
  Wortschatz session; Android copies that (the Pixel has them). Counting rated words instead
  would be a change on both apps.
  Checked on the emulator: badges seed quietly on first look, a badge earned later shows its
  card with confetti once, a level-up card after lowering the stored level, Badges off hides the
  grid and survives a restart, the day sheet, all four ranges, TalkBack reads no symbol names.
  On the Pixel (look only): Home in dark mode, Fortschritt with his badges, a badge's date, the
  day sheet, the pane. Screens: `shared-views/emu62-*.png`, `px62-*.png`.
- **Notes (part 2):** The Lernpyramide's rules are in the core now: `PyramidService` reads the
  facts protocols both apps' stats adopt (iOS's SwiftData call moved to
  PyramidService+Platform.swift), `ConversationQualityService` reads conversation summaries, and
  the coach's area verdicts (`PyramidCoachAreas`) and the screen's words (`PyramidGuide`) left the
  iOS views. Shared views: PyramidRows.swift (glyph, layer rows, summary, Einstufung, coach rows,
  teasers), ConversationQualityList.swift and PlacementBlueprintCard.swift. Android has
  Fortschritt ▸ Der Weg (Lernpyramide, Gespräche), the Lernpyramide screen (the 2D glyph where
  iOS has the 3D stack), Home's pyramid row, the pyramid badge and layer celebrations, the
  Learning pyramid switch, and the Bauplan card in the placement check (4.2 had left it out).
  The story badges already counted since 8.1. This Week (`WeekInReviewService` in the core,
  WeekInReviewContent.swift shared; the Weekly recap starts a „Wochenrückblick“ chat) and the
  Monatsbericht (`MonthlyNote`, MonthlyNoteSection.swift): Android now writes iOS's weekly
  journey snapshots on Home (`ProgressSnapshotLog`, files/Progress/journey.json), so its first
  Monatsbericht comes about a month after this build. The day sheet lists each saved round with
  its time, as iOS (`DayRoundRows` in the core words them for both loaders); Android keeps a
  totals row for flashcards and the Spiele, which save no per-session record, and for any family
  no round stands for. Tests: PyramidRulesTests, WeekAndMonthTests, DayRoundRowsTests.
  Left (6.2 stays „part“): **Dein Weg** (iOS's JourneyView: the walking Figur, „Weißt du es
  noch?“ and its switch, Damals & heute, milestones by month; JourneyService still reads
  SwiftData models), the pyramid's link to the check history (iOS's PlacementReviewView isn't
  on Android), the slip-up row's deck (DrillDeckView; the row reads but doesn't open), and the
  3D pyramid (task 9.x). Checked on the emulator: the pyramid screen and its rows open their
  rooms, Der Weg, Gespräche, This Week with a custom range and the recap chat, a seeded
  Monatsbericht. Screens: `shared-views/emu62-pyramid-*.png`, `emu62-der-weg.png`,
  `emu62-this-week.png`, `emu62-monatsbericht.png`, `emu62-day-sheet-rounds.png`; on the Pixel (look
  only, dark mode) `px62-pyramid-dark.png`.
- **Notes (done, c29da4f):** **Dein Weg** is on Android. Its rules moved to the core unchanged
  (`JourneyService`: the events from study days, checks, mastered slips, badges, stories, chats and
  recorded milestones; the month groups; then and now; comeback words; `JourneyProbe` for „Weißt du
  es noch?“), typed on `ArchivedMemoryFacts`, which iOS's `ArchivedMemoryItem` and Android's
  `ArchivedMemoryRecord` adopt; a row's colour is a `JourneyTint` name (JourneyEvent+Tint.swift).
  The sections are one shared file (JourneySections.swift); each app's `JourneyView` reads its own
  stores. Fortschritt has the Dein Weg row (not gated on the pyramid switch, as iOS), and Settings ▸
  Gamification has the „Weißt du es noch?“ switch. A wrong probe answer sends the slip back to the
  coach and takes it off the mastered list, as iOS. iOS draws die Figur walking up a live 3D
  mountain; Android draws her rendered still walking along a flat switchback (three bars), held
  still under Reduce Motion. On Android the timeline is one section with the months as header rows
  (SkipUI draws Sections made by a ForEach as plain rows).
  The **check history** (`PlacementReviewView`) is iOS's file, linked: the pyramid's „See what you
  missed“ opens it. The hand-off's plan and high-water mark moved to the core
  (`PlacementCoachExport`; iOS's SwiftData write is in its +Platform file); Android writes into its
  coach memory. Android stores the mark in seconds: its defaults keep a Date only to the whole
  second, so the check just sent still read as unsent. No share button on Android (iOS's export
  is CoreTransferable); the Checks/Questions picker is the list's first row there.
  The **slip-up deck** is a shared form (`DrillDeckForm`) over `ReviewDeckStore`, which now hands
  back counts (`addCards`, `createDeck`) so each screen words its own line; Coach's Notes („Build a
  drill deck“) and the pyramid's slip-up row open it.
  The big pyramid glyph's unbuilt layers were near-invisible on the Pixel's dark card: Android
  draws them in the text colour at 22 % (`ThemeSystemColor.emptyLayer`; iOS keeps its fill, its big
  pyramid is 3D). Left for 9.x: the live 3D pyramid and the 3D climb. Tests: `JourneyTests`.
  Checked on the emulator: Dein Weg with badges and a check, the walk; a placement check taken, Your
  answers, „Send to the coach“ (then shown as sent after a restart), a drill deck made (2 cards) and
  merged (63 added, 2 skipped). The probe needs a slip mastered 30 days ago; core tests cover it
  (manual check below). On the Pixel (look only, dark mode): the empty pyramid, Dein Weg. Screens:
  `shared-views/emu62-dein-weg.png`, `px62-pyramid-empty-dark.png`, `px62-dein-weg-dark.png`.

### 6.3 Reminders
- On 0.4's module: a WorkManager schedule (no exact alarms, see `caps`).
- The last-activity source is `StudyLog`.
- Ask for the notification permission when it's needed, not at launch.
- **Notes (done):** The rules moved to the core (PracticeReminderPlan.swift): the checkpoints,
  their stored form and defaults, the 9–21 window, the Settings summary, and `ReminderHost` for
  the two settings (`MLXModelManager` on iOS, `LearnerSettings` on Android, iOS's keys). iOS's
  `PracticeReminderService` keeps its SwiftData read and local notifications and asks the plan
  what to schedule. Settings ▸ Reminders is iOS's own screen on both apps; its permission, system
  settings and rescheduling are in `ReminderSettingsView+Platform.swift` per side.
  Android schedules each checkpoint as a plain JobScheduler job with a minimum delay, persisted
  across a restart (`BackgroundWork.scheduleReminder`, `ReminderJob`); no exact alarm, and no
  WorkManager wrapper (it would be the same JobScheduler job underneath). The plan is redone when
  the app comes and goes (`onResume`/`onPause`, as iOS on scene phase) and when a setting
  changes. The permission is asked when reminders are switched on; with it refused, the screen
  shows iOS's „Notifications are turned off“ card with a button to Android's notification
  settings. Manifest: the job service and `RECEIVE_BOOT_COMPLETED` (already merged in through
  WorkManager; now declared with the feature).
  Two things differ from iOS: Android may run a job a little after its time (its scheduler is
  allowed to batch a lone job for up to ~30 minutes; on the emulator it ran 40 s late), and a job
  that comes due overnight (a phone that held it back) moves itself to 9:00 instead of buzzing.
  Pitfall found on the way: Android can call `onResume` before the root view opens the database,
  so the refresh reads the records itself and does nothing until the database is open (touching
  `StudyLog.shared` that early left it without its store for the whole session). As on iOS, the
  „turned off“ card stays until the screen is opened again, even after allowing notifications.
  Checked on the emulator: Settings row „Off“, then „1 day · 3 days · 1 week · 1 month“; the
  permission prompt on switching on; „Don't allow“ shows the card and Open Settings opens the
  app's notification page; jobs at +1/3/7/30 days from the last practice (11:42 today ⇒ 22 h 51 m
  for 1 day, `dumpsys jobscheduler`); the debug button (Settings ▸ Background check ▸ „Practice
  reminder in a minute“) posted „Time for some German?“ on the Reminders channel by itself
  (`dumpsys notification`), as did a forced run (`cmd jobscheduler run -f … 7300`); a tap opened
  the app; with the time zone set to Tokyo (02:48) the job moved itself to 09:00 and posted
  nothing. On the Pixel (look only, reminders left off as they were): the Settings row „Off“, the
  screen, the Year grid on today, his badges still there after the 6.2 string. Screens:
  `shared-views/emu63-*.png`, `px63-*.png`.

## Phase 7: tutor and listening depth

### 7.1 RAM check
- The background download is 1.1 now. iOS's increased-memory-limit entitlement has no Android
  equivalent and needs none (`caps`); the RAM check does that job.
- Read the phone's RAM (`ActivityManager.MemoryInfo`) and recommend a model as iOS does; warn
  before a model that won't fit.
- **Notes (done):** The rules are in the core now (`TutorAdvice.swift`, tests in
  `TutorAdviceTests`): the tutor to suggest (iOS's `leadTutor` is a wrapper), tutors that fit
  listed first, „May struggle“, when to show the memory check, when a load is refused. iOS calls
  them where it had the same rules inline; nothing changes there. iOS's `MemoryCheckSheet` moved
  to its own file and is linked; each app gives its numbers and copy in
  `MemoryCheckSheet+Platform.swift` (iOS: the app's memory budget and Memory Saver; Android: the
  phone's RAM against the tutor's tier, no Memory Saver line).
  Android reads RAM from `ActivityManager.MemoryInfo.totalMem` (`DeviceFacts`, rounded up as iOS
  does: the Pixel's 7.4 GiB reads 8 GB). Model & Downloads shows „This phone · 8 GB RAM“, lists the
  Recommended tutor first, tags tutors over the tier and opens Memory Check before downloading,
  using or loading one. `ensureLoaded` refuses such a tutor until „Use It Anyway“ (stored under
  iOS's `allowsOversizedModels` key), with iOS's kind of message; onboarding and Home suggest
  through the same rule. The live free memory (`availMem`) is only logged at each load and shown
  in debug builds: on the Pixel it reads 3.3 GB free while E2B (3.4 GB) runs fine, so it would
  make a poor gate.
  Kyle's question #7 is open: E4B is suggested from `TutorAdvice.androidE4BFromRAMGB` = 8 (iOS's
  rule). Answering „E2B below 12 GB“ means changing that one number to 12; an 8 GB phone could
  still run E4B without a warning.
  Left: iOS's „Which model should I use?“ guide (`ModelGuideSheet`) isn't on Android; its device
  notes and the built-in-model section are iOS-only, so it needs a split first.
  Checked on the emulator (8 GB, made to look like 6 and 4 GB with the debug „Pretend this phone
  has“ in Settings ▸ About ▸ Background check): the tags and order, Memory Check from Download and
  from Load, „Use It Anyway“ loading E2B on „4 GB“, Satz prüfen refusing before that with the
  message, onboarding offering Granite 3B (~2.1 GB) on „4 GB“. On the Pixel (look only): 8 GB,
  E4B Recommended, E2B in use, no tags. Screens: `shared-views/emu71-*.png`, `px71-model.png`.

### 7.2 Voices
- Settings ▸ Voice lists Google's German voices with samples, picks one for the app, and starts
  the download in the app.
- The Kartei voices (Supertonic) come later, in the v1 voice plan.
- **Notes (done):** Settings ▸ Voice lists the speech engine's German voices (`getVoices()`,
  Google's engine bound when the phone has it) under iOS's „Pronunciation“: System Default, then
  each voice with a plain name (Google gives only codes: dea/nfh „Woman 1/2“, deb/deg „Man 1/2“),
  offline or online, quality, „Starts quickly“, „Not downloaded“. Each row plays a sample; a tap
  picks it for the app under iOS's key `selectedVoiceIdentifier`; a voice that isn't on the phone
  starts Google's download from the app (`setVoice` on a `notInstalled` voice), with a spinner
  until the list shows it installed (Google fetches the whole de-DE pack, so every German row
  spins). A chosen voice that isn't there gets iOS's „Download your voice“ card and the standard
  German voice reads meanwhile; the choice stays, as on iOS. „More voice options“ opens Google's
  voice-data screen (`ACTION_INSTALL_TTS_DATA`) as a fallback. `GermanVoice` sets the chosen voice
  before each `speak`, so every speaker (cards, Hören, the tutor, the shared screens' `SpeechService`)
  uses it. Names, details, the choice and which voices to list are in the core
  (`Platform/SystemVoices+Android.swift`, `SystemVoiceCatalogTests`).
  Found on the Pixel: Google also lists 8 newer German voices (`de-de-x-star02-local` …, „VoiceLM“)
  as not installed, but setting one doesn't download it (Google logs „externally downloaded -
  skipping“ and reads with a stand-in) and Google's own screen doesn't offer them. They're left off
  the list with a footer line until they're on the phone.
  Not shared: iOS's `VoiceSettingsView`, `DialogueVoicePickerSection` and `VoiceGuideSheet` are typed
  on `AVSpeechSynthesisVoice`/`MLXModelManager`, and the guide is about iOS Settings, which the
  in-app download replaces; the Android screen follows iOS's layout and labels. Left: Dialogue
  Voices (they wait for the dialogue stories, 8.1), the slow sample button Android had (iOS has
  none), and sync: if Drive sync comes, an Android voice name reaches iOS as a voice that isn't on
  the phone (and the other way round); the v1 voice plan's `system:`/`kartei:` ids would fix that.
  Checked on the emulator: picking, persistence over a restart, samples, Hören reading in the
  chosen voice (logcat `GermanVoice: voice …`), and the download after deleting the German pack in
  Google's screen (done in ~5 s, list and card updated by themselves). On the Pixel: the list,
  samples (offline and online), picking, restart; then back to System Default as before. Screens:
  `shared-views/emu72-*.png`, `px72-voice.png`.

### 7.3 Conversation setup depth
- Level, formality, grammar focus, From Decks, and hints per chat.
- A Speaking page.
- **Notes (done):** New Conversation is iOS's form, built from iOS's own sections (linked, moved
  into `ConversationSetupSections.swift`): the type (a menu on Android, since Material's four
  segments wrap „From Decks“), the Library's decks for From Decks, the scenario with Surprise me,
  Browse all scenarios (iOS's `ScenarioPickerView`, linked), Phrases for this scenario with its
  count and a scenario of your own, grammar focus with the info alerts, level, du/Sie and the name,
  Speak or type, Hint every turn and Voice. Start is in the toolbar, as iOS. The choices and their
  rules are the core's `ConversationSetupChoices` (when Start is allowed, what goes into the
  config, which choices become the next chat's defaults: hints, Speak/Type and du/Sie except an
  interview's Sie, never the level), which iOS's setup calls too. A reopened deck chat reads its
  decks' words again, as iOS's `makeConfig`. Home ▸ Speaking ▸ Gespräch and Up Next's chat row
  open the Speaking page, „Conversation Practice“ (iOS's `ConversationListView`: New Conversation,
  Phrase library, the intro, filter, saved chats; the Library's Chats list with those on top). An
  interview opens on iOS's `RecruiterWarmupView` (linked; `StoryPhaseRail` moved to its own file)
  while the tutor loads and writes its first line. Left: the model picker (Android chats on the
  tutor chosen in Settings ▸ Model & Downloads; the section names it), Stammtisch (7.4, done), the
  résumé (8.5) and the link clipper with its „already prepared for this posting“ check (WebKit);
  Android's phrase library doesn't pre-tag a new phrase to the scenario it was opened from. iOS's
  own copy is kept where it now reads a little off on Android („Generate a deck first“ for a phone
  whose decks come as files, „1 words“). Checked on the emulator: every type, a deck chat (title
  „Im Café“, From Decks pill in the list, reopened), Browse all and Surprise me, a custom scene,
  the focus alert, Start disabled without a deck, an interview's Sie, the warm-up, and the
  remembered defaults after a restart; TalkBack names on the picker's toolbar. On the Pixel (dark):
  the Speaking page, the setup and a short interview with the warm-up (left in his chats as
  „Baeckerin“). iOS: the setup sheet and the focus alert on the simulator. Screens:
  `shared-views/emu73-*.png`, `px73-*.png`.

### 7.4 Stammtisch
- The logic is shared. It needs 1.4's finish callbacks for its timing.
- **Notes (done):** New Conversation ▸ Freestyle has iOS's Stammtisch section (moved into the shared
  `ConversationSetupSections.swift` as `StammtischSection`): the switch, Reply timer with its
  10–60 s stepper, Background noise under the voice, and „Add listener phrases to my Phrasen
  deck“. The choices and the options they make are the core's `ConversationSetupChoices`
  (`stammtischOptions`), which iOS's setup now goes through too. In the chat, iOS's `StammtischBar`
  is linked (Android names its chat `ConversationEngine` as iOS does): the countdown starts when
  the tutor's voice really ends (1.4's callbacks), runs out into the shared `tutorMovesOn`, and the
  listener chips send „Ach so!“ and the rest. Topic changes and the silent-turn note were already
  in the shared session. The noise is `PubNoise` (GermanVoice, transpiled): iOS's brown noise with
  its slow swell, made once on the phone (no recording) and looped by an `AudioTrack`, started and
  stopped with the voice. The Phrasen deck has iOS's id, so the listener phrases land in the same
  deck on both apps.
  Not checked by ear: the noise's level next to the voice (see manual-tests). Checked on the
  emulator: the section and its controls, a 10 s timer moving the tutor on (three times when left
  alone), a chip sending „Ach so!“ and restarting the clock, the clock waiting while a reply is read
  aloud, the noise track starting and pausing with the voice (`dumpsys audio`), the Phrasen deck
  (10 cards) in the Library. On the Pixel (dark): the setup and a short Stammtisch chat with a 20 s
  timer and noise (the track starts and pauses with the voice; left in his chats as „Freies
  Gespräch“). Screens: `shared-views/emu74-*.png`, `px74-*.png`.

### 7.5 Chat report depth
- A deck from the chat, and vocabulary sections.
- **Notes (done):** The report is iOS's `ConversationSummaryView`, linked: date and stats (turns,
  time, corrections, self-fixed, hints, translations, phrase helps, on your own, the best-yet
  line), What you did well, Room to improve, Pattern noticed, Coach's notes (when the summary
  didn't parse), Reviewed in conversation, Vocabulary you used, Words you saved and „Build a
  flashcard deck from this chat“. The deck builder is iOS's `ReviewDeckView`, linked: I saved / AI
  picks / Said + AI / I said, 5–20 suggestions, tick the words, then a new „Gespräch: …“ deck or
  one already there (the chat's own deck first, else one whose topic shares a word with the chat),
  skipping words the deck has. The rules are the core's `ChatReviewDeck` and `ChatReportFacts`; the
  decks come through a small `ReviewDeckStore` (iOS SwiftData, Android `DeckLibrary`), the tutor
  through `TutorGenerating`. iOS keeps its initializer in `ConversationSummaryView+Platform.swift`;
  the chips moved to `Features/Shared/FlowChips.swift` (iOS's `WrapLayout` runs on the Layout
  shim). On Android, ending a chat opens the report as a sheet and Done leaves the chat, as on
  iOS; the Library's Report swipe opens the same view. Android only: a reopened chat that has a
  report shows a „Your report“ row (the old inline card is gone). The stats are rows of three on
  Android (SkipUI draws no LazyVGrid in a List row). Two crashes found and fixed on the way:
  rows of two `ForEach`es keyed by offset clash in a SkipUI List, and a Picker whose `ForEach`
  grew after its first draw ran out of range (the deck list is now read before the first draw,
  on iOS too, instead of iOS's live query).
  Checked on the emulator: ending a freestyle and a From Decks chat (report sheet, coach memory
  folded in, Done back to the list), the Library's Report, AI picks, I said with English from the
  deck, deselecting, a new deck (in the Library, still there after a restart), adding to an
  existing deck and „Those words are already in …“. On the Pixel: no report to look at (none of
  his chats has one, and ending one would change his data). Screens: `shared-views/emu75-*.png`.

### 7.6 Diktat and Hören stats
- Split Diktat's SwiftData dependency; its sentence data already ships.
- Then saved rounds (a HoerenRound record), stats and Hör-Check.
- **Notes (done, e36729e):** Android's Hören room is now iOS's: the hub's exercise rows, Zuletzt
  and Statistik; Diktat (iOS's setup, drill, word-by-word result with its colours and legend,
  summary, „Save … to the Hören deck“); iOS's Zahlen setup (several kinds, In a sentence, round
  size, which 3.7 had left); and the Hör-Check, offered in Up Next as on iOS (four weeks after the
  last, once there is any Hören round). Every finished round is a `HoerenRoundRecord`, the row
  iOS's `HoerenRoundCodec` syncs (golden samples on both sides), and credits the day as before;
  a Diktat's ending misses go to Coach's Notes as on iOS. All of it is iOS's own files: the
  views are linked (`DiktatView`, `DiktatSetupView`, `ZahlenSetupView`, `HoerenCheckView`, and a
  new `HoerenStatsList.swift` holding the hub's rows and the stats list), and the logic moved
  into the core (`HoerenRoundFacts`, which iOS's `HoerenRound` adopts, `HoerenStats`,
  `HoerenCheck`'s rule, `DiktatCoachNotes`, the sentence bank, `DiktatConfig`). iOS keeps its
  SwiftData parts in `+Platform` files (`DiktatCourseSource`, `HoerenCheck+Platform`). The
  setups and the check take any `GermanLevelAnchor` instead of `MLXModelManager`.
  Left, on purpose: Worum geht's? (needs stories, 8.1); the Deutschkurs source in Diktat's setup
  (no courses on Android yet, 8.4: the section stays hidden; wired in 8.4); saving a missed word that isn't the
  sentence's own headword (iOS looks it up in its bundled Wiktionary, which Android doesn't ship);
  the day sheet still shows Hören as a daily total, not per round; iOS's line about rounds
  reaching other devices. Differences on Android: the Diktat field isn't focused after the
  sentence plays (SkipUI requested focus on every redraw, and the multi-line field crashed in
  Compose when text arrived; the learner taps it); hidden sections leave a slightly larger gap
  in SkipUI's lists. Seen, not changed: Zahlen-Diktat's field has the same focus loop (the
  keyboard is asked to hide ~40 times a second while the drill is open; typing works there).
  Both fixed in 93178bf (see 7.7).
  Checked on the emulator: Zahlen setup and a round ended early (saved, in Zuletzt), the Hör-Check
  from Up Next and its three-sentence Diktat (result, Save to the Hören deck, summary; the deck in
  the Library; the check leaves Up Next after), restart, Statistik (Zahlen, Diktat, Hörprofil,
  Hör-Checks, Verlauf). On the Pixel, looking only: the hub, both setups (dark), the empty
  Statistik. Screens: `shared-views/emu76-*`, `px76-diktat-setup-dark`.

### 7.7 Galgenmännchen depth
- Setup, sources, motifs, picture clue, and summary.
- The iOS summary showed "13/19 gelöst" after a 20-word round during the docs capture; check the
  count on both apps when porting it.
- **Notes (done, 507c38b; Hören focus fix 93178bf):** Galgenmännchen on Android is iOS's now: the
  setup (Motiv, Hinweis, and the Tipp vom Tutor switch when a tutor is on the phone), the Goethe
  lists and the learner's decks as sources, the shortfall sheet for a thin deck (top up from a
  Goethe list or play with another deck), the three flat motifs (Turm, Ballon, Gerüst), the play
  screen and the Ergebnis summary. All iOS files, linked (`HangmanSetupView`, `HangmanPlayView`,
  `HangmanFlatView`, `HangmanSummaryView`, `GameShortfallSheet`, `SourcePickerRow`, and a new
  `GameSetupSections.swift` with the source rows). The logic moved to the core: `HangmanSession`,
  `SpieleRoundResult`, `GameWordSource`, the new `GameSources` (Goethe words, setup rows, a
  round's words, top-ups, a card record as a game word) and `HangmanRun` (the round's
  bookkeeping). Android's `GameSetupView` (same name and init as iOS's) reads `DeckLibrary`; a
  round is logged as iOS's `SpieleScoringService` does it (games time, missed words to Coach's
  Notes). The old Android Galgenmännchen (stick figure, Aufgeben) is gone; Wortsuche stays.
  **The summary count, a real iOS fix:** the last word was missing from the summary on both
  counts (13/19 after 20 words; 0/7 after the 8-word debug round, reproduced on the simulator).
  The play view banked the last word and opened the summary in the same tap, and the
  `.sheet(isPresented:)` content still had the outcomes from before that tap. The summary is
  now a value (`HangmanRoundSummary`) made when the round ends and shown with `.sheet(item:)`;
  the bookkeeping is `HangmanRun` with core tests (`HangmanRunTests`: 20 words → 14/20, the
  debug round → 0/8, early end, top-ups). After: iOS simulator 0/8 for the 8-word round;
  emulator 1/20 for a 20-word round whose last word was won, 1/8 for a topped-up deck with the
  „topped up from A1“ line. Tapping „Ergebnis“ again after swiping the sheet away now shows it
  again without recording the round twice.
  Picture clue: iOS shows the card's own picture (`CardImageStore`), not the 5.7 scene stills.
  Android keeps no card pictures yet (Phase 9), so the clue is the English there, as iOS does
  for a card whose picture is gone. No Deutschkurs source (no courses on Android, 8.4). Seen on
  both apps: the Tipp vom Tutor switch is saved into the round, but neither play screen offers a
  hint yet (`allowsHint` is read nowhere); left as is.
  **Hören focus (7.6 follow-up):** the loop came from SkipUI's `.shadow`, which draws a second
  copy of the content (`Shadowed.kt`). `themedCard()` has a shadow, so the Zahlen and Diktat
  fields existed twice: two focus targets on one `@FocusState` took focus from each other every
  frame (~40 `hide(ime())` a second, and a tap couldn't keep the field). On Android the card's
  shadow now goes on its background shape (iOS unchanged), and Diktat's `.focused` is back on
  Android: both fields focus after the audio plays, as on iOS. Emulator: no hide flood, typing
  and Check in Zahlen (two items) and Diktat (two sentences, ä button), no crash.
  On the Pixel, looking only: the setup in dark (with the tutor switch; no decks there yet).
  Screens: `shared-views/emu77-*` (emulator), `px77-galgen-setup-dark`, `ios77-summary-before/after`
  (iOS simulator).

## Phase 8: content rooms

### 8.1 Stories (L)
One sub-step per session:
1. StudyStory records and the `StoryStudyService` split;
2. the list and reader;
3. read-aloud with word highlighting (needs 2.4);
4. Worum geht's?;
5. generating stories with the tutor.

**Notes (part: all five steps, without lookups and pictures):**
- **1. Records and the split (0255eb9).** `StudyStoryRecord`, `StoryReadingSessionRecord`,
  `StoryQuizAttemptRecord` write the payloads iOS's story codecs write (SyncGoldenTests samples,
  `SyncRecordTests.storiesMatchIOS`). `StudyStoryFacts` / `StoryReadingFacts` / `StoryQuizFacts` hold
  what the models' fields mean (level, genre, word count, cover, score), so rows and summaries run
  on either app's rows. Out of `StoryStudyService`, unchanged: every step's prompt and parser
  (`StoryStudyService+Steps.swift`: speakers, questions, glossary, translation, grading), the JSON
  salvage (`ModelJSON`), and `StoryProgressService`'s pure half (`+Read`). The service's flow
  (load, stream the story, then the steps) stays in the iOS class; step 5 should move it into the
  core behind a small tutor protocol rather than copy it.
- **2. List, reader and quiz (55b0f71, 8238023).** Home ▸ Reading ▸ Read a Short Story: iOS's rows
  and filter bar (shared `StoryRows.swift`, `StoryListFilterBar.swift`), the reader with header,
  German/English (when the story has English), glossary and looked-up words (shared
  `StoryReaderSections.swift`, which iOS's reader uses too), reading time logged as iOS
  (`StoryReadingTimer` → a reading record and the day's story seconds), and iOS's quiz
  (`StoryQuizView`, shared through `StoryQuizHost`). Free answers are graded by the phone's tutor
  with iOS's prompt. A finished quiz sets the best score, keeps an attempt, counts the day's story
  questions and feeds the coach and the badges. Emulator: a 4-question quiz (one graded by the
  Gemma E2B tutor, „Correct!“ with a „Besser:“ line), 3/4 summary, best 75 % on the row after a
  restart, Buchwurm unlocked on Fortschritt. Pixel: looked at Reading and the empty list only.
- **Found:** Android's Foundation returns "" from `replacingOccurrences(…, .regularExpression)`
  when the pattern doesn't compile (Apple's returns the text). `ModelJSON.sanitize`'s CJK step has
  such a pattern (`\u{3000}`, not ICU syntax), so every tutor JSON answer was wiped on Android.
  Fixed by skipping patterns that don't compile (iOS unchanged). On iOS that step has never
  removed anything; question 20.
- **Testing without the tutor:** debug builds put a sample story in the library when
  `debug.seedStory` is true in `shared_prefs/defaults.xml` (set with `run-as … sed`, then relaunch).
- **5. New Story (7dbd091).** Short Stories ▸ New Story writes a story on the phone's tutor. The
  writing steps moved out of iOS's `StoryStudyService` into the core unchanged (`StoryWriter`:
  load, the streamed story with its retry, speakers, questions per kind, key points, glossary, the
  translation), behind `StoryTutor` (iOS `MLXGenerationService`, Android `TutorStore`) and
  `StoryDraft` (iOS `StudyStory`, Android `StoryRecordDraft`); iOS's service keeps its API and
  draws the pictures after. iOS's form sections (`StorySetupSections.swift`) and its overlay
  (`GeneratingStoryView` + animations) are linked. Android shows the phone's one tutor (a link to
  Model & Downloads) instead of a story-only picker; the run holds the tutor's foreground service
  and a story is stored only once complete, so Stop or a failure leaves nothing. Emulator (Gemma 4
  E2B): an Alltag and a dialogue story at A1 in about 30 s each, kept after a restart; Stop left
  no story. Core tests: `StoryWriterTests`.
- **3. Read-aloud (af59602).** Vorlesen & mitlesen opens `StoryReadAloudView`, laid out as iOS's
  player: sentence rows, the current one tinted and scrolled to, the spoken word bold in the accent
  colour as Google's voice reaches it (`GermanVoice`'s ranges through `StoryReadAloudPlayer`, core,
  Android-only file), skip, pause, Langsam, tap a sentence to start there. iOS splits sentences
  with `NSString.enumerateSubstrings(.bySentences)`, which Android's Foundation lacks, so the
  split is a plain one (numbers and short abbreviations don't end a sentence).
- **4. Hören and Worum geht's? (deb11df).** The reader has iOS's Lesen/Hören picker. Hören is iOS's
  `StoryGistFlow.swift` (linked): guess words, listen with the text hidden (the round button reads
  the story with the word marked in the transcript), write the gist, compare with the key points
  (the tutor writes them for a story without), Fertig · Save as a Hören round. Hören ▸ Worum
  geht's? lists the stories. The predicted-word hits (`StoryGlossaryHighlighter`) moved into the
  core; Android has no NLTagger lemmas, so „ging“ doesn't count for „gehen“ there (endings do).
  Translating on demand came along: Englisch writes the English the first time it's picked.
  Library ▸ Reading (3fa8af4) lists Short Stories.
- **Found:** the E2B tutor wrote its key points in German on the emulator, so the English-only gate
  dropped them and the story kept none (Worum geht's? then offers „Make key points“ and the
  English text). iOS sends the same prompt through the same gate, so this looks like the model,
  not Android (not tried on iOS).
- **Left:** double-tap lookups and saving words to the story's deck (`StoryWordInspector`;
  `SelectableGermanText` is UIKit, so Android needs its own tappable text), pictures and layouts,
  a voice per speaker in dialogues and the read-aloud voice picker (Android's one voice is set in
  Settings ▸ Voice), the batch queue, a „story ready“ notification, the story progress screen
  (`StoryProgressView`; its summary is shared), and 5.2's Kasus stories (that task's step 3).
  Screens: `android-parity/stories/` (`emu81g-*` New Story, `emu81r-*` read-aloud, `emu81h-*`
  Hören, `emu81l-reading`, Pixel `px81g-setup`, `px81h-hoeren`).
- **Part 3 (2641b21):** double-tap lookups as one shared piece: `TappableGermanText` with iOS's
  `WordInspectorSheet` (linked), in Stories, Job prep and Deutschkurs; the inspector shows the
  glossary's English, Hear it, and saves the word (marked afterwards). A voice per speaker:
  `StorySpeakerVoices` (core, shared with iOS's `StorySpeechSegmenter`) hands each dialogue line to
  `GermanVoicePlayer`'s voiced `speak`; the read-aloud's voice button opens Settings ▸ Voice. Checked
  on the emulator (lookup, save, Hear it, read-aloud of a dialogue, no fatal). With no role voices
  set, a role reads in the app's voice (as iOS), so both speakers sounded the same there; a manual
  check with Dialogue Voices set is in manual-tests.
- **Still left (after part 3):** pictures and layouts (phase 9 pictures), the batch queue, the „story
  ready“ notification, the story progress screen, and the AI-written Kasus stories (off in iOS release).

**Notes (done: d8717f0, b4a3d55):**
- **Reading progress.** iOS's screen content moved into `StoryProgressContent.swift` (linked, typed on
  `StoryReadingFacts` / `StoryQuizFacts`); iOS's `StoryProgressView` keeps its two queries and wraps
  it. Android opens it from Short Stories ▸ Reading progress (iOS: Settings ▸ Stories). The row icons
  are now hidden from VoiceOver/TalkBack (the text beside them says it).
- **Notifications.** The words of iOS's „Your story is ready“, „Story generation stopped“ and „Your
  batch queue is finished“ moved to the core (`GenerationNoticeText`, tested); iOS's services post
  them as before. Android posts them with `BackgroundWork.postNotice` on a „Finished work“ channel,
  or quietly on the tutor channel while the app is in front (iOS shows no banner then either). The
  permission is asked once, when a story or a batch starts (shared with the download ask).
- **Batch queue, stories only.** Short Stories ▸ Batch Queue and New Story ▸ „Add to Batch Queue
  instead“ (iOS's button). `StoryQueue` keeps the jobs in `files/Queue/stories.json` (iOS keeps its
  `BatchJob`s off sync too), writes them top to bottom with `StoryWriter` (as New Story, translation
  per the setting), Pause/Stop as iOS (a stopped job goes back to the queue, nothing half-written is
  kept), a job the app was closed during is queued again, and one notice at the end. Emulator: two
  dialogue stories queued, run with the app in the background, both saved, „2 jobs finished“ posted.
- **Not ported, on purpose:** iOS's queue also makes flashcard decks and card pictures and has the
  planner („Plan It for Me“) and reordering; Android has no deck generator or pictures yet, so its
  queue is stories only, jobs run in the order added (remove with the minus button). The queue's run
  loop is Android's own: iOS's is tied to SwiftData and its three job kinds; worth moving to the
  core when decks come to the queue.
- **Found:** a tutor glossary can list a word twice, and SkipUI's List aborts on the repeated row
  key, so such a story crashed the reader on open. The shared `StoryWordKey` now keys by position too.
- **Phase 9:** story pictures and picture layouts. AI-written Kasus stories stay off (off in iOS
  release). Screens: `android-parity/stories/emu81q-*` (progress, queue, running, finished, notice),
  Pixel `px81q-progress` (empty), `px81q-queue` (empty; nothing queued on the Pixel).

### 8.2 Schreiben typed
- Split `JournalKind` and the writing-check types out of `JournalEntry.swift`.
- Add a journal record.
- Move `WritingTutor` into the core and have `TutorStore` adopt it.
- Then build Tagebuch, Aufsatz and Prüfen. `writing_prompts.json` already ships.

**Notes (done, 24cfa6c):**
- **Core split (iOS unchanged, moves).** `JournalKind`, `JournalPromptSource` and the check types
  went to `Models/JournalTypes.swift`; what an entry's fields mean (kind, display title, word count,
  staleness) to `JournalEntryFacts`, which `JournalEntry` and Android's record both adopt, with the
  room's small rules beside it (`JournalEntries`: the day's word credit, today's page, the
  timeline's months and filter, the Today plan's input and prompt). `WritingTutor` and
  `WritingCheckRunner`'s flow are core (`WritingTutor.swift`); iOS keeps the MLX tutor, the pick and
  the writes onto its row. `WritingTutorCheck`, `WritingPromptBank` and the DEBUG canned tutor are
  linked; the stray-noun gate moved to `WorksheetStrayNouns` so the worksheet parser stays out.
- **Record.** `JournalEntryRecord` (Records/JournalRecords.swift), the codec's payload; golden
  samples (a checked essay with a lookup, a bare page) in `SyncGoldenTests` and
  `SyncRecordTests.journalMatchesIOS`. Core tests for the flow: `WritingCheckRunnerTests`.
- **Android.** Home ▸ All Activities has the Schreiben card: the hub (Heute schreiben /
  Weiterschreiben, Neuer Eintrag, Neuer Aufsatz, Zuletzt, Alle Einträge), the timeline by month
  with iOS's filter, and a typed editor (header, prompt card with its sentence starters, title,
  autosave a second after typing, the day's words and minutes as iOS). Prüfen and Neuer Aufsatz are
  iOS's views (linked, through `JournalCheckHost` / `JournalPromptHost`; iOS has boxes in their
  `+Platform.swift`), as are the rows, the editor's header and prompt card, and the tile. The
  Today plan's „Schreib ein paar Zeilen“ opens today's page. `TutorStore` is the check's
  `WritingTutor` (90 s watchdog per call, as iOS). On Android the essay tabs are a menu (four
  segments wrap) and the bank is one list with topic rows (SkipUI draws ForEach-made Sections as
  plain rows).
- **Checked on the emulator (Gemma 4 E2B):** a Tagebuch page and an A1 essay typed, checked
  (sentences, English left alone, score, comment, the lesson chip), Übernehmen with the debug
  canned tutor (`schreiben.debugCanned` in defaults.xml), delete, Vom Tutor's prompt, a restart
  (entries and checks kept), the day's `wordsWritten` 58 and `writingSeconds` 180. Pixel: looked only.
- **Found:** Gboard still changed words as they were typed through adb („komme“ → „kommen“,
  „meine“ → „meinem“), although the field asks for no autocorrect (SkipUI passes
  `autoCorrectEnabled: false`); see manual-tests. The E2B tutor often answers „richtig“ while
  writing a corrected sentence, or answers only some lines; the parser then reads „right“ or
  „didn't answer“. Same prompt and parser as iOS; a model question, not an Android one.
- **Left:** the Pencil page (stylus step), Nachschlagen (needs the dictionary DB), Mit dem Coach
  teilen (`JournalCoachShareSheet`; its plan builder still reads `JournalEntry`), the umlaut strip
  and DE/EN switch of iOS's UIKit editor (Android's keyboard has its own), starters go on the end
  of the text (no cursor position in SkipUI's field). Screens: `android-parity/schreiben/`.

### 8.3 Schreibblatt on the phone
- Pick, setup, PDF (Android `PdfDocument`), Fertig, then practise as cards.
- No AI and no ink: it's iOS's iPhone flow.
- `SchreibblattLayout` needs an import guard and a local-only record path.

**Notes (done, 926f7dd):**
- **Core (iOS unchanged, moves).** `SchreibblattLayout` and `SchreibblattTableNav` import
  CoreGraphics under `#if canImport(CoreGraphics)` (core_sync allows that guard now), and with
  `SchreibblattPractice` they are core files. What a sheet's fields mean (words, layout, parts,
  summary) is `SchreibblattSheetFacts`, adopted by iOS's `SchreibblattSheet` and Android's sheet.
  `SchreibblattPrint.swift` holds the drawing's arithmetic the iOS renderer now reads (text fit,
  English column width, notebook lines, the paper colours) and the page in the renderer's order
  for a platform without Core Graphics. The checkpoint's and finish screen's headings are
  `SchreibblattParts.checkpointSummary` / `finishSummary`; a mixed session's split per deck is
  `DeckMixCredit` (iOS's `creditDeckMix` calls it). PyramidService's two maturity bars moved to
  `PyramidService+Maturity.swift`.
- **Local-only record.** `SchreibblattSheetRecord` (core `Platform/…+Android.swift`) is
  `LocalOnlyRecord`: `RecordStore` keeps no server or pending copy for it, so no transport sends
  it and a delete leaves no tombstone (`RecordStoreTests.localOnlyRecords`). As on iOS, sheets
  stay on the device. Not in the golden file: iOS has no codec for it.
- **Shared views.** Wörter wählen, the setup screen, the format picker (Hochformat and Querformat
  only on Android), the iPhone sheet screen (`SchreibblattSheetDetails`, split out of
  `SchreibblattSheetView`), the checkpoint with Mehr Karten, the finish screen and the tile are
  iOS's files. Store pieces are in `+Platform.swift` per side; the 3D cheer has an Android stand-in
  (the scene's still, as iOS shows it with Reduce Motion), and the confetti falls on Android too.
- **Android.** Home ▸ All Activities ▸ Schreibblatt (above Schreiben, as iOS): the hub (in
  progress, Fertig, a set of parts as one row with its series screen, delete with a question for a
  set), the sheet screen with Fertig, share (PDF mit / ohne Heftlinien through the share sheet:
  `SheetPDF` in GermanVoice draws the shared page on `PdfDocument`, shared with
  `DeckFiles.shareFile` as `application/pdf`), the „…“ menu (format, Heftlinien, Nochmal schreiben,
  Karten üben, Weiter, Wieder öffnen), Fertig ▸ checkpoint ▸ Karten üben in the card player
  (flip-and-mark, no pause, results split per deck as iOS's deck mix), back to the checkpoint with
  Mehr Karten, next part in place, Abschließen ▸ finish ▸ back to the hub.
- **Checked on the emulator:** a 4-word sheet (PDF with lines: 2 A4 pages, header, „1 / 2“,
  Vorlage and three tables, ruling around them) and a 7-word set in 2 landscape parts (PDF on its
  side, two by two); Fertig, the cards (3 of 4, results as three deck shares „Mix · n of 4
  cards“, the miss at its deck place), the day's `sheetWordsWritten`, Mehr Karten and Karten
  auswählen, Weiter: Teil 2, Abschließen with the confetti, back to the hub past the flow, a
  format change on a finished sheet, deletes, a restart (sheets kept). TalkBack: no symbol names.
- **Left / differs:** no writing on the screen (stylus step); Endlos and Einzeln aren't offered on
  Android. The player has no „Weiter: Teil n“ button of its own at the end (iOS's `StudyOnward`):
  closing it shows the checkpoint again, which leads with the way on. Hub rows have no deck chips
  or deck filter strip yet. A long deck name in Wörter wählen pushes its row a little past the edge
  (SkipUI ignores `layoutPriority`). The primary button's icon in the checkpoint keeps the tint.
  SkipUI pops `navigationDestination(isPresented:)` only when it is on top, so leaving the flow
  steps back one screen at a time. Screens: `android-parity/schreibblatt/`.

### 8.4 Deutschkurs basics
- Courses, entries and homework, with no AI and no PDF. Then pasted handouts and the teacher
  report.

**Notes (done, 85ae34b):**
- **Core (iOS unchanged, moves).** `ClassCourse.Kind` / `ClassMaterial.SourceKind` are typealiases
  for `ClassCourseKind` / `ClassMaterialSourceKind`; `ClassWord`, the week arithmetic
  (`ClassCourseDates`) and `ClassLoop.swift` are core files. What a course's, an entry's and a
  handout's fields mean is `ClassCourseFacts` / `ClassEntryFacts` / `ClassMaterialFacts`, adopted
  by the SwiftData models and Android's records (a course's name is `courseName` there: a
  record's `name` is its sync name). `ClassNotesLists` holds the homework order, the week, the
  course page's groups, today's entry id and what the two editors save (`ClassEntryEdit`,
  `ClassCourseEdit`); the report's text is `TeacherReport` (iOS's builder gathers, then calls it);
  Diktat's course source is `DiktatCourseSentences`.
- **Records.** `ClassCourseRecord`, `ClassEntryRecord` (parent = course), `ClassMaterialRecord`
  (parent = entry), so a delete takes the entries and handouts along as on iOS. Golden samples
  (course full and bare, an entry with words, corrections and recall, a pasted handout) and
  `SyncRecordTests.classNotesMatchIOS`; `ClassNotesTests` for the lists, the edits and the report.
- **Shared views.** The course and entry editors (with „Paste a list“), the rows, the help sheet,
  the report screen and the Home tile are iOS's files; each side's store and share pieces are in
  `+Platform.swift` (`ClassCourseRef` / `ClassEntryRef` / `TeacherReportCourse` are iOS's models,
  Android's records). The editors' keyboard „Done“ bar is iOS-only (on Android it landed in the top
  bar and pushed Save onto Cancel). DatePicker ranges are shimmed away on Android.
- **Android.** Home ▸ All Activities ▸ Deutschkurs (first of the wide cards; iOS has Job prep above
  it): the hub (courses, Log a class, Add a handout, homework with its tick, this week, class
  decks, finished courses, „How it works“), a course (header with links, its deck, the report,
  homework, entries by „Woche N“ or month, handouts, Edit with Finished and Delete), an entry
  (grammar pills open the quick lesson, words with the voice, „Add n to the course deck“ into the
  course's own deck as iOS makes it, notes, homework, handouts, the teacher's corrections read
  only), pasted handouts (paste ▸ check the title ▸ attach to today's entry or the entry it was
  opened from; read the text and save the words looked up on another device), and the report
  (shared as text, or as an A4 PDF drawn with `SheetPDF`). Diktat's „Deutschkurs“ source now lists
  Android's courses. Home's category grid is rows of two now: as a LazyVGrid inside the page's
  ScrollView it stopped the page scrolling and squeezed the wide cards (already visible in 8.3).
- **Checked on the emulator:** a first class logged with a new course (grammar, a topic, a pasted
  word list of three, notes, homework with a due date), the entry page, two words into the course
  deck and the deck in the player, a pasted handout, the course edited (teacher, A2, 14 weeks from
  2 Nov, Mon and Wed at 18:00) giving „Woche 5 von 14“ and the entry under „Woche 5“, the report
  („Seit dem 25. November“) and its PDF, the homework ticked off, a second course and the „Which
  course?“ question, that course deleted, a restart (all kept), Diktat's course row. TalkBack: no
  symbol names. Screens: `android-parity/deutschkurs/`.
- **Left / differs:** PDF and photo handouts, double-tap lookups and the translation reader (need
  text intake and the tutor reader), worksheets, the intro wizard and Erste Schritte checklist,
  Vor/Nach der Stunde and Today's class rows, Sprechen vorbereiten, asking the teacher and editing
  her corrections, decks from a document or linked from the Library, the Kasus/Präpositionen
  practice rows under „Behandelt“, „Use my class notes“ for the tutor. The handout page has a
  Delete button (iOS deletes from the list by swipe). Android's `Calendar.current` starts weeks on
  Monday on the en-US emulator (iOS: Sunday), so the weekday row and a Sunday start's „Woche“
  count follow that. A long entry title is cut without „…“ in its row (SkipUI).

### 8.5 Job prep
- Interview from pasted text (if 3.6 didn't already do it).
- Lebenslauf from pasted text.
- Posting reading with Collect and Häufige Wörter.

**Notes (done, 8c02d25):**
- **What 3.6 left.** The pasted-text interview was there; 8.5 adds iOS's Job prep entry to it (the
  setup locked to Interview, no type picker), a posting's text and details filled in from the
  reader with the chat linked to the posting (`jobPostingID`), and „Use my résumé“ (the Kurzprofil
  takes its slice of the posting budget, a résumé alone is enough to start, and a reopened chat
  re-reads the résumé as iOS's `makeConfig` does).
- **Core (iOS unchanged, moves).** The JobVocab cluster is core code: `GermanCompound`,
  `JobAdGlossary`, `JobVocabAnalyzer`, `JobVocabCoverage`, `JobVocabDeck` (rows, known English,
  the tutor's batch translation typed on `TutorGenerating`) and `JobVocabBasket`. Per platform:
  the sentence split (`JobVocabSentences`: NLTokenizer on iOS, a stop-and-capital splitter with
  the usual abbreviations on Android) and the card rule (`JobVocabCardRule`: iOS's document-deck
  rule; Android's has no language recognizer, so an „English“ side of three German words without
  an umlaut gets through). The SwiftData halves (deck words, the saver,
  `index(postings:decks:)`) are iOS `+Platform` files. `JobPostingFacts` (+ `JobPostingSourceKind`)
  is what the model and the record share; `ResumeFact` has its own file.
- **Records.** `JobPostingRecord` with iOS's codec payload (golden „JobPosting paste“,
  `SyncRecordTests.jobPrepMatchesIOS`). The résumé is `ResumeRecord`, local-only like iOS's
  `Resume` (`LocalOnlyRecord`, Android-only file).
- **Shared views.** The hub's rows (`JobPrepRows.swift`, moved out of the hub) and the Home tile.
  The hub, paste flow, reader, save sheet, Häufige Wörter and Lebenslauf are Android views that
  follow iOS's sections and copy: iOS's are SwiftData, WebKit and PDFKit through.
- **Android.** Home ▸ All Activities ▸ Job prep, above Deutschkurs. Study a job ad: paste ▸ check
  title, company, place ▸ the reader (saved words in colour, the Formeln underlined and listed with
  ⊕, looked-up words from other devices, the posting's deck, „Your decks cover n %“, interviews for
  the posting). Collect (the list button): the text becomes tappable words, picks turn yellow, the
  bar's „Add to deck“ opens the save sheet (deck picker, English from lookups/decks/Formeln/Goethe,
  „Translate n with the tutor“, editable rows). Häufige Wörter: Wörter / Wendungen / Formeln, the
  ads to count, „in at least n of m ads“, iOS's filters (as ✓ buttons in a menu), tick ▸ Add to
  deck. Lebenslauf: paste, Kurzprofil (typed or by the tutor), facts (split by the tutor or added),
  career words into the „Lebenslauf“ deck.
- **Checked on the emulator:** a pasted posting with company and place, the reader, Collect with
  five picks, two saved into the posting's deck („Study 2 cards“, coverage 7 %), Häufige Wörter
  for the ad, a résumé pasted with a Kurzprofil and a fact, the interview setup from the hub
  (Lebenslauf section, posting budget 2,500) and from the posting (filled in), a restart (all
  kept). TalkBack: no symbol names. Not run: the tutor calls (the save sheet's translation, the
  Kurzprofil, facts, career words) and a full interview with the résumé. Screens:
  `android-parity/jobprep/`.
- **Left / differs:** the link clipper with its page copy and PDF import (need text intake, phase
  9), PDF/photo résumés (same), double-tap lookups and the inspector, selecting a phrase to
  collect (Formeln and Wendungen cover phrases), splitting compounds in the save sheet, the
  context sheet for a counted word, the Pencil, the „All n“ postings list. In Collect the text
  shows as words without punctuation (a chip per word; not timed on a long ad yet).

## Phase 9: platform modules (each L, own plan)

Bridged Kotlin modules, each started with a spike in a scratch app before it goes into the real
app:
- **Text intake:** OCR (ML Kit), PDF text with positions, URLs. This unlocks From a document,
  Paper, photo scan, handouts and worksheets.
- **`KarteiInk`** (Jetpack Ink): Write it → Schreibblatt on a tablet → journal ink → worksheets →
  Quick Draw / Atelier. Plan: `android-parity/stylus.md`.
- **`Kartei3D`** (SceneView + GLB): Figur, verb and Kasus scenes. Plan:
  `android-parity/3d-android.md`.
- **Themes and fonts:** the four iOS themes, with open-licence substitutes for Noteworthy, Marker
  Felt and Futura.
- **Google Drive sync:** the transport for the sync plan (`docs-site/content/docs/android/sync.mdx`).
- **Pictures:** OpenRouter with keys in the Android Keystore, card pictures in `.kartei`, the
  Bildermappe, Zeichnen.

When a phase finishes, re-run `tools/shared_views.py`, update the counts in the audit's "Where
things stand", and add anything new found on the phone to this file.
