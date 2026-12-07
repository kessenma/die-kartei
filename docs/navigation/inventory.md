# Die Kartei: navigation inventory (code facts)

Source: `~/ws/die-kartei` @ main `e72fee8` (2026-12-06), read-only. No redesign proposals here; a short
observations list is at the very end.

**Path abbreviations.** `A/` = `german-ai-flashcards/App/`, `F/` = `german-ai-flashcards/Features/`,
`M/` = `german-ai-flashcards/Models/`, `AND/` = `DieKarteiAndroid/Sources/DieKartei/`. Screenshots are
`docs-site/public/screens/<name>.jpg`.

**How depth and taps are counted.** *Depth* = screens pushed/presented below the tab root to reach the
feature's own screen (tab root = 0; a sheet or full-screen cover counts as a level). *Taps* = taps from the
tab root to the feature's **main action** (Start / Generate / + …), counting the tab tap only when the
feature is not on the tab you start on. Home is assumed to be showing **All Activities**; Home opens on
**For You** by default (`home.showAllActivities = false`, `F/Home/HomeHubView.swift:31`), so add **+1** the
first time (the choice persists in UserDefaults afterwards). Typing/choosing options isn't counted.

---

## 0. Summary table

| Feature | Primary path (iPhone/iPad) | Depth | Taps to main action | Other paths |
|---|---|---|---|---|
| Up Next (recommended exercise) | Home ▸ For You ▸ Up Next hero row | 1 | 1 | — (For You only) |
| Generate flashcards ("Create") | Home ▸ Vocabulary ▸ Generate Flashcards ▸ Generate | 2 | 3 | Up Next `generateDeck` (`F/Home/TodayView.swift:137`) |
| Flashcards from a document | Home ▸ Vocabulary ▸ Flashcards from a Document (sheet) | 2 | 2 + import | Create screen row (`F/Home/HomeView.swift:441`); Deutschkurs hub/course/handout (`F/ClassNotes/ClassNotesHubView.swift:198`, `ClassCourseDetailView.swift:97`, `ClassMaterialDetailView.swift:127`) |
| Study a saved deck | Library ▸ Decks ▸ deck (cover, setup) ▸ Start | 1 | 2 (+1 tab) | Deutschkurs ▸ Kursdecks; Job prep ▸ Job decks; Up Next review/resume |
| Mix decks | Library ▸ Decks ▸ Mix decks (sheet) ▸ pick ▸ Start | 2 | 4+ | — (only shown with ≥2 decks with cards) |
| Wortschatz · Goethe word box | Home ▸ Vocabulary ▸ Wortschatz ▸ Start | 2 | 3 | Up Next `wortschatz`; Lernpyramide layers (A1/A2) |
| Perfekt Verbs (past tense) | Home ▸ Vocabulary ▸ Wortschatz ▸ More ▸ Perfekt Verbs | 3 | 4 | **none** on iOS |
| Card Matching | Home ▸ Vocabulary ▸ Card Matching ▸ deck | 2 | 3 | Home ▸ Spiele ▸ Card Matching; Wortschatz ▸ More; Präpositionen ▸ Match |
| Tricky pairs | Card Matching ▸ Tricky pairs | 3 | 3 | Lernpyramide coach section |
| Der · Die · Das | Grammar ▸ Artikel & Endungen ▸ Der · Die · Das ▸ Start | 2 | 3 (+1 tab) | Home ▸ Spiele (3); Wortschatz ▸ More (4); Nominativ / Alle Fälle unit ▸ Mehr dazu; Pyramid coach |
| Kasus path (stories, drills) | Grammar ▸ ② Akkusativ ▸ story / Schnellrunde | 1 | 2 (+1 tab) | Grammar ▸ Weiter hero (1); Home ▸ Grammar tile raises tab; Up Next grammar; Pyramid ▸ Grammatik-Kern (pushes 2nd hub copy) |
| Präpositionen | Grammar ▸ Präpositionen ▸ drill row | 1 | 2 (+1 tab) | Up Next; Verben room cross-link; Englisch room cross-link; Coach's Notes; Pyramid Fundament; class entry |
| Verben mit Präpositionen | Grammar ▸ Präpositionen ▸ [Verb segment] ▸ row | 1 | 3 | "In Arbeit" section (both tracks); Verben room ▸ Mehr dazu; Up Next `verbReview` |
| Endings table / explainers | Grammar ▸ Nachschlagen ▸ … | 1–2 | 1–2 | Explainer library repeats the table (`F/Grammar/Topics/KasusExplainerView.swift:44`) |
| Grammar progress / Verlauf | Grammar ▸ [Fortschritt segment] ▸ Verlauf | 1 | 2 | unit ▸ Deine Runden |
| Short stories | Home ▸ Reading ▸ Read a Short Story ▸ New Story ▸ Generate | 3 | 4 | Library ▸ Reading ▸ Short Stories (same screen); Pyramid layer |
| Papers & links | Home ▸ Reading ▸ Study a Paper or Link ▸ Import | 2 | 3 | Library ▸ Reading ▸ Papers & Links |
| Photo scan | Home ▸ Reading ▸ Scan a Photo ▸ Take a photo | 2 | 3 | Library ▸ Reading ▸ Photo Scans |
| Conversation (chat) | Home ▸ Speaking ▸ New Conversation (sheet) ▸ Start | 2 | 3 | Speaking toolbar +; Up Next `chat`; Pyramid Spitze; Library ▸ Chats (view only) |
| Stammtisch | … New Conversation sheet ▸ Stammtisch toggle | 2 | 4 | — (a toggle inside the setup sheet only) |
| Interview practice | Home ▸ Job prep ▸ Interview practice (sheet) ▸ Start | 2 | 3 | Speaking ▸ New Conversation ▸ type "Interview"; Job posting detail |
| Phrasen / phrase library | Home ▸ Phrasen ▸ + | 1 | 2 | Library ▸ Phrases; Speaking ▸ Phrase library; Settings ▸ Conversation ▸ Phrase library; chat setup ▸ "Phrases for this scenario" |
| Batch queue | Home ▸ Batch ▸ Add… | 1 | 2 | — |
| Galgenmännchen | Home ▸ Spiele ▸ Galgenmännchen ▸ Start | 2 | 3 | — |
| Job prep (job ads, word count, résumé) | Home ▸ Job prep ▸ row | 1–2 | 2 | Library ▸ Reading ▸ Job Postings (+) |
| Deutschkurs (courses, entries) | Home ▸ Deutschkurs ▸ + Log a class | 1 | 2 | Up Next before/after class; Library ▸ Reading ▸ Class Handouts (read only) |
| Homework / Übungen (worksheet grader) | Home ▸ Deutschkurs ▸ course ▸ handout ▸ Do the exercises here (sheet) ▸ setup ▸ worksheet | 4–5 | 5 | Deutschkurs hub ▸ Hausaufgaben row (once set up); class entry; Up Next `worksheetRedo` |
| Schreibblatt | Home ▸ Schreibblatt ▸ Neues Blatt ▸ Wörter wählen ▸ setup ▸ sheet | 3–4 | 4 | — |
| Zeichnen | Home ▸ Zeichnen ▸ Schnellskizze ▸ Start | 2 | 3 | — |
| Schreiben (journal) | Home ▸ Schreiben ▸ Heute schreiben | 2 | 2 | Up Next `write` |
| Essay + check (essay grader) | Home ▸ Schreiben ▸ Neuer Aufsatz (sheet) ▸ prompt ▸ entry ▸ check | 3–4 | 4 | — |
| Hören (Zahlen, Diktat, Gist) | Home ▸ Hören ▸ exercise setup ▸ Start | 2 | 3 | — (Hör-Check only via Up Next) |
| Lieder · Songs | Home ▸ Hören ▸ Lieder · Songs ▸ + | 2 | 3 | Library ▸ Reading ▸ Songs (same list) |
| Fortschritt (XP, badges) | Home ▸ For You ▸ level card | 1 | 1 | — (**hidden when Gamification is off**) |
| Lernpyramide | Home ▸ For You ▸ pyramid teaser | 1 | 1 | Fortschritt ▸ Der Weg |
| Dein Weg (journey) | Home ▸ For You ▸ level card ▸ Dein Weg | 2 | 2 | — |
| Conversation quality | For You ▸ level card ▸ Gespräche | 2 | 2 | — |
| Coach's Notes | Settings ▸ Conversation ▸ Coach's Notes | 2 | 2 (+1 tab) | Pyramid ▸ coach ▸ "The coach's full notes" |
| Fix your sentences (Cloze) | Settings ▸ Conversation ▸ Coach's Notes ▸ Fix your sentences | 3 | 3 (+1 tab) | — (+ Pyramid ▸ coach ▸ notes, 4 deep) |
| Build a drill deck | Coach's Notes ▸ Build a drill deck | 3 | 3 (+1 tab) | Up Next `buildDrillDeck`; Pyramid coach |
| Placement check | Settings ▸ Your Level ▸ Take the check | 2 | 2 (+1 tab) | Settings ▸ Gamification; Pyramid |
| Placement review | Settings ▸ Gamification ▸ Your checks | 2 | 2 | Pyramid ▸ placement; Pyramid coach |
| Förderplan | Up Next `foerderplan` only | 1 | 1 | **none** |
| Hör-Check | Up Next `hoerCheck` only | 1 | 1 | **none** |
| Story reading progress | Settings ▸ Stories ▸ Reading progress | 2 | 2 | **none** |
| Import a `.kartei` deck | (iOS) open the file from Files/AirDrop | — | — | **no in-app button on iOS**; Mac File ▸ Import Deck… ⌘O; Android Library ▸ Import deck |

---

## 1. The tab shell

### 1.1 iPhone and iPad (identical)

- `ContentView.shell` returns `tabShell` on every non-Mac platform (`A/ContentView.swift:979-989`). No
  `horizontalSizeClass` / idiom branching anywhere in `A/`, `F/Home`, `F/Library`, `F/Grammar/Hub`,
  `F/Settings` (grep found none): **iPad gets exactly the iPhone layout**, a custom bottom bar and the same
  stacks.
- The tab bar is a custom view (`NavBar`, `A/NavBar.swift:28-73`), not a SwiftUI `TabView`. Tabs are a
  `ZStack` of four roots, shown/hidden by opacity (`A/ContentView.swift:991-1039`).
- Four tabs, enum `MenuTab` (`A/MenuTab.swift:11-12`), labels and icons from `A/NavBar.swift:43-62`:

| Tab | Label | Root view | Stack owner | Built |
|---|---|---|---|---|
| home | Home | `HomeHubView` (`A/ContentView.swift:994`) | own `NavigationStack` (`F/Home/HomeHubView.swift:54`) | at launch |
| grammar | Grammar | `GrammarHubView` (`A/ContentView.swift:1007-1016`) | stack supplied by the shell | lazily, on first visit (`visitedTabs`) |
| library | Library | `UnifiedLibraryView` (`A/ContentView.swift:1018-1026`) | own stack (`F/Library/UnifiedLibraryView.swift:48`) | lazily |
| settings | Settings | `SettingsView` (`A/ContentView.swift:1028-1038`) | own stack (`F/Settings/SettingsView.swift:23`) | lazily |

- Selected tab is `@State` (`A/ContentView.swift:35`): **every launch starts on Home**. Home's own mode
  (For You / All Activities) is persisted (`F/Home/HomeHubView.swift:31`), as is the Grammar mode
  (`grammar.showProgress`, `F/Grammar/Hub/GrammarHubView.swift:48`). The Library segment is `@State`
  (`F/Library/UnifiedLibraryView.swift:25`): **it resets to Decks on every launch**.
- **Reselect / pop rules** (`A/MenuTab.swift:14-20`, applied in `A/ContentView.swift:1041-1046`,
  `1088-1092`, `1201-1208`):
  - Re-tapping the active tab pops to root for Home, Grammar, Settings; **Library never pops** (`case .library: break`, `:1206`).
  - **Arriving at Home from another tab always pops Home to the hub** (`popsToRootOnArrival` only for `.home`). Other tabs keep their pushed screens when you come back.
  - Pop is implemented by bumping a reset token that re-identifies the stack (`.id(resetToken)` in `HomeHubView.swift:61`, `.id(grammarResetToken)` `ContentView.swift:1012`, `SettingsView.swift:77`).
- **Cross-tab jumps.**
  - Home's Grammar tile calls `showGrammarTab` (switch tab + pop to hub root) instead of pushing
    (`F/Home/HomeHubView.swift:139-143`, `A/ContentView.swift:1210-1214`).
  - `SettingsRouter` deep links (`A/SettingsRouter.swift:8-21`: model, cards, memory, sync, voice, help) switch to Settings and push the pane (`A/ContentView.swift:1216-1229`, `F/Settings/SettingsView.swift:71-73`). Used by the tutor nudge, Wortschatz "More in Settings ▸ Cards" (`F/Wortschatz/WortschatzHubView.swift:185-190`), memory banner.
- **Activities** (players) are one `.fullScreenCover` over the whole shell driven by `ActivityRouter`
  (`A/ActivityRouter.swift:14-24`, `A/ContentView.swift:195-197`). 9 kinds (`A/Activity.swift:11-30`):
  card deck, grammar multiple choice, matching, article game, preposition case drill, cloze, Kasus story,
  grammar drill shell, hangman. Other immersive screens use their own covers (chat
  `F/Conversation/ConversationListView.swift:142`, web clipper `F/Paper/PaperListView.swift:433`).
- Bar badges: Home shows a generating pulse, Settings a download pie (`A/NavBar.swift:43-62`). A floating
  `DeckPicturesPill` sits above the bar on every tab (`A/ContentView.swift:1076`). Pencil "drawing mode"
  slides the bar away (`A/ContentView.swift:1098-1102`).

### 1.2 Mac (sidebar, default)

- `MacNavigationStyle.sidebar` is default; View ▸ Navigation switches to the iPhone tab bar
  (`A/MacNavigator.swift:5-9`, `A/MacCommands.swift:32-35`, `A/ContentView.swift:980-985`).
- Sidebar places, `MacDestination` (`A/MacNavigator.swift:13-46`), 13 items in 4 sections:
  - (no header) **Home**: `HomeHubView(showsModePicker: false)` = **For You only** (`A/MacSidebarShell.swift:198-204`).
  - **Üben · Practice**: Vocabulary, Grammar, Reading, Speaking, Phrasen, Spiele, Batch, Schreiben, Hören.
  - **Ziele · Goals**: Deutschkurs, Job Prep.
  - (no header) **Library**.
  - Settings is a separate window (sidebar footer button, ⌘,) (`A/MacSidebarShell.swift:159-169`).
- **Schreibblatt and Zeichnen have no sidebar place.** They're reachable on the Mac only by switching to
  the Tab Bar layout (stated in `docs-site/content/docs/mac.mdx:32`).
- Grammar on the Mac is a sidebar place resolved through `ActivityCategoryDestination(.grammar)`
  (`F/Home/ActivityCategoryView.swift:35-38, 53-57`), not a tab.
- Only the chosen place is alive; choosing it again (or switching away and back) rebuilds it at its root
  (`A/MacSidebarShell.swift:12-15, 40`, `A/MacNavigator.swift:102-108`). This differs from iPhone, where
  Grammar/Library/Settings keep their pushed screens across tab switches.
- Go menu shortcuts: `index < 9 ? index+1 : "0"` (`A/MacNavigator.swift:87-90`). With 13 places,
  **Hören, Deutschkurs, Job Prep and Library all get ⌘0**; the comment at `A/MacCommands.swift:49` and the
  docs (`mac.mdx:56`) say ⌘0 is Library.
- Menu bar extras: File ▸ Import Deck… ⌘O (`A/MacCommands.swift:17-20`), Edit ▸ Schreibhilfe… ⌥⌘D,
  Help ▸ docs / privacy / What's New / Schreibhilfe guide / Send Feedback (`:68-76`).

### 1.3 Android (Skip; shares `MenuTab`, tiles, rows)

- System `TabView` with `.tabItem` and the same four tabs/labels (`AND/ContentView.swift:87-112`).
- **Selected tab is persisted** (`@AppStorage("menuTab")`, `AND/ContentView.swift:16`), unlike iOS.
- Same pop rules via shared `MenuTab` (`AND/ContentView.swift:32-39`); Library stack has no reset
  (`NavigationStack { LibraryView() }`, `:106`).
- Home All Activities: 6 category tiles (Batch filtered out, `AND/HomeView.swift:25-27`), wide cards
  Job prep, Deutschkurs, Schreibblatt, Schreiben, Hören (**no Zeichnen**, `:146-178`, `:30-33`).
- Category pages differ from iOS (`AND/HomeView.swift:466-529`):
  - Vocabulary: Wortschatz, Card Matching only (no Generate, no From a Document).
  - **Speaking is a category page** with "Gespräch" and "Satz prüfen" (iOS Speaking pushes the chat list directly and has no Satz prüfen).
  - Reading: stories only.
  - Spiele adds **Wortsuche** (`AND/SpieleView.swift:30-31`), not on iOS.
- For You lacks iOS's This Week and Monatsbericht (`AND/HomeView.swift:4-8`).
- Library has an Import deck action (comment `AND/ContentView.swift:19`).

---

## 2. Full tree of learner-reachable screens (iPhone/iPad)

Notation: `▸` push, `⧉` sheet, `⛶` full-screen cover, `[seg]` segment control, `⋯` toolbar item. File:line
is the entry point (the link/button that opens it).

### 2.1 Home tab (`F/Home/HomeHubView.swift`)

```
Home  [seg: For You | All Activities]  (HomeHubView.swift:224-230; persisted :31)
│
├─ For You  (forYouList :66-101; order set by home.layout :34, HomeLayout.swift:16-33)
│   ├─ Tutor card (ModelUpgradeNudge) → Settings ▸ Model & Downloads via SettingsRouter (:78-82)
│   ├─ [nextFirst only] Up Next here (:84-86)
│   ├─ Fortschritt · Progress section — ONLY if Gamification on (:87-89; LevelCardSection.swift:48-69)
│   │   ├─ Level card ▸ Fortschritt (FortschrittView) (LevelCardSection.swift:50-52)
│   │   │   ├─ Badges (if badges on) (FortschrittView.swift:55-56)
│   │   │   ├─ Der Weg: ▸ Lernpyramide (if pyramid on) (:87-88), ▸ Gespräche · Conversations (:93-94)
│   │   │   └─ ▸ Dein Weg (JourneyView) (:111-112)
│   │   ├─ Tagesziel ring (no tap target)
│   │   └─ Pyramid teaser ▸ Lernpyramide — ONLY if pyramid on (LevelCardSection.swift:61-63)
│   │       ├─ layer rows ▸ PrepositionHub / Wortschatz A1 / StoryList / GrammarHub (2nd copy) / Wortschatz A2 / ConversationList (PyramidRows+Platform.swift:19-31; PyramidView.swift:157)
│   │       ├─ placement ▸ Your answers (PlacementReviewView) (PyramidRows+Platform.swift:42-46); ⧉ placement quiz (PyramidView.swift:118)
│   │       └─ coach section ▸ Coach's Notes / What the check saw / Der·Die·Das / GrammarHub / Tricky pairs / Drill deck / Präpositionen (PyramidCoachSection.swift:44-106)
│   ├─ Streak calendar: tap ▸ month; day ⧉ DayDetailSheet (StreakCalendarView.swift:51, 66)
│   ├─ This Week (WeekInReviewSection): recap chat ⛶ (WeekInReviewSection.swift:73)
│   ├─ Monatsbericht (MonthlyNoteSection, text only)
│   └─ Up Next (TodaySection .hero; TodayView.swift:63-87): hero row + "Also good right now"
│       16 intents (`german-ai-flashcards/Services/TodayPlanner.swift:6-39`) → TodayView.swift:111-191:
│       review due cards ⛶ · grammar (lesson ⧉ / drill ⛶ / ▸ Präpositionen) · ▸ Conversation Practice ·
│       ▸ Drill deck · ▸ Create · resume paused deck ⛶ · Wortschatz ⛶ · ▸ Verb review · easy round ⛶ ·
│       class words ⛶ · ▸ Hör-Check · ▸ Förderplan · ▸ Vor der Stunde · ▸ Nach der Stunde ·
│       ▸ Worksheet redo · ▸ Journal today
│
└─ All Activities  (activityHub :126-220) — 7 category tiles + 6 wide cards = 13 entries
    ├─ Vocabulary ▸ category page (ActivityCategoryView.swift:117-138)
    │   ├─ Generate Flashcards ▸ "Create" (HomeView) (:118-122; title HomeView.swift:98)
    │   │   ├─ Surprise me / ⧉ Browse 100 topics (HomeView.swift:153, 160, 190)
    │   │   ├─ Generate → ⧉ card selection → deck → ⛶ player (A/ContentView.swift:177-194)
    │   │   └─ Flashcards from a document ⧉ (HomeView.swift:441, 109)
    │   ├─ Flashcards from a Document ⧉ DocumentDeckImportView (:123-128, 102-109)
    │   ├─ Wortschatz · Goethe ▸ WortschatzHubView (:129-133)
    │   │   ├─ ⋯ info ⧉ (WortschatzHubView.swift:103-111); Start / Resume / Learn more ⛶
    │   │   ├─ Options: "More in Settings ▸ Cards" → Settings ▸ Flashcards (WortschatzHubSections.swift:285-288)
    │   │   └─ More (:194-224): ▸ Browse all words · Vorschau ⛶ · ▸ Perfekt Verbs ("A1 Past Tense", PastTenseLevelView.swift:56) ▸ Sein/Haben guide · ▸ Card Matching · ▸ Der · Die · Das
    │   └─ Card Matching ▸ MatchingDeckPickerView (:134-138) ▸ deck ⛶; ▸ Tricky pairs (MatchingPickerSections.swift:33)
    ├─ Grammar → raises Grammar tab (HomeHubView.swift:139-143)
    ├─ Reading ▸ category page (ActivityCategoryView.swift:140-155)
    │   ├─ Read a Short Story ▸ "Short Stories" (StoryListView)
    │   │   ├─ New Story ▸ StorySetupView (push, not a sheet) (StoryListView.swift:49-53) ▸ ⧉ starter browse (StorySetupView.swift:89) ▸ generate ▸ StoryDetailView
    │   │   └─ story ▸ StoryDetailView (:123-124): ⋯ toolbar (StoryDetailView.swift:119-126), read-aloud, quiz, ⧉ help/voices/phrase
    │   ├─ Study a Paper or Link ▸ "Study a Paper" (PaperListView.swift:110): Import PDF / ⧉ Import from a link ▸ ⛶ browser; paper ▸ PaperDetailView
    │   └─ Scan a Photo ▸ "Scan German Text" (PhotoScanListView.swift:88): Take a photo ⧉ camera ▸ ⧉ review; scan ▸ PaperDetailView
    ├─ Speaking ▸ "Conversation Practice" (ConversationListView) (ActivityCategoryView.swift:58-62)
    │   ├─ New Conversation ⧉ / ⋯ + ⧉ ConversationSetupView (ConversationListView.swift:32-37, 118-140)
    │   │   └─ type [Freestyle | From Decks | Scenario | Interview] (ConversationSetupSections.swift:17; M/ConversationConfig.swift:15),
    │   │      ▸ Browse all scenarios, ▸ Phrases for this scenario, Stammtisch toggle (:177-199), ▸ Voice → Start ⛶ chat
    │   ├─ Phrase library ▸ (ConversationListView.swift:39-43)
    │   └─ saved chat ⛶ / swipe ▸ Report ⧉ summary ▸ review deck
    ├─ Phrasen ▸ "Phrase library" (PhraseLibraryView) (ActivityCategoryView.swift:63-67; title PhraseLibraryView.swift:89)
    │   └─ floating + ⧉ add phrase (:127-139); ⋯ Add to flashcards ⧉ (:93-101); swipe → Flashcards / Delete
    ├─ Spiele ▸ category page (ActivityCategoryView.swift:157-175)
    │   ├─ Galgenmännchen ▸ HangmanSetupView ▸ GameSetupView ▸ Start ⛶
    │   ├─ Card Matching ▸ (same MatchingDeckPickerView)
    │   └─ Der · Die · Das ▸ ArticleGameSetupView ▸ Start ⛶
    ├─ Batch ▸ "Batch Queue" (ActivityCategoryView.swift:68-69; BatchQueueView.swift:60)
    │   └─ ⧉ planner / ⧉ Add a Flashcard Deck / ⧉ Add a Short Story / ⧉ Add Pictures (:67-76, 197-207)
    ├─ Job prep ▸ JobPrepHubView "Job prep" (HomeHubView.swift:159-167)
    │   ├─ Practice: Interview practice ⧉ setup (JobPrepHubView.swift:102-113, 56) · Study a job ad ⧉ import (:114-124, 71) · ▸ Häufige Wörter · Word count (:125-135) · ▸ Lebenslauf · Your résumé (:136-145)
    │   ├─ Job postings ▸ posting detail ▸ word analysis / interview ⧉ (:167-181; JobPostingDetailView.swift:190, 579); ▸ all postings (:180-181)
    │   ├─ Job decks → ⛶ player (:209)
    │   └─ Past interviews → ⛶ / ⧉ summary (:85-87, 260-278)
    ├─ Deutschkurs ▸ ClassNotesHubView (HomeHubView.swift:169-177)
    │   ├─ ⋯ ? menu: How it works ⧉ / Take the tour ⧉ (ClassNotesHubView.swift:121-135); ⋯ + Log a class ⧉ (:136-141)
    │   ├─ Kurse ▸ ClassCourseDetailView (:336-349) — ⋯ Edit ⧉
    │   │   ├─ Decks (▸ word table, Study ⛶, link ⧉) · Rund um die Stunde: ▸ Vor der Stunde · ▸ Nach der Stunde · ▸ Sprechen vorbereiten · ▸ Bericht für die Lehrerin (ClassCourseDetailView.swift:276-300)
    │   │   ├─ Einträge ▸ ClassEntryDetailView · Handouts ▸ ClassMaterialDetailView (:332, 355)
    │   │   │   └─ Hausaufgabe: "Do the exercises here" ⧉ WorksheetSetupView ▸ WorksheetView ▸ check (ClassMaterialDetailView.swift:236-245, 137-150)
    │   ├─ Nach dem Unterricht: Log a class ⧉ · Add a handout ⧉ (:382-402)
    │   ├─ Hausaufgaben: entry → ▸ WorksheetView (:440-445, 148)
    │   ├─ Diese Woche ▸ entry (:458-466) · Kursdecks → ⛶ (:487-515)
    ├─ Schreibblatt ▸ SchreibblattHubView (HomeHubView.swift:179-184)
    │   ├─ "Schreiben" section: Neues Blatt ▸ Wörter wählen ▸ setup ▸ sheet (SchreibblattHubView.swift:112-119, 186-189)
    │   └─ Deine Blätter / Fertig ▸ sheet or series (:135-163, 283-284)
    ├─ Zeichnen ▸ ZeichnenHubView (HomeHubView.swift:186-191)
    │   ├─ ▸ Schnellskizze · Quick Draw · ▸ Atelier · Studio (word picker ▸ word) · ▸ Malen nach Zahlen (picker ▸ word) (ZeichnenHubView.swift:25-47)
    │   ├─ Weitermalen ▸ paint-by-number (:56-70)
    │   └─ Bildermappe ▸ word ▸ gallery ▸ Atelier / PBN (:80-104; WordArtGalleryView.swift:175-180)
    ├─ Schreiben ▸ SchreibenHubView (HomeHubView.swift:193-201)
    │   ├─ Heute schreiben / Weiterschreiben ▸ entry · Neuer Eintrag ▸ entry · Neuer Aufsatz ⧉ prompts ▸ entry (SchreibenHubView.swift:30-48, 88-95)
    │   │   └─ entry ▸ JournalCheckView (check) / ⧉ handwriting (JournalEntryView.swift:122, 137)
    │   ├─ Zuletzt ▸ entry (:56-69)
    │   └─ ▸ Alle Einträge (JournalTimelineView) (:73-80)
    └─ Hören ▸ HoerenHubView (HomeHubView.swift:203-211)
        ├─ ▸ Zahlen-Diktat · ▸ Diktat · ▸ Worum geht's? (story picker ▸ story in listen mode) (HoerenHubView.swift:26-40, 94-128)
        ├─ Lieder · Songs ▸ SongListView ▸ ⋯ + ⧉ import; song ▸ SongDetailView (:49-53; SongListView.swift:44-76)
        ├─ Zuletzt (rows, no push) · ▸ Statistik (:60-80)
```

### 2.2 Grammar tab (`F/Grammar/Hub/GrammarHubView.swift`, title "Grammatik · Grammar" :76)

```
Grammar  [seg: Üben | Fortschritt]  (:111-117; persisted :48)   ⋯ ? ⧉ Der Kasus-Check (:79-90)
├─ Üben
│   ├─ Weiter · Up next hero → ⛶ story / ⛶ drill / ⧉ Lektion (:138-157, 91-100)
│   ├─ Dein Verwechslungs-Paar card → ⛶ (only when one stands out) (:223-234)
│   ├─ Die vier Fälle: ① Nominativ … ⑤ Alle Fälle ▸ KasusUnitView (:186-202)
│   │   └─ unit: header, Die Regel, Verstehen drills ⛶, Geschichten ⛶, Üben (Schnellrunde, Bau das Wort ⛶),
│   │      Deine Runden ▸ Verlauf, Mehr dazu ▸ Präpositionen cards / ▸ Der·Die·Das (KasusUnitView.swift:75-82, 378, 394-396; KasusHubRows.swift:254-307)
│   ├─ Weitere Bereiche (4 rooms, M/Grammar/GrammarArea.swift:25-35) (:240-267)
│   │   ├─ Präpositionen ▸ PrepositionHubView  [seg: track Ort | Verb] (PrepositionHubSections.swift:44) ⋯ ? ⧉ rules
│   │   │   └─ Progress, Options, Kasus Drill ⛶, Fill in the Blank ⛶, Learn & Warm Up (▸ Preposition Cards, Match ⛶), In Arbeit (▸ Verb-Szenen, ▸ Verb-Karten, ▸ Wiederholen, ▸ Animation Gallery, ▸ Figur) (PrepositionHubView.swift:185-275)
│   │   ├─ Artikel & Endungen ▸ GrammarBereichView: ▸ Der·Die·Das, ▸ Die Tabelle setup, ⧉ Die 18 Regeln, Adjektivendungen Lektion ⧉ (GrammarArea.swift:104)
│   │   ├─ Verben ▸ room: 6 structures (Perfekt, Modalverben, Reflexivverben ▸ topic, Präteritum, Futur, Konjunktiv II — Lektion ⧉ until a topic exists) + Mehr dazu ▸ Dativ unit / ▸ Präpositionen verb track (GrammarArea.swift:106-107, 120; GrammarBereichView.swift:221-240)
│   │   └─ Englisch & Fälle ▸ room: ▸ Frage setup, ▸ Englische Fälle setup + same 2 cross-links (GrammarArea.swift:111, 121)
│   └─ Nachschlagen: ▸ Die Endungstabelle (:163-170) · ▸ Warum dieser Fall? library (:171-178)
│       └─ explainers ▸ · Nachschlagen (▸ tables again, ▸ Merkhilfen, ⧉ Kasus-Check, ▸ Endungs-Werkstatt) · Regeln (⧉ 18 Regeln, ⧉ Präpositionen-Spickzettel) (KasusExplainerView.swift:16-86)
└─ Fortschritt (GrammarProgressPane): day strip, time per exercise, per case, ▸ Verlauf (GrammarProgressSections.swift:180-195)
```

### 2.3 Library tab (`F/Library/UnifiedLibraryView.swift`)

```
Library  [seg in nav bar: Decks | Chats | Reading | Phrases]  (:17-23, 63-69; not persisted :25; no nav title)
├─ Decks (:98-212)
│   ├─ Mix decks ⧉ (only ≥2 non-empty decks) (:111-143) → ⛶
│   ├─ deck row → ⛶ player (setup screen, Start) (:147-149)
│   ├─ ⓘ / long-press "Stats" / leading swipe: Share · Course (confirmation dialog) · Stats (:155-200)
│   └─ trailing swipe Delete (:202)
├─ Chats → ConversationListView(showsCreateActions: false) (:54) — no New Conversation, no +
├─ Reading (:246-286)
│   ├─ ▸ Short Stories (same StoryListView, incl. New Story) · ▸ Papers & Links · ▸ Photo Scans
│   ├─ ▸ Job Postings (JobPostingListView, ⋯ + import) · ▸ Songs (SongListView, ⋯ +)
│   └─ ▸ Class Handouts (ClassMaterialListView, no add; title "Class handouts")
└─ Phrases → PhraseLibraryView(embedded: true) (:58) — floating + present
```

### 2.4 Settings tab (`F/Settings/SettingsView.swift`, panes from `SettingsPaneCatalog.swift:9-71`)

| Group | Rows (title as shown) | Notable sub-features |
|---|---|---|
| Account | iCloud Sync | |
| App | Appearance · Reminders · Voice · Tastatur · Keyboard (iOS only) · Gamification | Gamification: toggles Celebrations / Badges / Learning pyramid / „Weißt du es noch?“, placement check ⧉, ▸ Your checks (`GamificationSettingsView+Platform.swift:17-47`) |
| Learning | Your Level · Flashcards · Conversation · Stories | Your Level: ⧉ three-minute check (`LevelSettingsView.swift:65-79`). Conversation: ▸ **Coach's Notes** (`ConversationSettingsView.swift:163-167`) ▸ Build a drill deck / **Fix your sentences ⛶** / grammar drills (`CoachNotesView.swift:108-140`); ▸ Phrase library (`ConversationSettingsView.swift:196-200`). Stories: ▸ **Reading progress** (`StorySettingsView.swift:23`) |
| Model | Model & Downloads · Speicher · Memory | ⧉ model guide (`ModelSettingsView.swift:255`) |
| About | Help & Docs · What's New · Sources & Credits · Send Feedback · Rate on the App Store (link) | |
| Developer | Screenshot Data (DEBUG + TestFlight only, `SettingsPane.swift:11`) | ink probe, Kasus Lab, measurements (not in App Store builds) |

Pane availability: `keyboard` hidden on Mac, `writingHelper` Mac only, `developer` gated
(`F/Settings/SettingsPane.swift:7-14`). iOS App Store build: **16 panes + 1 link** in 5 groups.

### 2.5 Reachable only from one obscure spot

| Feature | Only entry | Notes |
|---|---|---|
| Fix your sentences (Cloze activity) | Settings ▸ Conversation ▸ Coach's Notes (`CoachNotesView.swift:124`) | the only `router.launch(.cloze…)` in the app; Pyramid ▸ coach reaches the same Coach's Notes 4 deep |
| Story reading progress | Settings ▸ Stories ▸ Reading progress (`StorySettingsView.swift:23`) | |
| Perfekt Verbs | Wortschatz ▸ More (`WortschatzHubView.swift:206-210`) | row title "Perfekt Verbs", screen "A1 Past Tense" |
| Förderplan | Up Next intent only (`TodayView.swift:161-164`) | `FoerderplanView(` has no other call site |
| Hör-Check | Up Next intent only (`TodayView.swift:157-160`) | not listed in the Hören room |
| Worksheet redo | Up Next intent only (`TodayView.swift:177-185`) | |
| Fortschritt, Dein Weg, Gespräche (conversation quality), badges | For You level card (`LevelCardSection.swift:50`) | whole section hidden when Gamification is off (`HomeHubView.swift:87`) |
| Stammtisch | toggle in New Conversation sheet (`ConversationSetupSections.swift:177-199`) | |
| Deck share / assign to course | Library ▸ Decks leading swipe (`UnifiedLibraryView.swift:170-191`) | Share also in the Stats sheet toolbar |
| Tricky pairs | Card Matching picker (`MatchingPickerSections.swift:33`) + Pyramid coach | |
| Verb-Szenen / Animation Gallery / Figur | Präpositionen ▸ In Arbeit (`PrepositionHubView.swift:185-275`) | |
| `.kartei` deck import (iOS) | opening a file from outside (`A/german_ai_flashcardsApp.swift:250-253`) | no in-app button on iPhone/iPad |
| Schreibblatt, Zeichnen (Mac) | Tab Bar layout only (`mac.mdx:32`) | |

---

## 3. Duplicates (same feature, 2+ doors)

| Feature | Doors | Same screen? |
|---|---|---|
| Short stories | Home ▸ Reading ▸ Read a Short Story; Library ▸ Reading ▸ Short Stories; Pyramid layer; Hören ▸ Worum geht's? (picker) | Same `StoryListView` (`ActivityCategoryView.swift:142`, `UnifiedLibraryView.swift:250`, `PyramidRows+Platform.swift:24`); Hören uses its own picker that opens `StoryDetailView(initialMode: .listen)` (`HoerenHubView.swift:108-110`). Row names differ ("Read a Short Story" vs "Short Stories"). |
| Papers & links | Home ▸ Reading; Library ▸ Reading | Same `PaperListView`; labels "Study a Paper or Link" vs "Papers & Links", screen "Study a Paper" |
| Photo scans | Home ▸ Reading; Library ▸ Reading | Same `PhotoScanListView`; labels "Scan a Photo" vs "Photo Scans", screen "Scan German Text" |
| Chats | Home ▸ Speaking; Library ▸ Chats; Up Next; Pyramid; Job prep ▸ Past interviews | Same `ConversationListView`, but Library passes `showsCreateActions: false` (`UnifiedLibraryView.swift:54`): no New Conversation / + there, nav title becomes "Library" (`ConversationListView.swift:116`) |
| Phrase library | Home ▸ Phrasen; Home ▸ Speaking ▸ Phrase library; Library ▸ Phrases; Settings ▸ Conversation ▸ Phrase library; chat setup ▸ Phrases for this scenario | Same `PhraseLibraryView`; Library passes `embedded: true` (title "Library"), setup passes `anchorScenario` (`ConversationSetupSections+Platform.swift:13`). 5 doors |
| Songs | Home ▸ Hören ▸ Lieder · Songs; Library ▸ Reading ▸ Songs | Same `SongListView` (`HoerenHubView.swift:50`, `UnifiedLibraryView.swift:270`) |
| Job postings | Home ▸ Job prep (section + "all postings"); Library ▸ Reading ▸ Job Postings | Hub lists them inline + pushes `JobPostingListView` (`JobPrepHubView.swift:167-181`); Library pushes the same list |
| Class handouts | Home ▸ Deutschkurs ▸ course ▸ Handouts; Library ▸ Reading ▸ Class Handouts | Library list is read-only, its empty state points to "Home ▸ Deutschkurs" (`ClassMaterialListView.swift:19`) |
| Decks | Library ▸ Decks; Deutschkurs ▸ Kursdecks / course ▸ Decks; Job prep ▸ Job decks | Different list views, same player cover |
| Card Matching | Vocabulary; Spiele; Wortschatz ▸ More; (Präpositionen Match is a different, preposition-only board) | Same `MatchingDeckPickerView` for the first three |
| Der · Die · Das | Grammar ▸ Artikel & Endungen; Home ▸ Spiele; Wortschatz ▸ More; Nominativ / Alle Fälle unit ▸ Mehr dazu; Pyramid coach | Same `ArticleGameSetupView` (5 call sites, see §2) |
| Grammar hub | Grammar tab; Home ▸ Grammar tile (raises tab); Pyramid ▸ Grammatik-Kern and Pyramid coach (push a **second** `GrammarHubView` inside Home's stack, `PyramidRows+Platform.swift:25-26`, `PyramidCoachSection.swift:80`) | Same view, separate instance/state |
| Präpositionen hub | Grammar ▸ Weitere Bereiche; Verben & Englisch rooms ▸ Mehr dazu (verb track); Up Next; Coach's Notes; Pyramid; class entry | Same `PrepositionHubView`, some open on the Verb track (8 call sites) |
| Endings table | Grammar ▸ Nachschlagen ▸ Endungstabelle; Warum dieser Fall? ▸ "Artikel & Endungen · The tables" | Same `CaseEndingsView`, two names |
| Die 18 Regeln | Artikel & Endungen room; explainer library; Der·Die·Das setup and game | Same `ArticleRulesSheet` (5 call sites) |
| Placement check | Settings ▸ Your Level; Settings ▸ Gamification; Pyramid; Placement review | Same `PlacementQuizView` sheet (4 call sites) |
| Coach's Notes | Settings ▸ Conversation; Pyramid ▸ coach | Same `CoachNotesView` |
| Flashcards from a document | Vocabulary row; Create screen row; Deutschkurs hub / course / handout | Same `DocumentDeckImportView` (course-scoped from Deutschkurs) |
| Interview | Job prep ▸ Interview practice; Speaking ▸ New Conversation ▸ Interview; job posting detail | Same `ConversationSetupView` |
| Settings ▸ Model | Settings row; tutor nudge (For You / All Activities); memory banner; Mac sidebar footer | Same pane |
| "Fortschritt" | For You level card ▸ FortschrittView; Grammar [Fortschritt] segment | **Different screens, same name** |

Home vs Library: 6 Library destinations (Short Stories, Papers & Links, Photo Scans, Songs, Job Postings,
chats, phrases) are also Home doors; only **Decks, Mix decks, Class Handouts list** are Library-only.

---

## 4. Naming

### 4.1 Top-level labels as shown

| Surface | Labels (language) |
|---|---|
| Tab bar (`A/NavBar.swift:43-58`) | Home · Grammar · Library · Settings (all English) |
| Home segments | For You · All Activities (EN) |
| Category tiles (`F/Home/ActivityCategoryTile.swift:25-36`) | Vocabulary (EN) · Grammar (EN) · Reading (EN) · Speaking (EN) · **Phrasen** (DE) · **Spiele** (DE) · Batch (EN) |
| Wide cards | Job prep (EN) · Deutschkurs · Schreibblatt · Zeichnen · Schreiben · Hören (DE) |
| Grammar tab | tab "Grammar", nav title "Grammatik · Grammar", segments Üben · Fortschritt (DE only), sections bilingual "DE · EN" |
| Library segments | Decks · Chats · Reading · Phrases (EN) |
| Settings | mostly EN; "Tastatur · Keyboard", "Speicher · Memory", "Schreibhilfe · Writing helper" bilingual |
| Mac sidebar sections | Üben · Practice, Ziele · Goals |

Count: 13 Home entries = 7 EN + 6 DE (Job prep EN). Bilingual "DE · EN" style appears in Grammar,
Wortschatz, Zeichnen, Schreiben, Hören and Deutschkurs sub-screens but not on Home tiles or tabs.

### 4.2 One thing, several names

| Thing | Names in the app | Docs |
|---|---|---|
| Phrase library | tile "Phrasen"; Library segment "Phrases"; screen "Phrase library"; Settings header "Phrases"; Stammtisch "Phrasen deck"; enum case `.listening` with an ear icon (`ActivityCategoryTile.swift:31-33, 59`) | "Phrasen · Phrases" inside Sprechen (`sprechen.mdx:91`) |
| Reading | tile/segment "Reading"; rows "Read a Short Story" / "Short Stories"; "Study a Paper or Link" / "Papers & Links" / "Study a Paper"; "Scan a Photo" / "Photo Scans" / "Scan German Text" | "Lesen · Reading" |
| Speaking | tile "Speaking"; screen "Conversation Practice"; Library "Chats"; button "New Conversation"; Android "Gespräch"; progress "Gespräche · Conversations" | "Sprechen · Speaking" |
| Flashcards | tile "Vocabulary"; row "Generate Flashcards" → screen "Create"; Settings "Flashcards"; Wortschatz link "More in Settings ▸ Cards" (`WortschatzHubSections.swift:288`) | "Karten · Flashcards" |
| Job prep | "Job prep" (tile/screen), "Job Prep" (Mac), "Job Postings"/"Job postings" | "Beruf · Job prep" |
| Homework | "Hausaufgabe · Homework", "Do the exercises here", Worksheet* in code | "Übungen" |
| Schreiben | the journal/essay room; the Schreibblatt hub's first section header "Schreiben" (`SchreibblattHubView.swift:119`); the card write face ("Karten schreiben"); Settings ▸ Developer "Schreiben · Handwriting" | docs folder "Schreiben & Zeichnen" holds three rooms |
| Fortschritt | Home level card screen; Grammar segment (different content) | "Fortschritt · Progress" = Home's |
| Perfekt | row "Perfekt Verbs" → screen "A1 Past Tense"; Verben room "Perfekt · Lektion" | "Perfekt" under Artikel, Verben & Englisch |
| Batch | tile "Batch" → "Batch Queue" | under Karten ▸ Eigene Decks |
| Endings table | "Die Endungstabelle · The endings table" and "Artikel & Endungen · The tables" | |
| Grundform glyphs | Speaking "◐" = Zeichnen "◐"; Spiele "◧" = Job prep "◧" (`ActivityCategoryTile.swift:73-75`, `ZeichnenTile.swift:16`, `JobPrepTile.swift:18`) | |

### 4.3 Docs-site "rooms" vs app labels

Docs feature order (`docs-site/content/docs/features/meta.json`): Karten · Grammatik · Lesen · Sprechen ·
Schreiben (& Zeichnen) · Tastatur · Hören · Spiele · Beruf · Deutschkurs · Fortschritt.

| Docs room (title) | App label |
|---|---|
| Karten · Flashcards (folder: index, schreiben, decks) | Vocabulary tile + Library ▸ Decks + Batch |
| Grammatik · Grammar ("Die vier Fälle") | Grammar tab / "Grammatik · Grammar" |
| Lesen · Reading | Reading |
| Sprechen · Speaking (includes Phrasen) | Speaking + Phrasen tiles |
| Schreiben & Zeichnen (Schreiben, Schreibblatt, Zeichnen) | three separate wide cards |
| Tastatur & Schreibhilfe | Settings ▸ Tastatur only |
| Hören · Listening (incl. songs) | Hören |
| Spiele · Games | Spiele |
| Beruf · Job prep | Job prep |
| Deutschkurs · Your German class (+ Übungen) | Deutschkurs |
| Fortschritt · Progress | For You level card |

The docs home names the 13 tiles and calls each a "room" (`docs-site/content/docs/index.mdx:19-22`); the
app uses "room" only in code comments.

---

## 5. Content ("my stuff") vs activities ("things to do")

| Saved content | Model | Where it lives (all doors) | In Library? |
|---|---|---|---|
| Flashcard decks (generated, phrase, chat, paper, story, job, class, document, song kinds) | `SavedDeck` where `kind.isBrowsableContent` (`M/DeckKind.swift:54-58`) | Library ▸ Decks; course ▸ Decks / Kursdecks; Job prep ▸ Job decks | yes |
| Goethe / past-tense / grammar / verb-prep SRS decks | `SavedDeck` non-browsable kinds | inside Wortschatz, Perfekt, Präpositionen only | no (by design) |
| Chats, interviews | `ChatConversation` | Speaking list; Library ▸ Chats; Job prep ▸ Past interviews | yes |
| Phrases | phrase model | 5 doors (§3) | yes |
| Stories | `StudyStory` | Reading; Library ▸ Reading; Hören gist picker | yes (Reading) |
| Papers, links, photo scans | `StudyPaper` (scan = `photo://` URL, `PhotoScanListView.swift:265`) | Reading; Library ▸ Reading | yes |
| Job postings, résumé | `JobPosting`; résumé | Job prep; Library ▸ Reading (postings only) | postings only |
| Songs | song model | Hören; Library ▸ Reading | yes |
| Courses, class entries | `ClassCourse`, `ClassEntry` | Deutschkurs only | no |
| Handouts / worksheets | `ClassMaterial` | Deutschkurs; Library ▸ Reading ▸ Class Handouts (read only) | handouts only |
| Journal entries & essays | `JournalEntry` | Schreiben ▸ Zuletzt / Alle Einträge | **no** |
| Schreibblatt sheets | sheet model | Schreibblatt hub | **no** |
| Drawings | `WordArtwork` | Zeichnen ▸ Weitermalen / Bildermappe | **no** |
| Hören rounds | `HoerenRound` | Hören ▸ Zuletzt / Statistik | no |
| Grammar rounds | `KasusRound`, etc. | Grammar ▸ Fortschritt ▸ Verlauf; unit ▸ Deine Runden | no |
| Coach memory | `LearnerProfile` | Settings ▸ Conversation ▸ Coach's Notes | no |
| Placement attempts | store | Settings ▸ Gamification ▸ Your checks; Pyramid | no |
| Batch jobs | queue | Batch Queue | no |

Activities ("things to do"): Home category pages and wide cards, the Grammar hub, Up Next. Several
screens mix both: Job prep, Deutschkurs, Schreiben, Hören, Zeichnen, Schreibblatt each hold both actions
and saved items. Library's own header says it is "Purely browse/manage; launching new activities lives on
the Home hub" (`UnifiedLibraryView.swift:5-7`), yet Library ▸ Reading reaches **New Story**, **+ job ad**,
**+ song**, and Library ▸ Phrases has **+ phrase**; only Chats has its create actions removed.

---

## 6. Pain points provable from code

### 6.1 Counts

- Tabs: 4. Home All Activities entries: **13** (7 tiles in a 2-column grid = 4 rows with Batch alone,
  + 6 wide cards). Code comments still say "six-tile"/"3×2" (`HomeHubView.swift:7, 43, 120`;
  `ActivityCategoryTile.swift:14`).
- Above the fold on iPhone: 6 tiles; Batch and all 6 wide cards need a scroll (`home-01-all-activities.jpg`).
- Rows per category page: Vocabulary 4, Reading 3, Spiele 3; Grammar, Speaking, Phrasen, Batch push
  their tool directly (`ActivityCategoryView.swift:46-70`).
- Wide-card hubs' first sections: Job prep 4, Deutschkurs ~5 sections, Schreibblatt 1 (+lists), Zeichnen 3,
  Schreiben 3, Hören 3 + Songs.
- Grammar Üben: 1 hero + 0–1 mix-up + 5 units + 4 areas + 2 lookup = 12–13 rows.
- Library: 4 segments; Reading segment 6 rows.
- Settings: 16 panes + Rate link (App Store build), 5 groups.
- Mac sidebar: 13 places; iOS Home-reachable rooms missing there: 2.
- Up Next intents: 16 (`TodayPlanner.swift:6-39`).
- Distinct top-level destinations a learner can reach in one tap from a tab root (iPhone): Home 13 +
  For You items (level card, pyramid, calendar, recap, Up Next rows) + Grammar 12–13 + Library 4 segments
  (+6 Reading rows) + Settings 16 ≈ **50**.

### 6.2 Depth > 3 (taps from tab root, excluding Home's segment tap)

- Homework/Übungen: Deutschkurs ▸ course ▸ handout ▸ Do the exercises here ▸ setup ▸ worksheet (5).
- Schreibblatt new sheet: hub ▸ Neues Blatt ▸ Wörter wählen ▸ setup ▸ make (4).
- Short story: Reading ▸ Read a Short Story ▸ New Story ▸ Generate (4); same via Library.
- Perfekt Verbs: Vocabulary ▸ Wortschatz ▸ Perfekt Verbs ▸ start (4).
- Der · Die · Das via Wortschatz (4) or via a case unit (4).
- Stammtisch: Speaking ▸ New Conversation ▸ toggle ▸ Start (4).
- Essay check: Schreiben ▸ Neuer Aufsatz ▸ prompt ▸ check (4).
- Atelier / Malen nach Zahlen: Zeichnen ▸ row ▸ word ▸ picture/start (4).
- Fix your sentences: Settings tab ▸ Conversation ▸ Coach's Notes ▸ row (4 incl. tab).
- Pyramid ▸ coach ▸ Coach's Notes ▸ Fix your sentences (4 from For You).

### 6.3 Dead ends

- Library ▸ Chats when empty says "Tap “New Conversation” to start" (`ConversationListView.swift:56-62`) but
  Library hides that button (`showsCreateActions: false`, `UnifiedLibraryView.swift:54`).
- Library ▸ Reading ▸ Class Handouts when empty: text "Add one from Home ▸ Deutschkurs" with no link or
  action (`ClassMaterialListView.swift:16-20`); Deutschkurs is under All Activities, not on Home's default view.
- Hören ▸ Worum geht's? with no stories: "Make a story in Stories first" with no link
  (`HoerenHubView.swift:102-104`).
- Mac sidebar: no way to Schreibblatt/Zeichnen without switching layout.
- Gamification off → Fortschritt, Dein Weg, badges, conversation quality, the Lernpyramide teaser are all
  unreachable (single entry `HomeHubView.swift:87-89`).

### 6.4 Hidden behind segment controls / toggles

- Home: everything in All Activities (13 entries) is behind the "All Activities" segment; For You is the
  default (`HomeHubView.swift:31`). On Mac sidebar there is no segment at all.
- Up Next is the last section of For You in the default `classic` layout (`HomeHubView.swift:93-95`,
  `HomeLayout.swift:17-18`); `UI_POLISH.md` Phase 8a measured it "about three screens down".
- Grammar: grammar progress and Verlauf behind "Fortschritt" (`GrammarHubView.swift:64-72`).
- Präpositionen: Verb track content behind the track segment (`PrepositionHubSections.swift:44`).
- Library: Chats/Reading/Phrases behind the nav-bar segment, reset to Decks each launch.
- Conversation types (Scenario, Interview) behind a picker; Stammtisch behind a toggle in the setup sheet.

### 6.5 For You vs All Activities

For You never links to any category tile or wide card. It reaches activities only through Up Next
intents (16 kinds, §2.1) and the progress screens. Rooms with no Up Next intent at all: Reading (papers,
scans), Phrasen, Spiele, Batch, Job prep, Schreibblatt, Zeichnen, Songs; Hören only through Hör-Check.
Conversely, three screens exist only in Up Next (Förderplan, Hör-Check, Worksheet redo).

### 6.6 Settings that gate visibility

| Key | Effect | Where |
|---|---|---|
| `home.showAllActivities` | For You vs the 13-entry hub | `HomeHubView.swift:31` |
| `home.layout` (`classic`/`nextFirst`/`weekStrip`, prototype) | Up Next position, compact streak | `HomeLayout.swift:16-33`, `HomeHubView.swift:84-95` |
| `gamificationEnabled` | whole Fortschritt section on For You | `HomeHubView.swift:87` |
| `gamificationPyramidEnabled` | pyramid teaser, Fortschritt ▸ Der Weg | `LevelCardSection.swift:61`, `FortschrittView.swift:59` |
| `gamificationBadgesEnabled` | badges in Fortschritt | `FortschrittView.swift:55` |
| `grammar.showProgress` | Üben vs Fortschritt | `GrammarHubView.swift:48` |
| `mac.navigationStyle` | sidebar vs tab bar | `MacNavigator.swift:5-9` |
| `kasus.aiStories` (developer) | „Neue Geschichte (KI)“ on units | `DeveloperSettingsView.swift:141-144` |
| data-driven | Mix decks (≥2 decks), Verwechslungs-Paar, filters (>1 item), Pyramid conversation row, Library deck "Course" swipe (needs a course) | `UnifiedLibraryView.swift:111, 184`; `GrammarHubView.swift:224` |
| `ScreenshotSeeding.isAvailable` | Developer pane | `SettingsPane.swift:11` |

### 6.7 Other provable inconsistencies

- Mac ⌘0 is bound to four places (`MacNavigator.swift:87-90`).
- Library tab is the only tab whose reselect doesn't pop and whose segment isn't persisted.
- "New Story" is a push (`StoryListView.swift:49-53`); "New Conversation", new phrase, new job ad, new song
  and Log a class are sheets; "Neues Blatt" is a `navigationDestination` push.
- Grammar hub copies: Pyramid pushes its own `GrammarHubView`, so its Üben/Fortschritt state and scroll
  differ from the tab's (the hub's header comment acknowledges this, `GrammarHubView.swift:5-7`).

---

## Observations (short)

- The Home hub carries 13 entries in two visual tiers (tiles vs wide cards) with no stated rule; on the Mac
  the same split becomes Practice vs Goals and drops two rooms.
- Library is described in code as browse-only but in practice is a second launcher for Reading,
  Songs, Job postings and Phrases, while journal, sheets, drawings and courses never appear there.
- Several features have one hard-to-find door (Cloze, Perfekt, story reading progress, Förderplan,
  Hör-Check, Stammtisch), and the progress area disappears entirely with Gamification off.
- Naming mixes German and English at the same level (7 EN / 6 DE on Home) and uses several names for
  phrases, stories, papers, flashcards and "Schreiben".
- iPad has no layout of its own; Android differs from iOS in what each category page holds.
