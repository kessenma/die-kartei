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

## Top gaps by user impact

1. **Tutor download reliability + RAM check** (above). S–M.
2. **Onboarding and the placement check.** The engine is Foundation-only and its JSON ships;
   add the four Placement services to the core, route `PlacementService` through
   `SharedDefaults.store`, build the quiz and a 2–3 step wizard. S + M.
3. **Kasus path** (units, 19 drill types, stories, progress): the heart of grammar. One blocker
   left: move the value types out of `KasusService.swift` (from line 36). L.
4. **Home For You + gamification:** split `TodayPlanner` (imports SwiftUI) and make
   `ExperienceService` generic over `StudyDayCounts` (already in the core). That gives Up Next,
   the level card and the goal ring; then badges, celebrations, the streak calendar. M.
5. **Stories (Lesen),** which also carry Worum geht's? and read-aloud: StudyStory records and the
   `StoryStudyService` split. L.
6. **Wortschatz hub** (scope, Karteikasten, paused session): `WortschatzService` off the iOS card
   model. M.
7. **Conversation setup depth** (level, formality, focus, From Decks, Stammtisch) and **speech out**
   (voice picker, word/finish callbacks). S–M each; Stammtisch is S after that.
8. **Schreiben typed** (journal, essay, Prüfen): `JournalKind` split, a record, `WritingTutor` into
   the core. M.
9. **Schreibblatt on the phone** (pick, setup, PDF, Fertig, practise as cards): no AI, no ink. M.
10. **Diktat, Matching, Galgenmännchen setup**: data or engines already shared. S–M each.

Foundations still to build, in order: core splits (Kasus, Journal, Worksheet, Glossary/StudyStory,
QuickDraw) → records for the 8 remaining synced kinds plus a local-only store path → bridged
modules (notifications, PDF writing, text intake OCR/PDF/URL, `KarteiInk`, `Kartei3D`, WebView,
Keystore for OpenRouter) → theme tokens and open-licence fonts → Google Drive sync.

## The bigger lever: one set of screens

Porting screen by screen keeps two versions of every screen that drift apart. The alternative:
make the iOS screens themselves compile under Skip, so one fix lands on both apps.

- **Candidates:** 159 of the 342 iOS SwiftUI view files import nothing but SwiftUI / Foundation /
  Observation and touch no SwiftData (`android-parity/v2/candidate-shared-views.txt`; Grammar 44,
  Settings 18, Shared 15, Cards 15, Stories 9, Conversation 9, Home 7). UNVERIFIED upper bound:
  they may still use SwiftUI that Skip lacks (`Canvas`, `TimelineView`, `symbolEffect`) or app
  types outside the core.
- **What it takes:** the store protocols the database work added (`DeckStoring` and co.) become
  how iOS views read data too, in place of `@Query` in the view; Apple-only pieces sit behind small
  protocols (speech, 3D, ink) the way the tutor already does; and a `#if SKIP` shim for the few
  unsupported modifiers.
- **Suggested first test:** take the Settings shell or the der/die/das game (small, mostly
  value-typed) and compile the iOS file itself into the Android app. If that works, port the
  remaining Partial screens this way instead of polishing the Android copies.

## For the next thread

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
- Suggested order: bugs 1–9 above → accessibility rule → cheap UI list → the one-set-of-screens
  test → onboarding/placement → Kasus split → Home For You → the rest of the top gaps.

## Still to verify

- The placement services compile for Android unchanged.
- Spoken Gespräch on the Pixel (today's run was typed); GPU speed on the Pixel.
- Which of the 159 candidate views compile under Skip.
- Whether SkipUI supports the drag-and-drop Die Tabelle needs; whether skip-web works under Fuse.
- Everything v1 still lists: SceneView's Compose version against SkipUI, 3D frame rate on a
  low-end phone, Jetpack Ink from Skip, Supertonic on a real phone.
