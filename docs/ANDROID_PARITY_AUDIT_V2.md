# Android parity audit, v2

What the iOS app has that Android still doesn't, two days after [v1](ANDROID_PARITY_AUDIT.md).
Written 2026-11-29 from `android-port` @ be49f95 (0 ahead / 3 behind main; main's 3 are
Schreibblatt work), a test of the current debug APK on a real Pixel 9a, and the new docs site's
feature list (one docs `##` section = one feature).

Detail per area, with one entry per docs section (status, iOS vs Android differences with
`file:line`, blocker, next step, effort):

- [`v2/shell.md`](android-parity/v2/shell.md): Home, tab bar, Library, Settings, onboarding and placement, Fortschritt, Modelle
- [`v2/learning.md`](android-parity/v2/learning.md): cards, Wortschatz, decks, grammar, 3D
- [`v2/tutor-skills.md`](android-parity/v2/tutor-skills.md): Hören, Spiele, Sprechen, Lesen, Tastatur, tutor infrastructure
- [`v2/making-work.md`](android-parity/v2/making-work.md): Schreiben, Schreibblatt, Zeichnen, Deutschkurs, worksheets, Job prep, and the foundations still missing
- [`platform-capabilities.md`](android-parity/platform-capabilities.md): the iOS entitlements and
  background modes (background downloads, continued GPU processing, increased memory, audio,
  push, notifications) and what Android needs for each
- [`icons.md`](android-parity/icons.md) + [`icon-map.csv`](android-parity/icon-map.csv): the icon audit (every SF Symbol, its Android-legal match, the symbolset pipeline); its status now is in [Icons](#icons) below

iOS and Android side by side: `android-parity/shots/v2-*.jpg` (Home, Karten, Grammatik, Hören,
Spiele, Gespräch, Settings, Library).

Effort: S ≈ a day or two, M ≈ a few days to two weeks, L ≈ three weeks or more.

## Where things stand

- **Size:** iOS is ~192k lines of Swift. Android has ~6k lines of its own (screens, store, voice)
  on 116 shared core files.
- **By feature** (about 100 learner-facing docs sections, Mac-only ones left out; counts are
  approximate): **1 matches iOS** (Phrasen), **~28 partial**, **~71 missing**.
- **Why:** Swift for Android compiles Swift and Foundation. The iOS screens also use SwiftData
  (262 files), parts of SwiftUI that Skip doesn't map, and Apple-only frameworks. So the logic is
  shared and the screens were rewritten as smaller Android versions. That's where the look and
  behaviour drift comes from. It isn't branch drift.

| Area | Present | Partial | Missing |
| --- | --- | --- | --- |
| Shell (Home, Library, Settings, onboarding, Fortschritt) | 0 | ~12 | ~14 |
| Learning (cards, decks, grammar) | 0 | 10 | 11 |
| Tutor + skills (Hören, Spiele, Sprechen, Lesen, Tastatur) | 1 | 6 | 14 |
| Making + work (Schreiben, Deutschkurs, Job prep) | 0 | 0 | 32 |

## Changed since v1

Done, checked in source:
- **Database plan steps 0–10:** SkipSQLPlus record store with iOS sync payloads, one Wortschatz
  deck on iOS card ids (with migration), the study-day log and streak, the daily new-word budget,
  coach memory, saved chats, the phrase library, `.kartei` import/export with user decks and
  results, Auto Backup, and an iOS test that reads Android's records.
- **Tutor on a real phone:** in-app GGUF download from Hugging Face with resume, SHA-256, a space
  check and delete. Gemma 4 E2B Q4_K_M ran on the Pixel 9a: Satz prüfen in ~10 s (11 tokens/s),
  a Gespräch turn in ~30 s, both with correct German corrections.
- **Speech-to-text** for the tutor (`GermanEar`, `AndroidSpeechInput`).
- **Conversation settings** on iOS's `ChatPrefs` keys (3 toggles missing), Coach's Notes.
- **Icons:** 463 symbolsets, so Android views use the iOS SF names.
- **Data files** v1 listed as missing now ship: kasus concepts/stories/triggers, gap choices,
  placement grammar, writing prompts.
- **Sync specs** for every remaining kind are in `SyncKinds.swift` (records and stores aren't).

Not changed: Kasus drills and path, Matching, Hören beyond Zahlen, Stammtisch, Lesen, all of
Schreiben / Deutschkurs / Job prep / Zeichnen, onboarding and placement, gamification, themes,
reminders, 3D in the app, ink, text intake.

## Fix first: bugs (each S or less)

1. **Model download dies when the screen locks** ("Could not resolve host"; Resume works). Plain
   in-app download, no retry, no background service (`TutorStore.swift:70-89`,
   `GGUFDownloader.swift:38`). Auto-resume with backoff (S), then a foreground service (M). Every
   tutor feature depends on this.
2. **Flashcard fronts give the gender away:** article and gender tint on the front, and the speaker
   reads "der Berg" (`DeckViews.swift:326-335`). iOS hides the article behind „der · die · das?“
   (`FlashCardView.swift:163-179`).
3. **Auto-play replies does nothing:** the Android host is created without the setting
   (`TutorViews.swift:284`; `MemoryConversationHost` defaults `autoPlayReplies` to false), so the
   toggle in Settings ▸ Conversation is ignored. One line.
4. **The voice reports "finished" as soon as it starts** (`AndroidSpeechOutput`,
   `TutorViews.swift:172-175`). It blocks Stammtisch timing, auto-play pacing and replay counts.
   Needs `UtteranceProgressListener` in `GermanVoice`.
5. **No accessibility labels anywhere:** zero `accessibilityLabel` / `accessibilityHidden` calls
   in `DieKartei/`. TalkBack reads "speaker.wave.2.fill", "gamecontroller.fill"; the
   Galgenmännchen keys have no labels. SkipUI supports both modifiers. Make it a rule before
   more screens are ported.
6. **Due words used in a chat don't count as reviews** (no review tracker passed in,
   `TutorViews.swift:299`).
7. **"Show English meaning" for corrections never shows** (setting exists, chat ignores it).
8. **Coach's Notes thresholds differ** (Android 0.2/0.1, iOS 0.15/0.4): the same score reads
   differently on each app.
9. **Galgenmännchen colours hits green**, against the app's no-green/red rule.
10. **Library "1 gelernt" on A2 and B1** after one A1 card: not a bug in the counts (one card per
    word; 463 of 579 A1 words are also on A2), but the per-level rows mislead, and iOS doesn't
    show them in the Library at all.

## Cheap UI differences (S each, existing screens)

Ranked by how much they make Android feel like the same app:
1. Home: For You / All Activities picker and tile grid; "Up Next" with Start instead of "Today";
   Hören icon `headphones` in ochre (Android uses Phrasen's `ear.badge.waveform`); subtitles from
   `ActivityCategory` / `HoerenTile`; a "Kein Tutor geladen" card linking to the model screen.
2. Settings: iOS pane icons and grey summaries (`SettingsPane`), a Model group, "Model &
   Downloads" instead of "Tutor Model", Your Level as a push screen (A1–C1), a download badge
   on the tab; hide engine stats (threads, tokens/s) from learners.
3. Library: Decks / Chats / Phrases segments, Goethe rows moved to Vocabulary, iOS deck-row
   layout ("Last: c/t — % — time") and empty states.
4. der/die/das and Präpositionen: fill the answer in its gender/case colour (not green/red) and
   auto-advance on a correct tap, as iOS.
5. Cards: "Default" not "Classic"; tint the Anki buttons on user decks; "N / M" counter with
   elapsed time; word-type pill; Leitner mode (unblocked: session number = saved results).
6. Gespräch: scenario name as title, "End & get my report" confirm, slow replay and icon buttons
   on replies, Hear it / Slow under a correction, umlaut key row; an Interview option (prompts are
   already in the core, `ConversationPrompts.swift:26-60`).
7. Zahlen-Diktat feedback as iOS ("Nicht ganz", your answer struck through, the big number,
   spelling in italics).
8. Grammar: Lückensätze under Präpositionen ▸ Fill in the Blank; lesson pager dots and the
   „Lektion · <Fall>“ title; tab title „Grammatik · Grammar“.
9. Re-tapping a tab pops to its root. Settings footer names the rooms that aren't on Android yet.

## Icons

The icon audit ([`android-parity/icons.md`](android-parity/icons.md)) is mostly shipped. What's
left is small.

**Done**
- **463 symbolsets ship:** Material 423, Phosphor 16, Lucide 14, Tabler 10. They're generated
  from `icon-map.csv` by `scripts/android_symbols.py`, and add +1.05 MB to the APK.
- **Android views use the iOS SF Symbol names unchanged.** The tab bar and Home rows render with
  no "Unable to find system image" lines in logcat.
- **`python3 scripts/android_symbols.py --check` passes today:** every symbol literal in the
  Android UI module and the core has a symbolset.
- **No SF Symbol artwork ships on Android:** Apple's licence doesn't allow it.

**Open**
1. **TalkBack reads icon names** ("speaker.wave.2.fill"). The icons render, but SkipUI uses the
   name as the spoken description. This is bug 5 under "Fix first": `.accessibilityHidden(true)`
   on decorative icons and `.accessibilityLabel` on icon-only buttons. S.
2. **Licence notices aren't shown.** `Resources/ICON_LICENSES.txt` ships, but Settings ▸ Sources &
   Credits doesn't display it. Apache-2.0, MIT and ISC all require the notice. S.
3. **The guard doesn't run automatically.** `--check` isn't in `scripts/check_android.sh` or the
   pre-push hook, so a new icon only fails at runtime as a warning triangle. Add it to the check. S.
4. **Two iOS names have appeared since the inventory with no symbolset:**
   `plus.square.on.square` and `square.and.arrow.down.on.square`.
   - After merging main, add their rows to `icon-map.csv` and regenerate.
   - Once iOS view files are shared (next section), widen `--check` to the shared view files too.
     Today it scans only the Android module and the core. S.
5. **The custom Bauhaus drawings (8–10) aren't made yet.** Library glyphs stand in for them:
   - `rectangle.stack` (Phosphor `cards-three`, the deck mark);
   - `brain.head.profile` (Material `psychology`, the Library tab);
   - `figure.stairs`, `pyramid.fill`, `hare.fill`, the three WordArt geometry marks and the two
     3×3 game grids.
   Drawing them is Kyle's call on style. M for the set.
6. **None of the app's own images are on Android yet** (0 imagesets in the Android
   `Module.xcassets`):
   - the 37 `pyramid-icon-*` Lernpyramide pieces;
   - the model and source logos (`logo-gemma`, `logo-ibm`, `logo-goethe`, …), which Model &
     Downloads and Sources & Credits use;
   - `figur-still`.
   Copy the imagesets and load them with `Image(name, bundle: .module)`. The 7 `voice-guide-*`
   screenshots show iOS Settings, so Android needs its own if it gets a voice guide. S.
7. **Icon drift on existing screens.** On Home, Hören uses `ear.badge.waveform` (iOS's Listening
   category icon). iOS's own Hören tile uses `headphones` in ochre (`HoerenTile.swift:14`). It's
   on the cheap UI list above.
8. **Rendering limits, unchanged from the icon audit:**
   - SkipUI draws every icon in one tint, so multicolour, hierarchical and palette modes don't
     carry over.
   - `.symbolEffect`, `.contentTransition(.symbolEffect)`, `.symbolRenderingMode` and
     `.imageScale` don't compile under Skip. They need the no-op shims from `icons.md` §6, the
     same shim the shared screens need.
   - Dark mode hasn't been checked on a device.

**Why this matters for sharing screens:** symbolsets are keyed by the SF name, so iOS view files
need no icon changes to compile and render on Android. Icons are the one part of the
shared-screens plan that's already solved. Items 3 and 4 keep it that way.

## Top gaps by user impact

1. **Tutor download reliability + RAM check** (above). S–M. *Done: download in 1.1, the RAM check
   and model advice in 7.1 (rules shared in the core's `TutorAdvice`, iOS's Memory Check sheet linked).*
2. **Onboarding and the placement check.** The engine is Foundation-only and its JSON ships;
   add the four Placement services to the core, route `PlacementService` through
   `SharedDefaults.store`, build the quiz and a 2–3 step wizard. S + M.
3. **Kasus path** (units, 19 drill types, stories, progress): the heart of grammar. One blocker
   left: move the value types out of `KasusService.swift` (from line 36). L.
4. **Home For You + gamification:** split `TodayPlanner` (imports SwiftUI) and make
   `ExperienceService` generic over `StudyDayCounts` (already in the core). That gives Up Next,
   the level card and the goal ring; then badges, celebrations, the streak calendar. M.
   *(6.1: XP, levels and the goal are in the core; Home's level card and Tagesziel ring and
   Settings ▸ Gamification are iOS's view files on Android. XP is read off the study log, so
   nothing new is stored or synced. 6.2: badges, celebrations and the streak calendar's rules
   are in the core too; Your Streak with the day sheet, Fortschritt (level and badges) and the
   celebration card run on Android. Left: the pyramid, Der Weg, This Week, Monatsbericht.
   6.2 part 2: the Lernpyramide (2D), Gespräche, This Week and the Monatsbericht are shared too,
   and the day sheet lists rounds. 6.2 done: Dein Weg (rules in the core, sections shared, die
   Figur as a still on a flat climb), the check history and the drill deck are on Android too.
   Live 3D (the pyramid, the climb) waits for 9.x.)*
5. **Stories (Lesen),** which also carry Worum geht's? and read-aloud: StudyStory records and the
   `StoryStudyService` split. L. *(8.1, part: the records, the steps' prompts and parsers in the
   core, and a list, reader and quiz that are iOS's views over Android's records; reading time,
   quiz attempts and the story badges count. Then New Story on the phone's tutor (the writing
   steps are the core's `StoryWriter`, iOS's form and overlay linked), Vorlesen & mitlesen with
   the spoken word marked, Hören mode with Worum geht's? (iOS's cards linked), translating on
   demand and Library ▸ Reading. Left: double-tap lookups and saving words, pictures, a voice per
   speaker, the story progress screen.)*
6. **Wortschatz hub** (scope, Karteikasten, paused session): `WortschatzService` off the iOS card
   model. M.
7. **Conversation setup depth** (level, formality, focus, From Decks, Stammtisch) and **speech out**
   (voice picker, word/finish callbacks). S–M each; Stammtisch is S after that.
   *(7.2: Settings ▸ Voice picks one of Google's German voices for the whole app, plays samples and
   downloads a missing one from the app. Dialogue voices wait for stories.)*
   *(7.3: the setup is iOS's sections with From Decks over the Library's decks, the rules in the
   core's `ConversationSetupChoices`; a Speaking page; the recruiter warm-up. Stammtisch is 7.4.)*
   *(7.4: Stammtisch runs on iOS's bar and setup section, the timer on the voice's real end, the
   noise made on the phone. 7.5: the report and its deck builder are iOS's view files, over the
   core's `ChatReviewDeck` and a small deck-store protocol.)*
8. **Schreiben typed** (journal, essay, Prüfen): `JournalKind` split, a record, `WritingTutor` into
   the core. M.
   *(8.2: done. The journal's types and facts, the check's flow and the prompt bank are core code;
   entries are `JournalEntryRecord`s. Prüfen, Neuer Aufsatz, the rows and the editor's header are
   iOS's files on Android; the hub, timeline and typed editor are Android's. Left: the Pencil page,
   Nachschlagen, Mit dem Coach teilen.)*
9. **Schreibblatt on the phone** (pick, setup, PDF, Fertig, practise as cards): no AI, no ink. M.
   *(8.3: done. Layout, practice ranking, print arithmetic and the sheet's facts are core code;
   sheets are local-only `SchreibblattSheetRecord`s. Wörter wählen, setup, the iPhone sheet screen,
   checkpoint and finish are iOS's files; the PDF is drawn on `PdfDocument`. Left: writing on the
   screen (stylus), Endlos/Einzeln, the hub's deck chips.)*
   *(8.4, Deutschkurs basics: courses, entries, homework, pasted handouts and the teacher's report
   on Android. The facts, lists, editors' saves and the report's text are core code; courses,
   entries and handouts are records with iOS's payloads. The two editors, the rows, the help sheet,
   the report screen and the tile are iOS's files; the hub, course, entry and handout pages are
   Android's. Left: PDF/photo handouts and the tutor reader, worksheets, the intro and checklist,
   the loop around a session other than the report.)*
   *(8.5, Job prep: pasted postings, the reader with Collect and the Formeln, Häufige Wörter and the
   Lebenslauf on Android, plus the résumé and a posting in the interview setup. The JobVocab
   cluster is core code (sentence split and card rule per platform); postings are records with
   iOS's payload, the résumé a local-only record. The hub's rows and the tile are iOS's files; the
   rest are Android views. Left: link clipper and PDF/photo import (text intake), double-tap
   lookups, phrase selection, the Pencil.)*
10. **Diktat, Matching, Galgenmännchen setup**: data or engines already shared. S–M each.

Foundations still to build, in order: core splits (Kasus, Journal, Worksheet, Glossary/StudyStory,
QuickDraw) → records for the 8 remaining synced kinds plus a local-only store path → bridged
modules (notifications, PDF writing, text intake OCR/PDF/URL, `KarteiInk`, `Kartei3D`, WebView,
Keystore for OpenRouter) → theme tokens and open-licence fonts → Google Drive sync.

## The bigger lever: one set of screens

Porting screen by screen keeps two versions of every screen, and they drift apart with every iOS
change. The alternative is to compile the iOS screens themselves into the Android app, so a
screen converted once is fixed on both apps.

**Why the iOS screens don't compile on Android today:**
- **SwiftData in the view:** `@Query`, `@Environment(\.modelContext)` and `@Model` objects passed
  around. With the Apple-only imports below, that rules out 183 of the 342 view files under
  `Features/`.
- **Apple-only services read straight from views:** `MLXModelManager`, `MLXGenerationService`,
  `SpeechService`, `ThisDevice`, `UIImage`.
- **SwiftUI that Skip doesn't map:** `Canvas`, `TimelineView`, `symbolEffect`,
  `contentTransition`, `sensoryFeedback`, custom `Layout`, `ViewThatFits`.
- **App types that aren't in the shared core yet:** theme tokens, the Kasus drill types, palettes.

**How it would work, reusing what the core already does:**
- **Same files, no copies:** iOS view files are symlinked into the Android app's `DieKartei`
  module, the way `DieKarteiCore` links the portable logic. A list file (`shared_views.txt`) plus
  a prune step like `scripts/core_sync.py --prune` builds for Android and drops whatever fails.
  The iOS target keeps compiling the files in place, so iOS needs no `import` changes.
- **Data through the store protocols:** the database work added `DeckStoring` and co. iOS
  screens move from `@Query` to a small view model over those protocols; on iOS an adapter keeps
  SwiftData underneath. This is the big refactor, done one screen at a time.
- **Apple-only parts behind protocols,** as the tutor already is (`ConversationHost`,
  `SpeechOutput`, `SpeechInput`): a `TutorStatus` / model-picker protocol for `MLXModelManager`,
  `SpeechPlayer` for `SpeechService`, and an image type for `UIImage`.
- **A small `#if SKIP` shim** for the unmapped modifiers: a no-op `symbolEffect`, and
  `sensoryFeedback` mapped to Android haptics. `Canvas` drawings get redrawn with shapes, as v1
  already says for the gallows and the pyramid.

**What's closest** (a static pass, not a build; full table in
[`v2/shared-views-ranked.md`](android-parity/v2/shared-views-ranked.md), regenerate with
`docs/android-parity/tools/shared_views.py`):
- 159 of the 342 view files have no SwiftData and no Apple-only imports.
- **14 use nothing missing:** `FilterPill`, `HangmanKeyboardView`, `TappableText`,
  `ArticleRulesSheet`, `PrepositionExampleRows`, `SeinHabenGuideView`, `FlashcardPreviewOptionsView`,
  `ValidationInfoSheet`, `FlashcardTopicBrowseSheet`, `StoryStarterBrowseSheet`,
  `ExtractedTextReviewView`, `ModelEmphasisUI`, `ModelLoadingIndicator`, `ModelLogoImage`.
- **15 more need one type,** e.g. `ReflexivPronounTable` and `KarteikastenChart` (`AppTheme`),
  `WortschatzInfoSheet` and `GestureHelpSheet` (`ThemedBackground`), `LevelChoiceList`
  (`CEFRLevelChip`), `WordClassBadge` (`WordClass`), `StammtischBar` (`ConversationEngine`),
  `MeasurementsView` (`WeakSpotHistory`), and the Hören / Schreiben / Zeichnen home tiles.
- Almost all of these are leaf pieces (sheets, rows, keyboards, chips), not whole screens. The
  hubs and game screens are among the other 183, mostly because of SwiftData. So the route is bottom-up: share
  the pieces first, and the screens follow as their data moves onto the store protocols.

**Four splits that unlock the most files:**
1. **Theme tokens:** `AppTheme` (31 files) and `ThemedBackground` (24) into a Foundation + SwiftUI
   file both apps compile. This is also the themes item in phase 2.
2. **The tutor's status behind a protocol:** `MLXModelManager` (20) and `MLXGenerationService`
   (17). Android's `TutorStore` adopts the same protocol.
3. **The Kasus drill types:** `GrammarDrillSession`, `KasusDrillKind`, `KasusDrillRound`,
   `KasusGradedAnswer` and friends, about 10 files each. This is the same `KasusService.swift`
   split that the Kasus path needs anyway. Done in 5.1; the view-side blockers left are below.
4. **`SpeechService` → `SpeechPlayer`** (10 files): the voices plan's shared player.

**Suggested first test (S):**
- Symlink `FilterPill`, `HangmanKeyboardView` and `ArticleRulesSheet` into the Android module.
- Swap Android's own versions for them: the Galgenmännchen keys, the Library chat filters, and
  der/die/das's rules sheet.

**Result of the test (task 2.1): it works.** The three iOS files are linked into
`DieKarteiAndroid/Sources/DieKartei/SharedViews/` and are the only versions now: Android's own
`FilterPill` and key grid are gone, and der/die/das gained iOS's rules sheet (the ? button).
They render and behave as on iOS: the keys (hit filled, misses faded, 3 × 10) and the filter pills
(on, ✕, filtering) on the emulator; the rules sheet on the emulator and the Pixel 9a (dark mode).
The Pixel has one saved chat, so it shows no filter strip, and a Galgenmännchen game there would
log study time on Kyle's data: both are in `manual-tests.md`.

"Score 0" was optimistic: the static pass counts missing *types*, not environment keys, view
modifiers, or what Skip can't compile. What it took, and what each later file will hit too:

| Blocker | Fix | Where |
|---|---|---|
| iOS files have no `import DieKarteiCore` | the module imports it implicitly: `-testable-import-module DieKarteiCore` | `Package.swift` |
| `@Environment(\.appTheme)`, `.themedListRow()`, `.themedListScreen()` | Klar-only stand-ins until 2.2 links the real theme | `SharedViews/IOSViewShims.swift` |
| `GermanArticle.color` (iOS `GrammarPalette`) | stand-in over `AndroidPalette` | same |
| `.accessibilityLabel(String)`: SkipFuseUI's overload lacks `isEnabled`'s default | an overload in the shim | same |
| `.tertiary` is unavailable in SkipFuseUI | shim falls back to `.secondary` | same |
| `@Environment … private var`: Skip can't bridge private view state | drop `private` (iOS: no change) | the iOS files |
| `#Preview`: no macro on Android | `#if !os(Android)` around it | the iOS file |
| `accessibilityAddTraits([.isButton, .isSelected])` **crashes** Android: SkipFuseUI's `AccessibilityTraits.init()` is `self = []`, which recurses until the stack overflows | `.isButton.union(.isSelected)` (same traits on iOS); the a11y lint now rejects the literal | `FilterPill.swift` |
| `Label(_, systemImage:)`, and symbols next to text in a button: TalkBack reads the symbol's name | `Label { } icon: { Image(…).accessibilityHidden(true) }`, hidden pill icons | the iOS files |

iOS-visible effects: none, except VoiceOver on a filter pill now reads only its label and
"selected", without the icon's name (the icons were decoration).

Takeaways for 2.2–2.5: the shim file is the place for API gaps (one fix covers every linked file);
the edits to iOS files are small and mechanical (`private` on bridged state, `#Preview`), which
is what 2.5's prune step should apply or report. The theme stand-in goes when 2.2 lands.

Screenshots: `android-parity/shared-views/` (`emu-keys`, `emu-filters`, `emu-rules`, `px-rules`).

**The theme on Android (task 2.2).** iOS's `AppTheme.swift` and `ThemeEnvironment.swift` are now
compiled by both apps, with `ModelTheme.swift`, `GrammarPalette.swift` (gender and case colours)
and a shared `DecorativeLabel.swift`; the 2.1 stand-in is gone. What's platform-specific moved
beside them, under the same names on both sides:

| iOS (`AppTheme+Platform.swift`, `RuledPaperOverlay.swift`) | Android (`SharedViews/AppTheme+Platform.swift`) |
|---|---|
| `ThemeSystemColor`: UIKit grouped colours | Material surface for the ground; a 6 % tint of the text colour for cards and tiles, a step off the ground in both modes |
| `Color(light:dark:)`: dynamic UIColor | a colour asset per pair, `ld-<light>-<dark>.colorset` (SkipUI reads light/dark assets), written by `scripts/android_colors.py`; `check_android` fails on a missing one |
| `firstAvailable`: installed-font check | system font (Noteworthy and Futura aren't on Android) |
| `RuledPaperOverlay`: `Canvas` | draws nothing (Kritzel isn't offered on Android) |
| `ThisDevice`: hardware model | "Android", "phone" |

Android's shell publishes `\.modelTheme` like iOS's (the chosen tutor on the phone), so Klar's
tint can follow the tutor where a shared view asks for it. Only Klar is in use on Android (no
picker yet), in light and dark; gender colours now come from iOS's palette, dark shades included
(checked on the emulator in both modes).

New views: `WortschatzInfoSheet` (Wortschatz ▸ ⓘ, as on iOS's hub) and `GestureHelpSheet`
(compiles; not shown yet: it explains chat gestures Android's chat doesn't have). Not
`ReflexivPronounTable`: it lays out with `Grid`, which SkipUI doesn't implement, so it waits for
a Grid stand-in (2.5). `shared_views.py` now lists `Grid` as unmapped (24 files use it).

More of what Skip needs, found on the way (same kinds as 2.1, now in the shim or as iOS edits):
private view *types* can't be bridged either (`private struct … : View/ViewModifier`); a generic
`accessibilityLabel` overload made `"…" + parts.joined(…)` ambiguous (the shim takes `String`);
`strokeBorder(color.opacity(x))` is ambiguous in SkipFuseUI (a `Color` overload in the shim);
`Color(.secondarySystemBackground)` → `ThemeSystemColor.secondaryBackground`.

**The tutor's status (task 2.3).** Views that showed the runtime took `MLXGenerationService`;
they now take `any TutorStatus` (DieKarteiCore), which `MLXGenerationService` and Android's
`TutorStore` both are. Shared so far: `ModelLoadingPanel`, `ModelLoadingIndicator`,
`ModelLogoImage` and the chat's `ModelLoadingBanner`. Android maps its two steps (the chosen
model's download, then the load into memory) onto iOS's one, and `cancelLoad()` drops a load in
flight. The shim gained `TimelineView(.periodic)` (redraws on a timer) and no-op
`monospacedDigit()` / `controlSize` (unavailable in SkipFuseUI; Android-only, since the Skip
project's iOS build has SwiftUI's own). The learner's tutor *choice* stays outside: iOS keeps four
on `MLXModelManager`, which is mostly settings (level, story options, chat options) and is the
next big blocker; it wants its own split onto SharedDefaults-backed settings.
Counts after 2.3: 11 iOS view files compiled into Android; 151 others without SwiftData or
Apple-only imports, 11 at score 0 and 17 at score 1. Checked on the Pixel (`px-tutor-loading`:
the panel while Gemma loads) and the emulator (`emu-tutor-loading`).

**The voice (task 2.4).** Shared code speaks through `SpeechPlayer` (DieKarteiCore): speak a line
with word ranges and a real finish, or stop. iOS's `SpeechService` and Android's
`GermanVoicePlayer` (GermanVoice) are the two players; the chat's `SpeechOutput` builds on it.
First shared user: the Hören room's `HoerenPlayer` (plays, replays, slow, natural end vs stop),
now in the core and used by Zahlen-Diktat on both apps. No speaking iOS view is linked yet: the
ten view files that call `SpeechService` are blocked by other types first. Checked on the iOS
simulator (`ios-hoeren-playing`), the emulator (`emu-hoeren-playing`) and the Pixel (Stopp for
the ~5 s of a slow phone number, then back; a stop mid-line doesn't move on).

**Zahlen-Diktat (task 3.7).** Android's drill is iOS's `ZahlenDiktatView`, linked; the round's value
types (`HoerenItem`, `ZahlenConfig`) moved into the core, and saving is a `+Platform` extension per
side (Android credits the day; saved rounds wait for 7.6). Checked on the emulator in dark mode
(`zahlen-wrong-dark`, `zahlen-right-dark`, `zahlen-summary`) and on the Pixel, looking only
(`px-zahlen-drill-dark`).

**Hören room (task 7.6).** Diktat, iOS's Zahlen setup, the Hör-Check and Statistik are iOS's files on
Android too, and rounds are kept as `HoerenRoundRecord`s (iOS's `HoerenRound` rows). The stats, the
check's rule and the Diktat coach notes are core code over `HoerenRoundFacts`, which both the
SwiftData model and the record adopt. Worum geht's? came with stories (8.1), and the Deutschkurs
source with courses (8.4). Still missing: the dictionary behind saving any missed word.

Checked: iOS's Notebook theme still draws its ruling, margin and hand-drawn titles after the move
(simulator, `ios-kritzel-after-move`); Android's Wortschatz sheet on the Pixel in dark mode
(`px-wortschatz-info`); the rules sheet's gender colours in dark mode (`emu-rules-dark`).

Counts after 2.2 (`v2/shared-views-ranked.md`): 7 iOS view files compiled into Android; of the
154 others without SwiftData or Apple-only imports, 13 score 0 and 17 score 1. `AppTheme` and
`ThemedBackground` no longer block any file; the top blockers are now `MLXModelManager` (20),
`MLXGenerationService` (17) and the Kasus drill types (2.3 and phase 3), and `Grid` (24).

**Shims and the shared-views list (task 2.5).** The linked files are listed in
`DieKarteiAndroid/shared_views.txt`; `scripts/shared_views_sync.py --check` (in `check_android`)
keeps links and list in step, and `--prune` tries candidates against a real Android build. The
shim file now has a `Grid`/`GridRow` that lays columns out as iOS does (measured, widest cell,
stretchy cells share the rest), and SwiftUI-named no-ops for symbol effects, content transitions,
hints, `accessibilityElement`, text selection and a few more; iOS files keep SwiftUI's calls.
Die vier Fälle shows iOS's case-endings table, all three lenses; checked on the emulator and the
Pixel in dark mode (`emu-faelle-table`, `px-faelle-table`, `px-reflexiv-grid`,
`emu-reflexiv-grid`). Two corrections to earlier counts: `sensoryFeedback` and `ViewThatFits`
work in SkipFuseUI, and "24 files use Grid" was 8 (the ranker matched `LazyVGrid(`).
Counts after 2.5: 42 files linked (38 view files under Features, from 11); of the 127 others
without SwiftData or Apple-only imports, 3 score 0 and 11 score 1, and none of those 14 builds
yet: the reasons are in the task notes and at the end of `shared_views.txt`. The rest wait on
SwiftData (store protocols), the MLX model descriptors, `ConversationEngine` and the Kasus drill
types.

**Endings reference and Die Tabelle (task 5.5).** The Endungstabelle, the Endungs-Werkstatt and
Die Tabelle's setup are iOS's own screens on Android now, with the flat blocks where iOS has 3D.
SkipUI's `DragGesture` is enough for Die Tabelle's drag-and-drop once the Grid stand-in's measuring
copies stop posing as drop targets; checked on the emulator (a full round by drag) and looked at on
the Pixel (`emu-tabelle-drag`, `emu-tabelle-summary`, `px-endings-cell-dark`, `px-werkstatt-dark`).

**3D stills (task 5.7).** Android shows iOS's 173 scene stills wherever the shared screens show a
scene (Kasus drill, cards, rules sheet, verb cards and review, lessons, Merkhilfen), drawn as
iOS's Reduce Motion path, with iOS's Pictures option. The scene lookup is in the core now. Live
3D is still 9.x. The stills add 18.4 MB to the APK.

Home after 3.1: the Today planner and `ModelReadiness` are in the core, and the Up Next card,
the category tiles and the tutor card are iOS's own view files, so Home's wording and picks
follow iOS. Android's part is the data each app reads (its stores in place of `@Query`) and
which screens it opens (`home-foryou`, `home-all`, `home-tutor-card`, `px-home-foryou` in
`android-parity/shared-views/`).

Settings after 3.2: the pane list is in the core and the row, header, download badge, What's New
and Feedback are iOS's view files, so a new iOS pane shows up on Android as a footer entry until
Android gives it a screen (`settings-root`, `settings-level`, `settings-whatsnew`,
`settings-feedback`, `settings-download-badge`, `px-settings-root` in `android-parity/shared-views/`).

Library after 3.3: the deck row, the ⓘ stats list, the chat row and the filter pills are iOS's
view files, drawn from facts in the core that each app builds from its own store, so the rows'
wording ("Last: 12/17 — 70% — 1m 42s") is the same on both (`library-decks`, `library-deck-stats`,
`library-chats`, `library-phrases`, `px-library-empty` in `android-parity/shared-views/`).

Cards after 3.5: how a session runs (dealing per style, pick then Next, the re-queue, the "N / M"
counter, Review Missed, Try Again, the paused-session snapshot) is the core's `DeckSession`, and
iOS's player calls the same rules (`AnkiSessionRules`, `LeitnerRules`). The player itself stays an
Android view (`CardPlayerView`): iOS's `CardDeckView` is SwiftData, pictures and the tutor all
through, so its layout is mirrored rather than linked; only the start screen's options are iOS's
file (`FlashcardPreviewOptionsView`). Shots: `cards-*` in `android-parity/shared-views/`.

Gespräch after 3.6: the chat still runs on the shared `ConversationSession`; the screen is
Android's, laid out as iOS's `ConversationView` (title and time, the ••• menu, the flag with its
confirm, the reply icons, the correction card, the umlaut row). Interview takes a pasted posting:
its fields and the posting budget come from the core (`setInterview`, `JobContextBudget`), and the
posting sheet is iOS's file. The link clipper, the résumé and the warm-up overlay are iOS-only for
now (`gespraech-*` in `android-parity/shared-views/`).

Onboarding and placement after 4.1–4.2: the check's engine and what a result does to the level
are in the core (`PlacementService.adopt` / `declare`); the wizard, the check's stages, the
retake sheet, Your Level and the answer review are iOS's files, on two small protocols
(`OnboardingHost.swift`: the learner's settings, the tutor runtime). What differs per platform
sits in `+Platform` files: die Figur and the level climb (RealityKit), the Bauplan card (no
Lernpyramide on Android yet), the tutor's pitch, and copy that names stories or the pyramid
(`PlacementCopy`). Android decides "new user" itself (`Onboarding.swift`): no flag yet *and* no
sign of earlier use, so phones that had the app before the wizard never see it
(`onboarding-*`, `placement-*` in `android-parity/shared-views/`).

The Kasus split (task 5.1): the Kasus engine is in the core (146 → 197 files), as moves out of
`KasusService.swift` and the drill module (`KasusTypes`, `KasusService+Rules`, `KasusPath`,
`KasusDrillGrading`, `KasusRoundFacts`). The drill *types* no longer block any view file
(`GrammarDrillSession` 13, `KasusDrillKind` 11, `KasusDrillRound` and `KasusSeededRandom` 10,
`KasusGradedAnswer` 9, `KasusItemResult` 7 before). Counts after 5.1: 63 view files linked (one
new, `KasusConfusionCard`); of the 118 others without SwiftData or Apple-only imports, 7 score 0
and 14 score 1 (6 and 11 before). The Kasus views are now blocked by view code: a custom `Layout`
in `KasusFeedback.swift` and `KasusSentences.swift` (the chips, the option grid, the sentence
flow), which SkipUI lacks, then the SwiftUI half of the drill module and the shell. The one
behaviour difference: Android has no Wiktionary database yet, so its Kasus lexicon uses the
Goethe lists and suffix rules; the bundled stories validate and grade the same.

The Kasus path's first slice (task 5.2): with a general `Layout` and `Canvas` in the shims, the
drill shell, every drill module, the lesson, Verstehen and the explainers link (92 view files
now). Rounds are `KasusRoundRecord`s written as iOS writes `KasusRound` (a golden sample checks
it) and read through `KasusRoundFacts`, so the dots and „Weiter“ are iOS's rules. The hub and
unit screens are still Android's own, laid out as iOS's: those iOS files read SwiftData and
launch through iOS's router. Found on the way: the shell's summary comes up before its
`record()` can run, on iOS too by the code (see the task's notes).

The rest of the Kasus path (task 5.2): stories play on iOS's player, Verlauf, the round detail and
Fortschritt are iOS's views over Android's rounds, and Kasus rounds move the coach. The pattern
that made the SwiftData-bound history shareable: what a round *means* went onto `KasusRoundFacts`
(title, detail, coach moves), the rows and sections into shared files typed on that protocol, and
each app keeps a thin screen that queries its own store. The iOS drill shell bug was real (rounds
on the shell were never saved on iOS) and is fixed on both apps.

The Wortschatz hub (task 5.3): `WortschatzService` is in the core, reading cards through a
`WortschatzCard` protocol, so its counts, buckets and badges are one code on both apps. Rather
than link the SwiftData-bound hub, its sections moved into a shared file
(`WortschatzHubSections.swift`) and the browse list into another; each app's hub and browse view
is now only the store reads and the launchers (96 files linked). That pattern (a thin
per-app owner around shared sections) should fit the other SwiftData hubs too.

Präpositionen (task 5.4) took the same route: iOS's hub sections in a shared file, the card
decks and the verb review linked, the review reading its box through a small protocol
(`VerbReviewBox`) each app fills from its store. The drill's per-word history is a pair of records
folded by shared rules, so tricky ones, „missed ×N“ and personal bests now work on Android too.

Der · Die · Das and Card Matching (task 5.6) followed the same pattern: the setup and picker
sections are shared files, the matching board is iOS's own view, and both games' per-word history
is records folded by shared rules. `MatchingSession` became Foundation-only by giving the deck id a
per-platform type and storing a tile's tint as a case name rather than a `Color`.

If that works, set the rule for every screen still to port: share the iOS file and move its
data onto the store first; write an Android-only view only where an Apple framework forces it.

**Costs and risks:**
- iOS screens change shape (view models over store protocols), which is real refactoring on the
  shipping app. It has to land on main in small, behaviour-neutral steps, with the iOS tests
  passing.
- Skip's SwiftUI coverage is the unknown. The score only catches the APIs in the list above.
  Layout and animation details may still differ in Compose, so every shared screen needs a check
  on the phone.
- Build times on Android go up as more of the app compiles through Skip.

## For the next thread

- **The work is split into phased tasks in [`ANDROID_PARITY_TASKS.md`](ANDROID_PARITY_TASKS.md)**
  (how to work a task, the gates, a progress table to tick). Start there.

- Worktree `~/ws/die-kartei-android`, branch `android-port`. Merge main first (3 Schreibblatt
  commits). Kyle's own docs-site work is staged in the same index: commit with
  `git add <paths> && git commit --only <paths>`.
- Skill `swift-android-skip` has the build, store and Skip rules.
- Real phone: Pixel 9a (serial 64141JEBF06808) over USB. `~/bin/hermes-android unlock` / `done`.
  Raise the screen timeout during a session (`settings put system screen_off_timeout 600000`,
  back to 30000 after), or downloads die. Drive it with
  `python3 docs/android-parity/tools/device/px.py 'tap TEXT ; ui ; shot NAME ; fatal'`
  (`PX_SERIAL` picks the device; type ASCII only, umlauts drop the whole string). The E2B tutor is
  already downloaded on the phone.
- Things only a person can check: `android-parity/manual-tests.md`.
- Suggested order: bugs 1–9 above → accessibility rule → icon items 2–4 (licences, guard, two
  new names) → the one-set-of-screens first test → if it
  works, the four unlocking splits, and share iOS files instead of polishing Android copies on the
  cheap UI list → onboarding/placement → Kasus split → Home For You → the rest of the top gaps.

## Still to verify

- ~~The placement services compile for Android unchanged.~~ Nearly: the file path and a DEBUG
  block had to move (4.1).
- Spoken Gespräch on the Pixel (today's run was typed). (GPU speed on the Pixel: measured in
  task 0.5, see `platform-capabilities.md` § GPU: the CPU stays.)
- Which of the 159 candidate views compile under Skip (the score is static; only a build tells).
- Whether SkipUI supports the drag-and-drop Die Tabelle needs; whether skip-web works under Fuse.
- Everything v1 still lists: SceneView's Compose version against SkipUI, 3D frame rate on a
  low-end phone, Jetpack Ink from Skip, Supertonic on a real phone.
