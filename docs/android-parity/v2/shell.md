# Parity audit v2 — SHELL (Home, tab bar, Library, Settings, onboarding/placement, Fortschritt, Modelle, Mac)

Scope: android-port @ be49f95 (0 ahead / 3 behind origin/main; main's 3 are Schreibblatt, nothing in this area).
iOS paths are under `german-ai-flashcards/`; Android under `DieKarteiAndroid/Sources/` (abbrev. `A/`).
Docs pages: `index.mdx`, `start.mdx`, `modelle.mdx`, `einstellungen.mdx`, `features/fortschritt.mdx`, `mac.mdx`.
Read-only: source + iOS screenshots (`public/screens/*.jpg`); nothing built or run. Device observations are from the brief (Pixel 9a).

---

## Shell entries (no docs ## section of their own, but in scope)

### App shell › Tab bar
- Android: Partial
- iOS: floating custom NavBar, Home / Grammar / Library / Settings, filled icon + tinted pill on the selected tab, download pie on Settings, orange pulse on Home while generating.
- Differences:
  - Same 4 tabs, same SF names (filled when selected) — `A/DieKartei/ContentView.swift:31-44` vs `App/NavBar.swift:105-121`. Icons now come from the 463 symbolsets (v1 had Material stand-ins).
  - No download badge on Settings while a GGUF downloads (iOS `NavBar.swift:120-124`, `DownloadBadge`). SkipUI has `.badge(Text)` (`skip-ui …/AdditionalViewModifiers.swift:199`).
  - Re-tap does not pop to root (iOS `App/ContentView.swift:1006-1015` resetTokens; Android stacks have no `.id(token)`).
  - Activities are pushed `NavigationLink`s, not one `.fullScreenCover` via `ActivityRouter` (iOS `ContentView.swift:193`). SkipUI implements `fullScreenCover` (`Presentation.swift:1173`).
  - No Settings deep links (`App/SettingsRouter.swift`); Android tutor screens say "pick one in Settings ▸ Tutor Model" as text (`A/DieKartei/TutorViews.swift:125`).
  - No launch-sheet chain (What's New → onboarding, `ContentView.swift:1054-1093`), no `CelebrationOverlayHost` (`ContentView.swift:161`).
  - Android-only: `.preferredColorScheme` from System/Light/Dark (`A/DieKartei/ContentView.swift:45`); `.kartei` open-with → Library + import sheet (`:47-58`, iOS equivalent in `german_ai_flashcardsApp.swift`).
- Blocker: none
- Next step + effort: re-tap-to-root + Settings badge + SettingsRoute binding (S); ActivityRouter/fullScreenCover for drills (S–M).

### Home › For You / All Activities (structure)
- Android: Partial
- iOS: segmented "For You · All Activities" (`home.showAllActivities`, default For You). For You = tutor card, Fortschritt card, Your Streak calendar, This Week, Monatsbericht, Up Next hero (+ "Also good right now"). All Activities = 7 tiles in a 2-col grid + 6 wide cards (Job prep, Deutschkurs, Schreibblatt, Zeichnen, Schreiben, Hören) — `Features/Home/HomeHubView.swift:63-208`.
- Differences:
  - No mode picker; one `List`: "Today" section (one row) + "Activities" (Vocabulary, Grammar, Hören, Spiele) + "Tutor" (Gespräch, Satz prüfen) — `A/DieKartei/HomeView.swift:19-64`.
  - Rows, not tiles: `ActivityRow` 40 pt icon + title + caption (`HomeView.swift:82-104`) vs iOS `ActivityCategoryTile` grid (`HomeHubView.swift:122-145`).
  - Header "Today" + flame copies iOS `TodaySection` `.plan` style (`TodayView.swift:92-98`), which iOS Home no longer uses (Home uses `.hero` "Up Next", `HomeHubView.swift:87-91`).
  - Copy drift vs `ActivityCategory` (`Features/Home/ActivityCategoryView.swift:34-72`) and `HoerenTile` (`Features/Hoeren/HoerenTile.swift:12-19`):
    - Vocabulary: "Flashcards, Wortschatz" vs iOS "Flashcards, Wortschatz, matching".
    - Spiele: "Galgenmännchen · Wortsuche" vs iOS "Galgenmännchen · Wortsuche · Kreuzworträtsel".
    - Hören: subtitle "Zahlen-Diktat with the German voice" vs "Numbers heard once, dictation, and the gist of a story in your own words". Icon `ear.badge.waveform` (iOS uses that for **Phrasen**) vs iOS `headphones`; tint `.orange` vs ochre `0x9A6A0C/0xE8B44C` (`A/DieKartei/HomeView.swift:44-47`).
  - Vocabulary page: Android "Karteikarten" + "Wortschatz" (`HomeView.swift:107-121`) vs iOS Generate Flashcards, Flashcards from a Document, Wortschatz · Goethe, Card Matching (`ActivityCategoryView.swift:~196-216`).
  - Missing tiles: Reading, Speaking (Android has "Tutor ▸ Gespräch" instead), Phrasen (phrase library sits in Library/Conversation settings), Batch, and all 6 wide cards except Hören.
  - "Satz prüfen" is Android-only (no iOS screen of that name).
  - a11y: no `accessibilityHidden` on decorative icons (0 accessibility modifiers in `A/DieKartei`), so TalkBack reads "gamecontroller.fill", "ear.badge.waveform" (`HomeView.swift:90`). SkipUI implements `accessibilityHidden` (`Accessibility.swift:311`).
- Blocker: `ActivityCategory` is in a SwiftUI file (`tint: Color`) — core split to share titles/subtitles/symbols.
- Next step + effort: segmented picker + LazyVGrid of the categories Android has, copy from a shared `ActivityCategory` (S); For You content per entries below.

### Library tab
- Android: Partial
- iOS: segmented Decks / Chats / Reading / Phrases in the nav bar (`Features/Library/UnifiedLibraryView.swift:18-21,64-69`); Decks = "Mix decks" row + user decks with icon, card count, Examples/Verbs/Conjugations badges, "Last: 12/17 — 70% — 1m 42s", date, ⓘ stats; swipe Share/Course/Delete. Goethe/SRS plumbing decks hidden (`Models/DeckKind.swift:53-57`).
- Differences:
  - One scrolling list, no segment picker: Goethe A1/A2/B1 rows → "My decks" → Filter pills → "Saved conversations" → "Phrase library" link, footer "Reading comes later." (`A/DieKartei/LibraryView.swift:15-64`).
  - Shows the Goethe levels iOS hides, as "Goethe A1 · … / N von M gelernt · K fällig" (`LibraryView.swift:116-126`).
  - "1 gelernt" on A2 and B1 after one A1 card: expected, not a bug. One Wortschatz deck, one card per word (`A/DieKartei/StudyStore.swift:131-132`); the first A1 word in list order ("ab") is on all three lists (463 of 579 A1 words are also on A2, 386 on B1 — counted from the JSONs). Confusing next to iOS, which shows no per-level counts here.
  - User deck row: topic + "N cards · K due" + ⓘ (`A/DieKartei/DeckViews.swift:22-38`). iOS row has kind/model icon, content badges, last score line, date (`UnifiedLibraryView.swift:378-434`). Empty-state text differs ("No saved decks yet. Open a .kartei file…" vs iOS ContentUnavailableView "Generate vocabulary and it will be saved here automatically", `:102-105`).
  - Swipe: Share (leading) + Delete (trailing) present; Course missing. "Mix decks" missing. "Import deck" button in list (Android-only; iOS imports via open-in).
  - Chats: filter pills + swipe Delete/Report match iOS (`LibraryView.swift:27-57,80-114`).
  - Reading segment: Missing (Stories, Papers & Links, Photo Scans, Job Postings, Class Handouts, `UnifiedLibraryView.swift:246-269`).
- Blocker: Reading needs tutor + PDFKit/Vision replacements (other areas). Mix decks: `CardDeckView+Mix` (SwiftData) → core split.
- Next step + effort: segmented Decks/Chats/Phrases; move Goethe rows to Home ▸ Vocabulary ▸ Wortschatz; iOS deck-row layout (S). Mix decks (M).

---

## index.mdx

### index › (page Shot) Home on All Activities
- Android: Partial — see "Home › For You / All Activities" above.

### index › Erste Schritte · Start
- Android: Missing (link cards to start/modelle; both audited below).
- iOS: two cards, Getting started and The AI models.
- Blocker: none · Next step: see start.mdx / modelle.mdx.

### index › Funktionen · Features
- Android: Partial (link list). Rooms with something on Android: Karten, Grammatik, Hören, Spiele, Sprechen (Gespräch, phrases, Coach's Notes). None of Lesen, Schreiben & Zeichnen, Tastatur, Beruf, Deutschkurs, Fortschritt. Per-room detail is in the other areas' reports.
- iOS: 11 room cards.
- Blocker: per room · Next step: n/a here.

### index › Die App · The app
- Android: Partial (Settings exists; Sync is Missing apart from Auto Backup; Mac is n/a).
- iOS: cards for Einstellungen & Sync and Mac.

### index › Entwicklung · Building
- Android: n/a (docs links to /android/ and /roadmap/).

---

## start.mdx

### start › Willkommen · Welcome
- Android: Missing
- iOS: full-screen wizard step 1 of 3, "Your German teacher lives on this iPhone", three rows (Works right now / With the teacher download ~5.0 GB / Optional pictures), Close + Next (`Features/Onboarding/OnboardingWizardView.swift:93,110,126,144-215`). Shown once (`hasSeenOnboardingV2`), after a 10 s iCloud first-fetch wait (`App/ContentView.swift:1083-1093`).
- Blocker: none (pure SwiftUI copy).
- Next step + effort: Android wizard gated on its own `hasSeenOnboardingV2` key; reword the device noun and the picture row (no picture models on Android) (S).

### start › Dein Tutor · Your tutor
- Android: Missing
- iOS: step 2, tutor pitch with Download (~5.0 GB) / "Maybe later"; skipped when no tutor fits (`OnboardingWizardView.swift:250-290`); "Maybe later" points at Settings ▸ Model & Downloads.
- Blocker: `MLXModel.leadTutor(ramGB:)` lives in `Models/MLXModel+Descriptors.swift:225` (not in core); Android has no device-RAM read (no `ActivityManager.MemoryInfo` in `A/`).
- Next step + effort: move leadTutor/fittingTutor to core, add a RAM read in a transpiled helper, reuse `TutorStore.download` (S–M).

### start › Wo stehst du? · The placement check
- Android: Missing
- iOS: intro with "Start the check" / "I'm starting from zero" / "I already know my level" (`Features/Onboarding/PlacementQuizStages.swift:69-78`); ~3 min adaptive questions with progress bar, "Skip this one", "Answers on · off" (`:348,427`); offline from `placement_grammar.json`.
- Blocker: core split needed. `Services/PlacementService.swift`, `PlacementSession.swift`, `PlacementGrammarBank.swift`, `PlacementAttemptStore.swift` are Foundation-only but not in `DieKarteiCore/core_files.txt`. PlacementService reads/writes `UserDefaults.standard` (`:84-104`), which on Android is the package's own file; switch to `SharedDefaults.store`. Cross-compile UNVERIFIED.
- Next step + effort: add the 4 services to core, SharedDefaults fix (S); port `PlacementQuizStages`/`PlacementQuizView` UI (M).

### start › Einstufung · Your result
- Android: Missing
- iOS: result screen with level A1–B2, "Dein Bauplan · Your blueprint" card, per-level vocab rows, "Set my level myself" → "Which one sounds like you?" → "Set my level to …" (`PlacementQuizStages.swift:205,274,761`; `PlacementQuizView.swift:112`).
- Blocker: the blueprint needs the Lernpyramide (Missing); store `PlacementResult` anyway (in core).
- Next step + effort: comes with the placement UI (in the M above); skip the Bauplan card until a pyramid exists.

### start › Später · Later
- Android: Partial
- iOS: Settings ▸ Your Level, a push screen: CEFR A1–C1 list with English names and descriptions; "Nicht sicher? · Not sure" with "Your check said B1", "Take the check again" / "Take the three-minute check", "Use my check's estimate (X)"; dynamic footer (`Features/Settings/LevelSettingsView.swift:35-113`). "Your answers" review list (`Features/Progress/PlacementReviewView.swift`), swipe "Use this", "Send to the coach".
- Differences:
  - Inline `Picker("Your Level")` over GoetheLevel A1/A2/B1 only, no B2/C1, no descriptions, no "B1 · Intermediate" summary (`A/DieKartei/SettingsView.swift:28-37`).
  - Writes `level`, `hoerenLevel` and iOS's `german.level` (`:33-37`; first-launch carry-over in `A/DieKartei/DieKarteiApp.swift:20-25`). No `german.level.declared` / `setAt`.
  - No check, no "Your check said", no review list, no coach hand-off (`PlacementCoachExport` is SwiftData).
- Blocker: placement (above); coach export → `LearnerMemoryStore` exists on Android, so the hand-off is a port, not a blocker.
- Next step + effort: push screen with `LevelChoiceList` (CEFR, clamp to B1 for Goethe screens) (S); the review list after placement (M).

---

## modelle.mdx

### modelle › Was braucht was · What needs what
- Android: Partial
- iOS: table of what needs nothing / AI / tutor / pictures, plus the Home card "Kein Tutor geladen … Get the teacher" or "Du nutzt Apple Intelligence … See the teacher" (`Features/Shared/ModelUpgradeNudge.swift:113-127`) above For You and All Activities.
- Differences:
  - No tutor card on Android Home; with no model, Gespräch/Satz prüfen show only a text pointer: "none — pick one in Settings ▸ Tutor Model" / "No tutor model on this phone yet. Settings ▸ Tutor Model." (`A/DieKartei/TutorViews.swift:125,233`).
  - Apple Intelligence row is n/a on Android, so every "Apple Intelligence or tutor" feature needs the GGUF tutor.
- Blocker: none
- Next step + effort: orange "Kein Tutor geladen" card on Home when `TutorStore.available == nil`, linking to the model screen (S).

### modelle › Model & Downloads
- Android: Partial
- iOS: "This device — N GB RAM", Memory Saver, "Which model should I use?"; "Your German tutor" hero card (Recommended badge, "~5.0 GB · one-time download", Why this model?, Details); "Other sizes (3)" disclosure with RAM lines and "May struggle"/"Last used" tags; "Built in to iOS"; download row with spinner, bar, "Elapsed: 28s", "315.3 MB / 1.43 GB", Cancel; "Paused · X saved · tap to continue"; "Loaded & ready"; Storage + "Delete all downloaded models" (`Features/Settings/ModelSettingsView.swift:69,102-134,204-215,497-563,661-695,1113-1123`).
- Differences:
  - Titled "Tutor Model" under Learning (`A/DieKartei/SettingsView.swift:41-43`); iOS "Model & Downloads" in its own Model group (`SettingsPane.swift:41,60`).
  - Flat list of 4 GGUF tutors, each "x.x GB · N GB RAM or more · on this phone" (`TutorViews.swift:14-19,94-98`); no device RAM, no recommended/hero card, no Other-sizes fold, no fit warning.
  - Download: bar + "x.x of y.y GB" + "Stop"; then "Resume download" (`TutorViews.swift:63-87`). No Elapsed, no "Paused · saved" wording, no Settings-tab badge.
  - Download dies when the screen locks ("Could not resolve host"; manual Resume works): plain in-process `URLSession` task, no retry, no foreground service/WorkManager (`A/DieKartei/TutorStore.swift:70-89`, core `Tutor/GGUFDownloader.swift:38`). iOS doc promises it "carries on where it stopped".
  - "Engine" section (Load the model, thread count, tokens/s) is Android-only (`TutorViews.swift:21-38`); iOS loads on demand.
  - Per-row "Use"/"Delete" instead of iOS swipe-to-delete + Storage section.
- Blocker: none for UI; background download needs an Android bridge (foreground service or WorkManager).
- Next step + effort: auto-resume on network errors with backoff, plus keep the screen on while the model screen is open (S); RAM read + leadTutor hero + Other sizes fold (S–M); foreground-service download (M).

### modelle › Bilder · Pictures
- Android: Missing
- iOS: "Image generation" picker (On this iPhone / On your Mac / Cloud), BK-SDM Tiny / SD 2.1 download, cloud consent sheet, OpenRouter sign-in or "Paste a key instead" (`Features/Settings/ImageGenerationSection.swift`, `CloudPicturesRows.swift`).
- Blocker: Apple framework (Core ML / MLX image models); Keychain + iCloud Keychain for the key. The cloud route is HTTP and portable in principle (`Models/CloudImageModel.swift` is in core).
- Next step + effort: OpenRouter cloud pictures first (M); on-device pictures (L).

### modelle › Speicher · Memory
- Android: Missing
- iOS: Settings ▸ Speicher · Memory: "Jetzt" readings, live readout toggle, "Log when memory runs short", "Abstürze & Ereignisse" list with share and "Clear the log" (`Features/Settings/MemorySettingsView.swift`); row summary "N crashes" (`SettingsPane.swift:142-148`).
- Blocker: Apple framework (jetsam/MetricKit specifics). Android equivalents are `ApplicationExitInfo` (API 30+) and `Debug.getPss`, via a bridge.
- Next step + effort: exit-reason list + PSS readout via a transpiled helper (M). Worth it next to llama.cpp memory pressure.

---

## einstellungen.mdx

### einstellungen › (page Shot) Settings root
- Android: Partial
- iOS: big centred icon + "Settings" header (`SettingsHeader`, `Features/Settings/SettingsView.swift:25`); groups Account · App · Learning · Model · About (+Developer); each row has an icon and a grey trailing summary (Off / System / 10 min/day / B1 · Intermediate) (`SettingsPane.swift:28-160,200-221`); "Rate on the App Store" (`SettingsView.swift:43-50`).
- Differences:
  - Groups App · Learning · About only; rows are plain `Text`, no icons, no summaries (`A/DieKartei/SettingsView.swift:16-57`).
  - Appearance and Your Level are inline Pickers, not push rows (`:18-22,28-32`).
  - Learning order: Level, Flashcards, Tutor Model, Conversation (iOS: Level, Flashcards, Conversation, Stories; model in Model group).
  - Material top-bar title instead of `SettingsHeader`.
  - Android-only "Version" row (`:52-56`) and footer "Not on Android yet: iCloud Sync, Reminders and themes." (`:58-62`).
- Blocker: `SettingsPane` is SwiftUI + `MLXModelManager` summaries → core split for the titles/icons/groups metadata.
- Next step + effort: icons + summaries + Model group + header (S).

### einstellungen › Aussehen · Appearance
- Android: Partial (different control)
- iOS: 2×2 theme cards System / Soft / Notebook / Bauhaus, each "Hallo" in its own type with swatches and a tick; footer; "3D scenes" picker Automatic / Stills Only / Always 3D (`Features/Settings/ThemePickerView.swift`, `Models/AppTheme.swift`). No light/dark override.
- Differences: Android has an inline System/Light/Dark picker (key `appearance`, `A/DieKartei/SettingsView.swift:18-22`), no themes, no 3D-scenes picker (no 3D on Android yet).
- Blocker: `Models/AppTheme.swift` imports SwiftUI + UIKit → core split of theme tokens; custom fonts must ship.
- Next step + effort: tokens to core + theme cards + themed list modifiers (M–L). Keep System/Light/Dark as an Android extra.

### einstellungen › Erinnerungen, Stimme · Reminders and voice
- Android: Partial (Reminders Missing, Voice Partial)
- iOS: Reminders: "Practice reminders" toggle, notifications-off warning, "Remind me if I haven't practiced in…" 1 day / 3 days / 1 week / 2 weeks / 1 month (`Features/Settings/ReminderSettingsView.swift:20-60`). Voice: "German Voice" picker, "Preview Voice", natural-voice notice, "How to download natural German voices", Dialogue Voices (Man/Woman/Children's) (`VoiceSettingsView.swift:28-114`, `DialogueVoicePickerSection.swift`).
- Differences (Voice): Android has "Probehören", "Langsam" (slow sample, Android-only), "Android voice settings" (opens system TTS settings) (`A/DieKartei/SettingsView.swift:76-101`). No voice picker, no natural-voice status, no dialogue voices; German labels where iOS uses English.
- Blocker: Reminders: Apple framework (UNUserNotificationCenter); `Services/PracticeReminderService.swift` imports SwiftData. Needs POST_NOTIFICATIONS + WorkManager bridge. Voice: `TextToSpeech.getVoices()` bridge in GermanVoice.
- Next step + effort: Reminders (M; move the checkpoint enum to core, last-practised from StudyLog). Voice picker over `de-*` voices (S–M); dialogue voices wait for stories.

### einstellungen › Weitere Einstellungen · More settings
- Android: Partial
- iOS: one line per pane: Your Level, Flashcards, Conversation, Stories, Gamification, Tastatur, Model & Downloads + Speicher.
- Differences, pane by pane:
  - Your Level: Partial. See start › Später.
  - Flashcards: Partial. Android: "New words per day", "Cards per session" (now iOS keys and options via `WortschatzPrefs`) + per-level "Reset" (`A/DieKartei/SettingsView.swift:107-160`). Missing: Style, Auto-advance, Front side, Ask der/die/das first, Repeat missed, Write it after a miss, AI pictures, Study with, Haptics, Card Matching, the coach toggles (`Features/Settings/CardSettingsView.swift:30-188`).
  - Conversation: Partial, mostly there. Same `ChatPrefs` keys (`A/DieKartei/ConversationSettingsView.swift:7-18`). Missing: "Level" link section (iOS `:59-70`), "Color noun genders" (`:145`), "Use my class notes" (`:162`), "Spaced review in conversation" + "Where" (`:177-186`). Footers are word for word.
  - Stories: Missing (feature not ported).
  - Gamification: Missing (see fortschritt › Weniger davon).
  - Tastatur · Keyboard: Missing. Apple framework (keyboard extension + FoundationModels); the Android IME is a separate project (L).
  - Model & Downloads / Speicher: see modelle.
- Blocker: Flashcards toggles need the matching card features in KartenView; coach toggles need the coach feeds (`LearnerMemoryStore` exists).
- Next step + effort: add the missing Conversation toggles that `ConversationConfig` already reads (S); Flashcards Front side / der-die-das first / Repeat missed / Auto-advance with KartenView support (S–M).

### einstellungen › iCloud Sync
- Android: Missing (Auto Backup only, no UI)
- iOS: Sync with iCloud toggle, Last synced, Your devices, In your iCloud sizes, Not syncing?, Sync Now, Repair Sync, Sync report, Delete iCloud Data (`Features/Settings/ICloudSyncSettingsView.swift`).
- Differences: Android backs up only the DB + settings through Android Auto Backup, with a new device id on restore (`DieKarteiAndroid/Android/app/src/main/AndroidManifest.xml:23-25`, `res/xml/backup_rules.xml`, commit 625c84c). No cross-device sync. The footer names iCloud Sync as missing.
- Blocker: Apple framework (CloudKit). Records are already sync-shaped (`RecordStore`, `SyncKinds`; iOS reads Android's golden, be49f95). Transport: Google Drive appDataFolder per `docs-site/.../android/sync.mdx`.
- Next step + effort: Drive transport + "Sync" pane (L; pane S).

### einstellungen › Neu · What's New, and feedback
- Android: Missing
- iOS: What's New sheet after an update, also under About with "Früher · Earlier versions" (`Features/Settings/WhatsNewView.swift`, `Services/WhatsNewService.swift`, `AppStore/whats_new.json`); Send Feedback → GitHub issue forms (`Features/Settings/FeedbackSection.swift:23-46`); Rate on the App Store.
- Differences: none of the three on Android. Sources & Credits is Partial: 3 of iOS's 9 sections (Goethe, Wortkiste, Tatoeba; `A/DieKartei/SettingsView.swift:165-191`). Missing the Kasus teaching sources ("Wie die Fälle erklärt werden", owed now that Kasus lessons ship on Android), "Wie Erwachsene lernen", Wiktionary/Kaikki, AI-Generated Content. No llama.cpp / Gemma / Granite licence credits.
- Blocker: `WhatsNewService.swift` imports UIKit → core split (or read the JSON on Android).
- Next step + effort: Feedback links with a platform field + Play "Rate" (S); What's New from the shared JSON, Android entries tagged (S); Sources sections + model licences (S).

---

## features/fortschritt.mdx

### fortschritt › (page Shot) Home Fortschritt card
- Android: Missing
- iOS: "Fortschritt · Progress" card: "Level 14 · Sprachfreund (Language…)" bar + "+48"; "Tagesziel · Daily Goal" ring "5 of 10 minutes today" / "Geschafft!"; "Deine Pyramide · Your Pyramid 75% built" (`Features/Home/LevelCardSection.swift:59-136`).
- Blocker: core split. `Services/ExperienceService.swift` is Foundation but typed on SwiftData `StudyDay` (`:35-83`); make it generic over `StudyDayCounts` (already in core, `Services/StudyDayCounts.swift:110`). `Models/LearnerLevel.swift` imports SwiftUI (rank tint).
- Next step + effort: XP/level + goal ring on Android's `StudyDayRecord`s (S split + S UI).

### fortschritt › Dein Level · Your level
- Android: Missing
- iOS: Fortschritt screen: "Dein Level · Your Level" XP bar, "Abzeichen · Badges" grid of 16 (colour/grey, tap for date), "Der Weg · The Path" (Lernpyramide, Gespräche, Dein Weg) (`Features/Progress/FortschrittView.swift:117-193`); Lernpyramide 3D stack, layers, "Hier weiterbauen" (`PyramidView.swift:318`).
- Blocker: Apple framework (RealityKit pyramid; use the 2D `PyramidGlyph`). `Services/AchievementService.swift` imports SwiftUI. `Services/PyramidService.swift` `snapshot(...)` takes `@Model` arrays (PrepositionStat, SavedCard, StoryQuizAttempt, LearnerProfile, StudyDay, ArticleWordStat, MatchingPairStat, ChatConversation, `:90-100`) → core split to plain counts.
- Next step + effort: Fortschritt screen with XP + badges (M); 2D pyramid with the layers Android can feed (L).

### fortschritt › Wo du stehst · Where you stand
- Android: Missing
- iOS: below the pyramid, a verdict per skill with drill links and "The coach's full notes" (`Features/Progress/PyramidCoachSection.swift:56`).
- Differences: Coach's Notes itself exists on Android (Settings ▸ Conversation ▸ Coach's Notes, `A/DieKartei/CoachNotesView.swift`, `ConversationSettingsView.swift:93-95`), but not the verdict section.
- Blocker: SwiftData model (`PyramidCoachSection` reads LearnerProfile etc.); depends on the pyramid.
- Next step + effort: after the pyramid (M).

### fortschritt › Dein Weg · Your journey
- Android: Missing
- iOS: walking Figur header, „Weißt du es noch?" probe, "Damals & heute · Then and Now", milestones by month (`Features/Progress/JourneyView.swift:34,127`).
- Blocker: Apple framework (RealityKit `figur-gehen.usdz`; GLB route proven in v1); `Services/JourneyService.swift` imports SwiftUI; `ProgressSnapshotStore.swift` imports SwiftData (needs a record kind).
- Next step + effort: L (after snapshots + 3D/stills).

### fortschritt › Your Streak
- Android: Partial
- iOS: "Your Streak" section, "62 days" flame, Week / Month / 3 Mo / Year heat grid, Items/Time shading, tap a day → day sheet with time on task and activities (`Features/Home/StreakCalendarView.swift:25-28,306`).
- Differences: Android shows only the number with a flame in the "Today" header (`A/DieKartei/HomeView.swift:25-32`). No calendar, no day sheet. The data is there: `StudyDayRecord`s with the iOS counters, written by every Android screen (`A/DieKartei/StudyLog.swift:16-66`; `A/KarteiStore/StudyLog.swift`).
- Blocker: core split. `DayMetrics` / `StreakShade` live in the SwiftUI view file (`StreakCalendarView.swift:195,225`) and it `@Query`s `StudyDay` (`:46`).
- Next step + effort: move DayMetrics/StreakShade to core over `StudyDayCounts`; port the Month grid + day sheet first (M).

### fortschritt › Diese Woche · This week, and what's next
- Android: Partial (Up Next only as a fixed row)
- iOS: This Week tiles (Active days, Cards reviewed, Grammar, Words retained with deltas), "Weekly recap" chat row (`Features/Home/WeekInReviewSection.swift:195-226`); Monatsbericht (`MonthlyNoteSection.swift`); "Up Next" hero, e.g. "Review 30 due cards / Spaced repetition · ~4 min" + Start, then "Also good right now" (`TodayView.swift:63-84`; planner `Services/TodayPlanner.swift`).
- Differences: Android's one "Today" row is always Karteikarten: "Karteikarten · Goethe A1" / "N fällig · M neu" (`A/DieKartei/HomeView.swift:67-78`). iOS words it "Wortschatz · N due + M new" / "Goethe A1–B1 · ~X min" (`TodayPlanner.swift:343-351`). No Start button, no rotation (Hör-Check, weak grammar, chat…), no This Week, no Monatsbericht.
- Blocker: core split. `TodayPlanner.swift` imports SwiftUI (`accent: Color`, HoerenTile constants, `Foerderplan` in a SwiftData file). `WeekInReviewService.swift` is Foundation but takes `[StudyDay]`/`[ChatConversation]`. Weekly recap needs the tutor.
- Next step + effort: TodayPlanner split + Android snapshot (wortschatz, streak, studiedToday, chats) + hero card (M); This Week tiles from StudyDayRecords (S after the split).

### fortschritt › Förderplan · Your ten days
- Android: Missing
- iOS: ten-day plan started from Coach's Notes, one task per day in Up Next, day-10 re-check (`Features/Home/FoerderplanView.swift`).
- Blocker: SwiftData model (`Services/FoerderplanService.swift` imports SwiftData); needs Up Next first.
- Next step + effort: `Foerderplan` struct to core + record kind (M, after TodayPlanner).

### fortschritt › Weniger davon · Turning it down
- Android: Missing
- iOS: Settings ▸ Gamification: Gamification toggle, "Daily goal" 5–30 min, Celebrations, Badges (Abzeichen), Learning pyramid, „Weißt du es noch?", Einstufung · Placement ▸ Your checks (`Features/Settings/GamificationSettingsView.swift:26-71`).
- Blocker: the features it switches aren't on Android.
- Next step + effort: pane with the master toggle + daily goal when the level card ships (S).

---

## mac.mdx (Mac-only — no Android parity expected)

### mac › Seitenleiste · Sidebar
- Android: n/a (Mac window chrome). A tablet/foldable NavigationSplitView would be the closest analogue; not planned.

### mac › Einstellungen · Settings window
- Android: n/a.

### mac › Tastenkürzel · Shortcuts
- Android: n/a. (The ⌘O counterpart, importing a `.kartei` file, exists on Android as Library ▸ "Import deck", `A/DieKartei/DeckViews.swift:51-55`.)

### mac › Schreibhilfe · Writing helper (Mac only)
- Android: n/a (Apple Intelligence + Services menu). The nearest Android surface is `ACTION_PROCESS_TEXT`; not a parity item.

### mac › Bilder auf dem Mac · Pictures on the Mac
- Android: Missing / n/a. "Draw on my Mac" rides on CloudKit; no Android route.

### mac › Nicht auf dem Mac · Not on the Mac
- Android: n/a (informational).

---

## Changed since v1 (verified in source)

- **Study-day log + streak**: done. `StudyDayRecord`s in the record store, written by every screen through `StudyRound` (`A/DieKartei/StudyLog.swift`, `A/KarteiStore/StudyLog.swift`). Streak flame on Home (`HomeView.swift:28-31`). Calendar, XP and goal ring still missing.
- **Daily new-word budget** (v1 gap #5): done. `WortschatzSessionPlan.choose(... newBudget: StudyLog.shared.newWordsLeftToday ...)` (`StudyStore.swift:86-87`) and Settings ▸ Flashcards uses iOS keys `wortschatz.newPerDay` / `wortschatz.sessionCap` (`SettingsView.swift:108-128`).
- **One Wortschatz deck with iOS card ids** (v1 Library/Today item): done (`StudyStore.swift:28-62`, `WortschatzMigration`).
- **Library content** (v1 gap #2): partly done. User decks via `.kartei` import/export, results sheet, share/delete swipes (`DeckViews.swift:10-66`); saved conversations with filters and Report (`LibraryView.swift:25-57`); phrase library link. Still: Goethe rows shown, no segments, no Reading, no Mix decks, no Course.
- **Conversation settings** (v1 settings gap #1): done, minus Level link, Color noun genders, class notes and Spaced review (`A/DieKartei/ConversationSettingsView.swift`).
- **Coach's Notes**: on Android (`CoachNotesView.swift`).
- **Model & Downloads** (v1 settings gap #2): partly done. In-app Hugging Face download with resume + SHA check (`TutorStore.swift:62-89`, core `GGUFDownloader`). Still: no RAM read/recommendation/badge; dies on screen lock.
- **Level anchor**: partly done. Android now writes iOS's `german.level` (`SettingsView.swift:33-37`, `DieKarteiApp.swift:20-25`), but the picker is still GoetheLevel A1–B1.
- **Sync step 2 (Auto Backup)**: done, no UI (`AndroidManifest.xml:23-25`).
- **Icons**: tab icons and rows use the iOS SF names through 463 symbolsets (v1 had Material substitutes). Labels still leak into TalkBack (see cheap fixes).
- **Placement prep**: partly done. `PlacementGrammarBank` reads through `AppResources` (`Services/PlacementGrammarBank.swift:61`) and `placement_grammar.json` is copied into Android Resources (`scripts/core_sync.py:27`). Services still not in `core_files.txt`; no UI.
- Unchanged since v1: onboarding wizard, placement UI, Fortschritt/badges/pyramid/journey, celebrations, Förderplan, This Week/Monatsbericht, themes, reminders, What's New, feedback, memory pane, re-tap-to-root, ActivityRouter.

## UI differences that are cheap to fix (ranked)

1. **TalkBack reads symbol names**: add `.accessibilityHidden(true)` to decorative `Image(systemName:)` in `ActivityRow` (`HomeView.swift:90`), and labels on icon-only buttons (ⓘ in `DeckViews.swift:35`). SkipUI implements both. S.
2. **Home copy/icon drift**: Hören icon `headphones` and ochre tint, subtitle from `HoerenTile.subtitle`; Vocabulary/Spiele subtitles from `ActivityCategory` (`HomeView.swift:36-50`). S.
3. **Today row wording**: use the planner's "Wortschatz · N due + M new" / "Goethe A1–B1 · ~X min" and header "Up Next" with a Start button, as iOS For You (`TodayPlanner.swift:343-351`, `TodayView.swift:92`). S.
4. **Settings rows**: icons from `SettingsPane.systemImage`, grey summaries (Appearance, Your Level "B1 · Intermediate"), a "Model" group, rename "Tutor Model" → "Model & Downloads" (`SettingsView.swift:16-57`). S.
5. **Home mode picker + tile grid** (`HomeHubView.swift:212-218,122-145`; SkipUI has segmented Picker + LazyVGrid). S.
6. **Library segments** Decks/Chats/Phrases; move the Goethe level rows out (to Vocabulary ▸ Wortschatz); iOS deck-row layout and empty state. S.
7. **Re-tap tab pops to root** (`.id(token)` per stack, as `ContentView.swift:1006-1015`). S.
8. **Download badge** on the Settings tab while a GGUF downloads; "Paused · X saved · tap to continue" and Elapsed in the row (`ModelSettingsView.swift:512`). S.
9. **"Kein Tutor geladen" card** on Home linking to the model screen (`ModelUpgradeNudge.swift:123-127`). S.
10. **Your Level as a push screen** with the CEFR list (A1–C1, descriptions), clamped to B1 for Goethe screens. S.
11. Sources & Credits: add the Kasus sources and the model licences. S.

## Top gaps by user impact (ranked)

1. **No onboarding or placement check.** A new Android learner starts at A1 with no explanation of the tutor download. The engine is Foundation-only and its JSON already ships; needs core add + SharedDefaults fix (S) and the quiz UI + 2-3 step wizard (M).
2. **Tutor download dies on screen lock** and has no RAM-based recommendation. That is the gate to every tutor feature. Auto-resume (S), recommendation (S–M), background service (M).
3. **Home has no For You.** No Up Next planner, no tutor card, no This Week. Needs the TodayPlanner core split (M).
4. **No gamification surfaces** (level/XP, Tagesziel ring, badges, celebrations, Fortschritt), though the study log they read is now on Android. ExperienceService generic over `StudyDayCounts` makes the level card + goal ring an S+S job.
5. **Streak calendar missing**: only a number. Data exists. DayMetrics/StreakShade split + Month grid + day sheet (M).
6. **Library doesn't look like iOS**: Goethe plumbing shown, no segments, no Reading, no Mix decks (S for layout, M for Mix).
7. **Settings shell**: no icons/summaries/groups, inline pickers, no What's New / Feedback / Rate (S each).
8. **Reminders missing**: the retention feature; notifications bridge (M).
9. **Themes missing** (System/Light/Dark only): AppTheme token split + fonts (M–L).
10. **Lernpyramide / Dein Weg / Förderplan**: need SwiftData-free snapshots + 2D or GLB renders (L).

UNVERIFIED: that the Placement* services cross-compile for Android as-is; that the first Wortschatz card learned on the Pixel was "ab" (inferred from list order; the overlap counts are measured).
