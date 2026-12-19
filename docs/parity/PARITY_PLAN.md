# Die Kartei: platform parity plan (iOS · iPad · Mac ↔ Android)

Kyle's rule (2026-12-19, nav-redesign board Q23–Q27): **no platform-only features.** iOS/iPad/Mac and
Android get the same features and the same UX; where the two differ, the better flow goes to both. Only
theme details may differ per platform (Q28).

Read-only audit of branch `nav-redesign` @ 59f20494 (worktree `~/ws/die-kartei-nav-redesign`), plus the
`on-device-ai` branch for its four features. Sources: `docs/NAVIGATION.md` (Kyle's answers, "Android: not
ported"), `docs/ANDROID_PARITY_TASKS.md` (tasks 0.1–8.5 done, phase 9 open), `docs/ANDROID_PARITY_AUDIT_V2.md`,
`docs/android-parity/` (platform-capabilities, stylus, questions, settings), the docs site's feature pages
(`docs-site/content/docs/**`, one `##` = one feature: the inventory backbone), `FeatureCatalog.swift`
(core) vs `DieKarteiAndroid/…/RoomsNavigation.swift` (`AndroidCatalog`), and the code cited per row. No
builds were run. Skip/Android evidence is from the `swift-android-skip` skill and its references
(`apple-framework-equivalents.md`, `parity-audit.md`); claims not covered there are marked *spike*.

Effort as in ANDROID_PARITY_TASKS: **S** ≈ a day or two, **M** ≈ a few days to two weeks, **L** ≈ three
weeks or more.

## Counts

98 user-facing features and settings (shell, every docs-site feature section, settings, platform
features, Android extras). Platform chrome that follows each OS's conventions is listed separately and
not counted (see the end of §1).

| Class | Count | Meaning |
| --- | --- | --- |
| **same** | 41 | same feature and flow on both (the engine may differ: MLX vs llama.cpp) |
| **iOS-only** | 31 | on iOS/iPad/Mac, missing on Android (5 of them Mac- or iPhone/iPad-only within Apple too) |
| **Android-only** | 5 | on Android, missing on iOS/Mac (Satz prüfen, Wortsuche, System/Light/Dark, slow voice sample, per-level reset) |
| **different UX** | 21 | on both, but the flow, steps or states differ (incl. Perfekt-Verben, Stammtisch, Weiter, the Android-only "Your report" row) |

Of the 31 iOS-only rows, 17 wait on four platform modules (text intake, ink, pictures, sync); 8 are
screens over logic the core already (mostly) has (Deck erstellen, Förderplan, Erste Schritte, around a
session, Behandelt rows, Mit dem Coach teilen, Malen nach Zahlen, Schnellskizze); 6 need a decision or a
module of their own (sidebar, themes/fonts, dictionary, Apple Intelligence, keyboard, Schreibhilfe).

Branch drift is not the cause: the gap is Android screens that are separate, smaller versions, plus
Apple-only frameworks (skill: "Swift for Android covers Swift + Foundation, not SwiftData, Apple-only
frameworks or the parts of SwiftUI Skip doesn't map").

---

## 1. Inventory

Columns: **Class** · today on each side · **target** (one shared behaviour; ◀ = iOS's is better, ▶ =
Android's is better, ◆ = new shape for both) · how it's shared (core = `DieKarteiCore/core_files.txt`, view
= `DieKarteiAndroid/shared_views.txt`) · what Skip/Android blocks · effort · phase. "—" = nothing to do.

### Shell and settings

| # | Feature | Class | Today | Target | Share | Blocker (evidence) | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 1 | Tabs Heute · Üben · Grammatik · Meins · Settings, label language | same | Android titles one line (Material), 11 sp tab labels | — (theme detail, Q21/Q22) | core `NavTab`, `LabelLanguage` | — | — | — |
| 2 | Heute ▸ Dein Plan | different | Android hides ~10 row kinds it can't open (own decks due, resume paused deck, drill deck, generate deck, verb review, easy round, class words, worksheet redo, before/after class, Förderplan) | ◀ every row opens on both; each row turns on as its feature lands | `TodayPlanner`/`HeutePlan` core already; only Android launchers | the missing features | M | P2 (resume row P1) |
| 3 | Üben search | same | `.searchable` vs a field on the page | — (platform idiom) | core `FeatureSearch` | — | — | — |
| 4 | Rooms (Starten → Weiter → Deine → Mehr) | different | Wortschatz has no Weiter on Android | ◀ see #22 | — | — | S | P1 |
| 5 | Meins kinds, pins, "+" | different | Android: no Texte & Scans, Bildermappe; "+" lacks Deck, Text/Link, Photo. Pins device-only on both | ◀ all kinds and "+" choices; pins synced on both (Kyle Q5) as a record | core `MeinsKind`, `MeinsPins`; new `MeinsPinsRecord` | text intake, pictures, decks (#28–30) | S + deps | P2 |
| 6 | iPad/Mac sidebar tree (rooms, Ziele, Meins kinds) | iOS-only | Android tablets: plain bottom bar | decision D8 | — | SkipUI flattens `TabSection`; sidebar trees iOS-only (skill, die-kartei-ios) | L | P3 |
| 7 | Bottom accessory (deck-pictures pill), generating badge | iOS-only | — | ◀ comes with #28/#30; Android shows the pill as a row atop Meins | — | `tabViewBottomAccessory` unavailable in SkipUI (NAVIGATION.md) | S | P2 |
| 8 | Onboarding wizard, placement check | same | — | — | views shared | — | — | — |
| 9 | What's New, feedback, help docs | same | — | — | views shared | — | — | — |
| 10 | Themes Soft · Notebook · Bauhaus | iOS-only | Android: Klar only | ◀ all four on both, fonts may differ (Q28) | `AppTheme` tokens shared (2.2) | open-licence stand-ins for Noteworthy, Marker Felt, Futura (phase 9) | M | P2 |
| 11 | System / Light / Dark picker | Android-only | iOS follows the system | ▶ picker on iOS/Mac too (same key) | `.preferredColorScheme` both | — | S | P1 |
| 12 | Reminders | same | — | — | view shared | — | — | — |
| 13 | Voice | different | Android: in-app Google voice list, download, slow sample; iOS: AVSpeech list, download in system Settings (guide) | ◆ same screen shape; slow sample on iOS (#97); Supertonic 3 on both later | `SystemVoices` per platform | Apple has no in-app system-voice download (skill § Voices) | S / L | P3 |
| 14 | Model & Downloads, memory check | same | engines differ (MLX/GGUF); Android engine stats debug-only | — | `TutorAdvice` core, sheet shared | — | — | — |
| 15 | Sync between devices | iOS-only | iCloud on iOS; Android Auto Backup only | ◆ Drive transport (sync plan step 3); cross-platform per D6 | `SyncMerge` core, records shared | Google Cloud project + OAuth; no push (platform-capabilities) | L | P2 |
| 16 | Gamification / Weniger davon | same | — | — | view shared | — | — | — |
| 17 | Sources & Credits | same | — | — | — | — | — | — |
| 18 | About: Rate (iOS) / Version row (Android) | different | each has one | ◆ both: Version row + Rate link to their store (Play once listed) | — | no Play listing | S | P3 |

### Wortschatz and Karten

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 19 | Goethe Wortschatz hub (scope, Karteikasten, paused session) | different | iOS offers an old paused session after Start picked new cards; Android only when the cards match (android-parity Q8) | ▶ Android's rule on both | rule into core (`DeckSession.swift` is core) | — | S | P1 |
| 20 | Card player (Default, Anki, Leitner, counter, pause, summary) | same | — | — | core `DeckSession` | — | — | — |
| 21 | Phrase cards, deck start, typed write face | same | — | — | core + views | — | — | — |
| 22 | **Paused decks + Weiter in Wortschatz** | different | iOS: `SavedDeck.pausedAt` → Weiter. Android pauses decks too (`PausedSessions`, UserDefaults `cards.paused.<deck>`) but keeps no time and can't list them, so no Weiter | ◀ **§2.5** | `PausedDeckSessionRecord` (local-only) + core rule | — | S–M | **P1** |
| 23 | Your decks list | different | Android: Import button in the list, no Course swipe, no Mix decks | ◀ iOS swipes + Mix decks; import in Meins "+" on both | core `LibraryRowFacts` | — | S | P3 |
| 24 | Write face with the Pencil (iPad) | iOS-only | — | ◆ D3 | ink in core-neutral strokes | PencilKit → Jetpack Ink, *designed* (skill table) | L* | P2 |
| 25 | Liste: a list to write down (iPad) | iOS-only | — | ◆ D3 | — | ink | L* | P2 |
| 26 | Schreib es after a miss (iPad) | iOS-only | — | ◆ D3 | — | ink | L* | P2 |
| 27 | Perfekt-Verben | different | iOS: verb list, filter, search, guide, flashcards (`PastTenseLevelView`). Android: 12-verb haben/sein drill (`PerfektView`) | ◆ **§2.3** | core drill + deck protocol, view shared | — | M | **P1** |
| 28 | Deck erstellen (from a topic, tutor) | iOS-only | — | ◀ on Android | move the generation flow (`FlashcardTopicService`, `GenerationCoordinator`) into core behind `TutorGenerating` | — | M | P2 |
| 29 | Aus einem Dokument (vocab sheet/PDF → cards) | iOS-only | — | ◀ on Android | `DocumentDeckService` parser → core | text intake module; `.fileImporter` is a stub, use an `OpenDocument` launcher (skill: Files in Fuse) | L* | P2 |
| 30 | Card pictures (on device, Mac, OpenRouter), Bildermappe | iOS-only | — | ◆ D7 | prompts core (`CardIllustrationPrompts`) | Keystore for the key, no Core ML (phase 9 pictures) | L | P2 |
| 31 | Batch queue | different | Android: stories only, add order | ◀ decks + pictures + planner; move the run loop to core | `BatchQueueService` loop → core | needs #28/#30 | M | P2 |
| 32 | Phrasen, Karten-Paare | same | — | — | views shared | — | — | — |

\* L shared: one ink module (`KarteiInk`) unlocks #24–26, #43, #57, #61–62.

### Lesen and Hören

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 33 | Geschichten (write, read, quiz, read-aloud, Hören mode, queue, progress) | same | Android: no pictures (#35) | — | core `StoryWriter`, views shared | — | — | — |
| 34 | Words and phrases in a text | different | iOS selects a phrase or double-taps (`SelectableGermanText`, UIKit); Android double-taps one word (`TappableGermanText`) | ◀ phrase selection on both | one shared tappable text with a range | `SelectableGermanText` is UIKit | M | P3 |
| 35 | Story pictures and layouts | iOS-only | — | ◀ with #30 | — | pictures | M | P3 |
| 36 | Text oder Link (papers, link clipper) | iOS-only | — | ◀ | `PaperStudyService` steps → core | text intake + a WebView module (v2 foundations) | L* | P2 |
| 37 | Foto scannen | iOS-only (no camera on Mac) | — | ◀ | OCR layout (`OCRTableLayout`) → core | ML Kit Text Recognition v2 (*designed*); camera via `ACTION_IMAGE_CAPTURE` needs no permission | L* | P2 |
| 38 | Lesefortschritt | same | — | — | view shared | — | — | — |
| 39 | Zahlen-Diktat, Diktat (decks, Deutschkurs) | same | — | — | views shared | — | — | — |
| 40 | Worum geht's?, Hör-Check, Statistik | same | — | — | views shared | — | — | — |
| 41 | Lieder + translate | same | — | — | core `SongLineTranslator` | — | — | — |
| 42 | Hören hub (exercise rows, Zuletzt) | same | — | — | records shared | — | — | — |
| 43 | Diktat als Tabelle (iPad, Pencil) | iOS-only | — | ◆ D3 | `DiktatTable` rules core | ink | L* | P2 |

\* text intake module (OCR, PDF text with positions, URLs) unlocks #29, #36–37, #81, #83–84, #88.

### Sprechen and Schreiben

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 44 | Gespräch setup and chat | different | iOS setup has a per-chat model picker (MLX tutors + Apple Intelligence); Android chats on the one tutor from Settings | ◆ follows D4: tutor-only → Android's (one tutor, named, link to Model & Downloads) | `ConversationSetupSections` shared | — | S | P2 |
| 45 | **Stammtisch** | different | iOS: Gespräche list pushes, setup sheet rises 0.45 s later with Stammtisch on. Android: the setup page itself, Stammtisch on | ▶ **§2.4** | `ConversationSetupChoices` core | — | S | **P1** |
| 46 | Report + deck from the chat | different | Android-only "Your report" row on a reopened chat | ▶ row on iOS too | `ConversationSummaryView` shared | — | S | P1 |
| 47 | Coach's Notes / Satz verbessern, Interview, chat stats | same | — | — | shared | — | — | — |
| 48 | **Satz prüfen** | Android-only | Android `SatzPruefenView` (typed, one sentence) | ◆ **§2.1** | core `SentenceCheck`, view shared | — | S–M | **P1** |
| 49 | Phrasen (scenarios, listener phrases) | same | — | — | — | — | — | — |
| 50 | Tagebuch typed editor | different | iOS: UIKit editor, umlaut strip, DE/EN switch, starter at the cursor; Android: plain field, starters appended | ◀ umlaut strip on both; cursor insert where SkipUI allows | shared strip view | SkipUI's field has no cursor position (task 8.2) | S | P3 |
| 51 | Aufsatz, Prüfen | same | — | — | core `WritingTutor` | — | — | — |
| 52 | Schreibblatt phone flow (pick, setup, PDF, Fertig, cards, Abruf) | same | — | — | views shared | — | — | — |
| 53 | Schreibblatt extras: Endlos/Einzeln formats, hub deck chips, "Weiter: Teil n" in the player | different | iOS has them | ◀ | shared views exist | — | S | P3 |
| 54 | Mit dem Coach teilen | iOS-only | — | ◀ | plan builder off `JournalEntry` → facts | — | S–M | P3 |
| 55 | Nachschlagen (dictionary lookups) | iOS-only | — | ◀ | lookup code core | Wiktionary DB, D9 | M | P3 |
| 56 | Schreiben hub (Heute schreiben, timeline by month, Zuletzt) | same | — | — | core | — | — | — |
| 57 | Journal by hand (iPad) + "Lies ich das richtig?" | iOS-only | — | ◆ D3 | — | ink + ML Kit Digital Ink `de` (*designed*) | L* | P2 |
| 58 | Zeichnen ▸ Schnellskizze (iPhone + iPad) | iOS-only (not Mac) | — | ◆ D3 (finger on phones, like iPhone) | prompts/rounds core | SkipUI `Canvas` commented out → Compose canvas via ComposeView (skill § 2D drawing) | M | P3 |
| 59 | Zeichnen ▸ Atelier | iOS-only (not Mac) | — | ◆ D3 | — | brushes: Jetpack Ink; halftone (Core Image) needs a rewrite | L | P3 |
| 60 | Zeichnen ▸ Malen nach Zahlen (tap only) | iOS-only (not Mac) | — | ◀ | `.pbn.json` model core | `Canvas` → `Path`/`Shape` rewrite | M | P3 |
| 61 | Schreibblatt on the iPad (ink, crib follows the pen, full screen) | iOS-only | — | ◆ D3 | `SchreibblattPenRow` rules core | ink | L* | P2 |
| 62 | Der Stift: Pencil dock and settings | iOS-only | — | ◆ D3 (same dock, stylus/finger) | `PencilBoard` state → core | ink | in L* | P2 |

### Spiele, Grammatik, Fortschritt

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 63 | Galgenmännchen | same | — | — | views + core shared | — | — | — |
| 64 | Der · Die · Das | same | — | — | shared | — | — | — |
| 65 | **Wortsuche** | Android-only | Android `WortsucheView`: Goethe level only, tap–tap, green found cells, no setup or summary. iOS: engine + tests, no screen | ◆ **§2.2** | core session, views shared | `LazyVGrid` in a List draws nothing (skill) | M | **P1** |
| 66 | Kasus units (Verstehen, Geschichte, Üben, Statistik) | same | — | — | shared | — | — | — |
| 67 | Nachschlagen (endings table, Werkstatt) | same | Android says "Bau das Wort", flat | — | shared | — | — | — |
| 68 | Präpositionen (Ort & Zeit, Verb + Präposition) | same | — | — | shared | — | — | — |
| 69 | Die Tabelle, Reflexiv, Englisch & Fälle, Lektion rows | same | — | — | shared | — | — | — |
| 70 | 3D scenes (Präpositionen 3D, verbs, Figur, Dein Weg climb, pyramid) | different | Android shows stills | ◀ GLB + SceneView | `Kartei3D` module; scene descriptions core | SceneView spike proven; Compose BOM bump, +6–11 MB (skill § 3D) | L | P3 |
| 71 | Level, XP, badges, celebrations | same | — | — | shared | — | — | — |
| 72 | Streak calendar, day sheet | same | — | — | shared | — | — | — |
| 73 | This Week, Monatsbericht | same | — | — | shared | — | — | — |
| 74 | Förderplan | iOS-only | model `Foerderplan` is core; no Android screen | ◀ | link `FoerderplanView` (split SwiftData into `+Platform`) | — | S–M | P2 |
| 75 | Placement review / check history | same | — | — | shared | — | — | — |

### Deutschkurs and Beruf

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 76 | Courses, entries, homework, teacher report | same | Android: Delete button on a handout page (iOS swipe) | — | core + views | — | — | — |
| 77 | Erste Schritte (intro, checklist) | iOS-only | — | ◀ | likely linkable | — | S | P3 |
| 78 | Around a session (Vor/Nach der Stunde, Sprechen vorbereiten, ask the teacher, class notes for the tutor) | iOS-only | — | ◀ | `ClassLoop` core | — | M | P3 |
| 79 | Kasus/Präpositionen rows under "Behandelt" | iOS-only | — | ◀ | — | — | S | P3 |
| 80 | Class decks (a course's own deck, "Add n to the course deck") | same | — | — | — | — | — | — |
| 81 | Handouts | different | Android: pasted text only; iOS PDF/photo + translation reader + lookups | ◀ | `HandoutTranslationService` → core | text intake | M | P3 |
| 82 | „Paste a list“ in the class editors | same | — | — | — | — | — | — |
| 83 | Übungen (worksheets: pages, answer in app, Pencil, check, redo) | iOS-only | — | ◀ + D3 | worksheet parser core (`WorksheetStrayNouns` already) | text intake + ink | L | P3 |
| 84 | Study a job ad | different | Android: paste only; iOS link clipper, PDF, live page (not on Mac) | ◀ | — | text intake + WebView | M | P3 |
| 85 | Collect | different | Android: words only (no phrase selection, no compound split) | ◀ | with #34 | — | S | P3 |
| 86 | Häufige Wörter | same | — | — | core JobVocab | — | — | — |
| 87 | Interview from a posting / résumé | same | — | — | shared | — | — | — |
| 88 | Lebenslauf | different | Android: paste only | ◀ PDF/photo too | — | text intake | S | P3 |

### AI and platform features

| # | Feature | Class | Today | Target | Share | Blocker | Eff | Ph |
|---|---|---|---|---|---|---|---|---|
| 89 | German tutor (Gemma E2B/E4B etc.) | same | MLX on Apple, llama.cpp GGUF on Android, same models | — | `TutorGenerating` core | — | — | — |
| 90 | Apple Intelligence as the no-download stand-in (songs fallback, chats without a tutor, keyboard, Schreibhilfe) | iOS-only | — | D4 | — | no FoundationModels on Android; Gemini Nano via ML Kit GenAI is *spike* (not in the skill) | — | P2 |
| 91 | German keyboard (iPhone, iPad) | iOS-only | — | D5 | — | an `InputMethodService` is its own project (platform-capabilities) | L | P3 |
| 92 | Schreibhilfe (Mac Services menu + window) | iOS-only (Mac) | — | D5: Android text-selection action | `MacWritingServices` prompts → core | *spike* `ACTION_PROCESS_TEXT` | M | P3 |
| 93 | Draw on my Mac (pictures through iCloud) | iOS-only | — | follows D6/D7 | — | cross-platform sync | — | P3 |
| 94 | Background work (downloads, long tutor jobs, notices) | same | — | — | `BackgroundWork` / BGTasks | — | — | — |
| 95 | `.kartei` open-with, import, export | same | — | — | core `DeckTransfer*` | — | — | — |
| 96 | on-device-ai features (Lautpaare, Nacherzählen, Scorer, Verstanden) | same | built for both on branch `on-device-ai` | keep the rule: every new feature ships on both | — | — | — | — |

### Android-only extras

| # | Feature | Class | Target | Eff | Ph |
|---|---|---|---|---|---|
| 97 | Slow voice sample ("Langsam") in Settings ▸ Voice | Android-only | ▶ on iOS/Mac | S | P1 |
| 98 | Per-level Reset in Settings ▸ Flashcards | Android-only | ▶ on iOS (iOS resets per deck only) | S | P1 |

(Satz prüfen #48, Wortsuche #65, System/Light/Dark #11 and the "Your report" row #46 are the other Android-only items, in their areas above.)

Not differences (neither platform has them): widgets, Siri/App Intents, Live Activities, Spotlight (none
imported on iOS); the fill-in crossword (`SpielKind.fillIn`, generator + judge in core, no screen on
either, though Spiele's subtitle promises „Kreuzworträtsel“: build it on both or drop the word, P3).

Platform chrome, not counted (each OS's own way, no parity needed): Mac menu bar, ⌘ shortcuts, Settings
window, activities in their own window, ⌘+/⌘− text size (Android: system font scale); `.searchable` vs a
page field; large-title subtitle vs one-line Material title; Material vs iOS button colours (Q28);
Developer screens; Rate on the App Store vs Play.

Within Apple (Kyle: "iOS + MacOS too"): the Mac lacks the camera scan, Zeichnen, Pencil pages, the
keyboard (the Schreibhilfe stands in) and job-ad PDF/live page; iPhone lacks the Pencil pages (it prints
or types instead). P1's two new screens go to the Mac too. Mac drawing is decision D10.

---

## 2. Kyle's five

### 2.1 Satz prüfen on iOS and Mac (Android-only today)

**Today (Android, `TutorViews.swift:263-323`):** a List with one text field, Prüfen, and the tutor's
correction pass (`ConversationPrompts.correctionSystemPrompt` / `correctionUserPrompt` /
`parseCorrection`, all core already). Result: the corrected sentence + note, or "Richtig! Nothing to
correct." Typed only, no history, no follow-up, model named in a footer.

**Design (both):**
- **Where:** Sprechen room, Starten list (not a main tile), as on Android; search finds it ("check a
  sentence", "grammar check"). It earns its Sprechen place by getting a **mic button**: say a sentence or
  type it. (Alternative rooms: D2.)
- **Flow:** field + 🎤 → Prüfen → result card: your sentence with the changed words marked (the chat's
  correction style), the corrected sentence, the English note, **Hear it** / **Langsam**, then
  **In Coach's Notes** (the slip becomes a Satz verbessern gap) and **Als Phrase speichern**. "Noch ein
  Satz" clears the field. Last 5 checks of the session listed under it (not stored).
- **No tutor on the device:** the shared model nudge with a link to Model & Downloads (same as other
  tutor features). Whether Apple Intelligence may stand in on iOS is D4.
- **Code:** `SentenceCheck` in the core (`Services/Tutor/SentenceCheck.swift`, Foundation): prompt +
  `TutorGenerating.complete` + parse + diff (`DiktatTypo`-style word marks already core). The view moves
  to the iOS tree as a shared view (`Features/Conversation/SatzPruefenView.swift`, linked through
  `shared_views.txt`), mic through the core's `SpeechInput` (iOS `SpeechRecognitionService`, Android
  `AndroidSpeechInput`), tutor status through `TutorStatus` (task 2.3), Coach's Notes through the existing
  `CoachMemory` host. The catalog entry moves from `AndroidCatalog.extras` into `FeatureCatalog`.
- **Skip:** none new (text field, buttons, shared mic already run on Android). Mac: Speech works there.
- **Effort:** S–M.

### 2.2 Wortsuche on iOS and Mac (Android-only today)

**Today:** iOS has `WordSearchGenerator` (core, tested), `WordSearchRound`, `SpielKind.wordSearch`
(title, blurb, 5 min, requirements) but no screen. Android's `WortsucheView` (`SpieleView.swift:69-185`):
Goethe level picker on the Spiele page, 10×10 grid, ≤8 words ≤9 letters, tap the first letter then the
last, English list → German when found, green found cells (against the app's no-green/red rule), no
setup, no summary, no decks.

**Design (both), shaped like Galgenmännchen:**
- **Where:** Spiele room, main tile (catalog entry moves to `FeatureCatalog`); Üben ▸ Spiele tile; Heute's
  rotating Spiele slot can pick it.
- **Setup:** the shared `GameSetupView` sources (Goethe lists, your decks, Deutschkurs) + grid size
  (Klein 8 / Mittel 10 / Groß 12–14 on iPad and Mac), clue side (English or picture-free German
  article hint), the shortfall sheet when a deck is thin (`GameShortfallSheet`, shared).
- **Play:** drag across the letters (iOS/Mac pointer and Android touch) **and** tap first + last (keeps
  Android's way and makes it accessible); found words get the room's palette tints, not green; word list
  as chips (`FlowChips`, shared), each found word speaks on tap; Aufgeben shows the rest.
- **Summary:** `SpieleRoundResult` → `SpieleScoringService`-style logging (games time, words found /
  missed; missed words to Coach's Notes), the Ergebnis sheet like `HangmanSummaryView`.
- **Code:** `WordSearchSession` in the core (`Services/Spiele/WordSearchSession.swift`: the line between
  two cells, found set, run bookkeeping like `HangmanRun`) + tests; views in
  `german-ai-flashcards/Features/Spiele/WordSearch/` (`WordSearchSetupView`, `WordSearchPlayView`,
  `WordSearchSummaryView`) linked into Android; Android's `WortsucheView` and the Spiele-page level
  picker go.
- **Skip:** `LazyVGrid` inside a List draws nothing (skill) → grid as rows of HStacks (Android already
  does), chips via the shared Layout shim; `DragGesture` with `.global` coordinates works for drag
  (skill). Keep the grid out of anything with `.shadow` (SkipUI draws it twice).
- **Effort:** M.

### 2.3 Perfekt-Verben: one exercise on both

**Today:** iOS (`PerfektVerbsDoor` → `PastTenseLevelView`): level from the Wortschatz scope, filter (Alle,
sein, haben, trennbar, unregelmäßig), card count 10–50, card style (Default/Anki/Leitner), searchable verb
list with participle and tags, the sein/haben guide (`SeinHabenGuideView`, already a shared view), then a
flashcard deck (SwiftData `DeckStore.pastTenseSession`, SRS deck per topic). Android (`PerfektView`,
`GrammatikView.swift:288-354`): level segments, 12 random verbs, haben/sein buttons, then „er hat/ist
<Partizip>“ + a Tatoeba example, Weiter, a score, green/red buttons.

**Better UX:** iOS for the *list* (you see what you're learning, filters, guide, spaced repetition);
Android for *practice speed* (the haben/sein choice is the actual Perfekt decision, one tap per verb, no
flip-and-rate). They're complementary, so: **both drills on both, one screen** (D1).

**Design (both):** the Perfekt-Verben screen = iOS's page with an **Üben** section on top: a two-way
picker **Karten** · **Schnellrunde (haben/sein)**, count, and (Karten) style. The filter and search
narrow the verbs for either mode. Schnellrunde = Android's drill upgraded: the filter applies (e.g.
"sein only" or "unregelmäßig"), auxiliary pick → participle shown with the sentence, answer colours from
the shared drill palette (not green/red; android-parity Q4), auto-advance on right, summary with the
misses (their participle + rule from the guide), logged as a grammar round. Opens from Üben ▸ Wortschatz
and Grammatik ▸ Verben ▸ Mehr dazu (both already doors).

**Code:** `PastTenseFilter` + `PerfektDrill` (round, scoring, summary) into the core
(`Services/PastTense/PerfektDrill.swift`); `PastTenseLevelView` split into a shared
`PastTenseLevelContent` + iOS/Android `+Platform` for the deck start; the deck through a small
`PastTenseDeckStore` protocol (iOS `DeckStore`, Android `DeckLibrary`) with a deterministic deck id
(`SyncNameUUID.make("deck","perfekt-<level>", …)`) so both apps' Perfekt decks merge when sync arrives.
Android's `PerfektView` goes.

**Skip:** `.searchable` → page field on Android (as Üben); segmented picker above a List draws blank →
make it the first row (skill). **Effort:** M.

### 2.4 Stammtisch: Android's flow on both

**iOS today:** tap Stammtisch → the Gespräche list is pushed → `startsOnce` waits 0.45 s → the setup
sheet rises with Stammtisch on. Cancel leaves you on a chat list you didn't ask for (back again to reach
the room); Start closes the sheet and opens the chat full screen. **Android today:** tap → the setup page
with Stammtisch on; Back = cancel; Start turns the page into the chat; the report sheet's Done leaves.

**Pick: Android's.** One transition instead of two (no list flash, no delayed sheet), cancel is the
system Back on both (swipe / back button) instead of Cancel + Back, and the tile does what it says. What
iOS's list gave (reopen an earlier Stammtisch chat) is already in the Sprechen room's **Weiter** and
"Deine Gespräche", and the Gespräch tile keeps opening the list for browsing. iOS keeps its full-screen
chat after Start (presentation detail, not flow).

**Code (iOS):** `FeatureDestination` "stammtisch" → a pushed `ConversationSetupView(startsStammtisch:
true, embedded: true)` (no own NavigationStack/Cancel when embedded); extract `startNewChat(with:)` from
`ConversationListView` into a `ConversationLauncher` both use; on chat end pop back to the room. Same
for the Interview door later (P3) so all "start X" tiles behave alike. **Effort:** S.

### 2.5 Weiter in Wortschatz on Android: paused decks

**Finding:** NAVIGATION.md Q27 is stale. Android decks **do** pause: `PausedSessions`
(`CardPlayerView.swift:38-65`) saves `DeckSessionProgress` per deck in UserDefaults
(`cards.paused.<deck-uuid>`), and the deck start screen offers to continue. What's missing for Weiter: a
pause time, a way to list paused decks (UserDefaults keys can't be enumerated through `SharedDefaults`),
and cleanup when a deck is deleted. It also breaks the standing rule "never its own UserDefaults blob".

**Persistence change:** a local-only record, like `ResumeRecord` / `SchreibblattSheetRecord`:
- `PausedDeckSessionRecord: KarteiRecord, LocalOnlyRecord` in
  `DieKarteiCore/Sources/DieKarteiCore/Platform/PausedDeckSessionRecord+Android.swift`: kind
  `"PausedDeckSession"`, id = the deck id, parent = the deck (a deck delete takes it along), fields
  `pausedAt`, `progressJSON` (`DeckSessionProgress`). Local-only = no sync copy, no tombstone; iOS never
  syncs `pausedAt`/`pausedProgressData` either (`DeckRecords.swift:8`).
- `PausedSessions` keeps its API, backed by `RecordStore`; a one-time migration moves every
  `cards.paused.<id>` for decks in `DeckLibrary` (and the Wortschatz singleton) into records, then
  deletes the keys.
- The rule "newest paused deck that still fits its cards" goes to the core
  (`Models/DeckSession.swift` or a new `RoomResume.swift`), used by iOS `RoomView.load()` and Android
  `RoomView`; Android shows iOS's row („Paused · pick up where you stopped“ → the player with
  `autoResume`). Heute's "resume a paused deck" row then opens on Android too (#2).
- Same validity rule on both (#19): iOS stops offering a pause whose cards no longer match.
- Tests: core `DeckSessionTests` for the rule; `RecordStoreTests.localOnlyRecords` for the record; the
  migration on the emulator, then a restart.

**Effort:** S–M.

---

## 3. Phased plan

Every item: iOS gate (build + tests touched + `swift test --package-path DieKarteiCore`), Mac build,
`scripts/check_android.sh`, a real `skip android build` when a shared view changes, the emulator, then
Kyle's Pixel (look-only there). New exercises get `-<feature>.debugOpen` on iOS. Docs site/What's New
only after Kyle tries the build.

### P1: Kyle's five (~3–4 weeks, one branch `parity`, off `nav-redesign`)

| # | Item | Files | Eff |
|---|---|---|---|
| 1.1 | Satz prüfen on iOS/Mac (§2.1) | new core `german-ai-flashcards/Services/Tutor/SentenceCheck.swift` (+ `DieKarteiCore/core_files.txt`, test `DieKarteiCore/Tests/…/SentenceCheckTests.swift`); new shared `Features/Conversation/SatzPruefenView.swift` (+ `DieKarteiAndroid/shared_views.txt`); `Features/Navigation/FeatureCatalog.swift`, `FeatureDestination.swift`; Android `RoomsNavigation.swift` (drop the extra), `TutorViews.swift` (drop `SatzPruefenView`), `HomeView.swift` (classic row) | S–M |
| 1.2 | Wortsuche on iOS/Mac, Android upgraded (§2.2) | new core `Services/Spiele/WordSearchSession.swift` + test; new `Features/Spiele/WordSearch/{WordSearchSetupView,WordSearchPlayView,WordSearchSummaryView}.swift` (shared); `Models/Spiele/SpielKind.swift`, `Services/Spiele/GameSources.swift`, `FeatureCatalog.swift`, `FeatureDestination.swift`; `Services/Spiele/SpieleScoringService.swift`; Android `SpieleView.swift` (drop `WortsucheView`, level picker), `GameSetupViews.swift`, `RoomsNavigation.swift` | M |
| 1.3 | Perfekt-Verben, one screen with Karten + Schnellrunde (§2.3) | `Features/PastTense/PastTenseLevelView.swift` → shared `PastTenseLevelContent.swift` + `PastTenseLevelView+Platform.swift`; new core `Services/PastTense/PerfektDrill.swift` + test; `Services/DeckStore.swift` (`PastTenseDeckStore`); `FeatureDestination.swift` (`PerfektVerbsDoor`); Android `GrammatikView.swift` (drop `PerfektView`), `DeckLibrary.swift`, `RoomsNavigation.swift` | M |
| 1.4 | Stammtisch: setup page on iOS (§2.4) | `Features/Conversation/ConversationSetupView.swift` (`embedded`), `ConversationListView.swift` (extract), new `Features/Conversation/ConversationLauncher.swift`, `Features/Navigation/FeatureDestination.swift` | S |
| 1.5 | Paused decks on Android + Weiter (§2.5) + one pause rule (#19) | new `DieKarteiCore/Sources/DieKarteiCore/Platform/PausedDeckSessionRecord+Android.swift`; Android `CardPlayerView.swift` (`PausedSessions`), `RoomView.swift`, `WortschatzHubView.swift`, `HeuteView.swift` (resume row), `AppDatabase.swift` (migration); core rule in `Models/DeckSession.swift`; iOS `Features/Navigation/RoomView.swift`, `Features/Wortschatz/WortschatzHubView.swift`; tests core `DeckSessionTests`, `KarteiStoreTests` | S–M |
| 1.6 | The small Android-only bits to iOS: System/Light/Dark (#11), "Your report" row (#46), slow sample (#97), per-level reset (#98) | iOS `Features/Settings/ThemePickerView.swift` (Appearance; + `App/ContentView.swift` `.preferredColorScheme`), `Features/Conversation/ConversationView.swift`, `Features/Settings/VoiceSettingsView.swift`, `Features/Settings/CardSettingsView.swift` | S |
| 1.7 | Doc cleanup | `docs/NAVIGATION.md` (Q23–27 → this plan, Q27's stale note), `DieKarteiAndroid/README.md` (Wortsuche/Satz prüfen no longer Android-only), `docs/android-parity/questions.md` (Q4, Q8, Q17 resolved) | S |

### P2: biggest user-visible gaps (~3–4 months; each L is its own branch with a spike first)

| # | Item | Unlocks | Files | Eff |
|---|---|---|---|---|
| 2.1 | Deck erstellen on Android | #28, Heute "generate deck", Batch decks | move `FlashcardTopicService` / `GenerationCoordinator` flow → core behind `TutorGenerating`; Android `DeckViews.swift`, `RoomsNavigation.swift` (`notOnAndroid`, `addActions`) | M |
| 2.2 | Text intake module (ML Kit OCR, PDF text with positions, document picker, URLs) | #29, #36, #37, then #81, #84, #88, #83 | new transpiled module `DieKarteiAndroid/Sources/KarteiIntake/` (skip.yml deps), Main.kt `OpenDocument` launcher; core: `DocumentDeckService` parser, `OCRTableLayout`, `PDFTextExtractor` halves; Android screens for Dokument, Paper, Foto | L |
| 2.3 | Ink module `KarteiInk` (Jetpack Ink, finger + stylus) per D3 | #24–26, #43, #57, #61–62 (then #58–59, #83) | new module `DieKarteiAndroid/Sources/KarteiInk/`; neutral stroke format in core (`Features/Shared/Pencil/` state → core); `docs/android-parity/stylus.md` plan | L |
| 2.4 | Heute rows Android can't open | #2 | Android `HeuteView.swift`, `ActivityRouter.swift`; `TodaySection.opens` | M (as features land) |
| 2.5 | Förderplan on Android | #74 | `Features/Home/FoerderplanView.swift` → shared + `+Platform`; Android `FortschrittView.swift` | S–M |
| 2.6 | Themes on Android (Soft, Notebook, Bauhaus, OFL fonts) | #10 | `Models/AppTheme.swift` (shared), Android `SettingsView.swift`, `Palette.swift`, font assets in `Resources/` | M |
| 2.7 | Drive sync (step 3) + synced pins | #15, #5 | sync plan `docs-site/content/docs/android/sync.mdx`; new core `MeinsPinsRecord` + iOS codec + golden; Android sign-in module | L |
| 2.8 | Pictures per D7 (OpenRouter, Keystore, card pictures, Bildermappe, bottom pill) | #30, #7, then #35 | core `CardIllustrationPrompts`, `Services/Cloud/*` client halves; Android module for Keystore | L |
| 2.9 | Batch queue with decks and pictures | #31 | `BatchQueueService` loop → core; Android `StoryQueue.swift` → generic | M |
| 2.10 | Gespräch model choice per D4 | #44, #90 | `ConversationSetupView.swift`, `ConversationSetupSections.swift` | S |

### P3: the rest

| # | Item | Eff |
|---|---|---|
| 3.1 | Zeichnen on Android: Malen nach Zahlen (Path rewrite), Schnellskizze, Atelier (needs 2.3) (#58–60) | M + M + L |
| 3.2 | 3D: `Kartei3D` (GLB + SceneView) for Präpositionen 3D, verbs, Figur, Dein Weg (#70) | L |
| 3.3 | Deutschkurs: Erste Schritte, around a session, Behandelt rows, worksheets (needs 2.2 + 2.3) (#77–79, #83) | S + M + S + L |
| 3.4 | Beruf: link clipper/PDF/live page, Lebenslauf PDF/photo, Collect phrases (needs 2.2) (#84, #85, #88) | M |
| 3.5 | Schreiben: Nachschlagen (D9), Mit dem Coach teilen, umlaut strip; Schreibblatt extras (#50, #53–55) | M |
| 3.6 | Phrase selection in texts, shared (#34, #85) | M |
| 3.7 | Writing help outside the app per D5 (#91–92) | M (PROCESS_TEXT) / L (IME) |
| 3.8 | Android tablets per D8 (#6) | L |
| 3.9 | Mac per D10: drawing with mouse/trackpad, Continuity Camera scan | M each |
| 3.10 | Voices: same screen shape, Supertonic 3 on both (#13) | S / L |
| 3.11 | Decks list parity (#23), About rows (#18), fill-in crossword on both or drop the subtitle word | S each |

---

## 4. Decisions for Kyle (on the board `parity`)

Only real product choices; everything else above follows from "no platform-only features".
Board: https://questions.diekartei.app/b/parity (10 questions, ids D1–D10, recommendation first;
wireframes for D1 and D2 in `wire/`). Answers: `./sync.py --board parity pull-answers` in
`~/ws/kartei-questions`.

- **D1** Perfekt-Verben: one screen with both modes (recommended) / iOS's cards only / Android's drill only.
- **D2** Satz prüfen's room: Sprechen with a mic (recommended) / Schreiben, typed / fold into Aufsatz prüfen.
- **D3** Pencil-only features on Android: tablets get the ink pages with finger or stylus, phones the
  iPhone path (recommended) / phones too / only with a stylus.
- **D4** Apple Intelligence: tutor first everywhere, no stand-in on Android (recommended) / Gemini Nano on
  Android phones that have it / drop the stand-in on iOS too.
- **D5** The keyboard / Schreibhilfe on Android: a "Mit Die Kartei prüfen" action in Android's text menu
  (recommended) / a full Android keyboard / nothing.
- **D6** Sync: Android ↔ Android through Drive first, iPhone ↔ Android later (recommended) / cross-platform
  from the start / backup only.
- **D7** Pictures on Android: OpenRouter only (recommended) / also on the phone / none.
- **D8** Android tablets: bottom bar for now (recommended) / a side rail with the rooms like the iPad.
- **D9** Dictionary (42 MB Wiktionary) on Android: optional download (recommended) / in the app / leave out.
- **D10** Mac: no drawing on the Mac, as today (recommended) / Zeichnen and the Pencil pages with
  mouse or trackpad.
