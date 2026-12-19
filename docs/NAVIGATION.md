# Navigation: Heute · Üben · Grammatik · Meins · Settings

Plan and status for the navigation redesign (branch `nav-redesign`, worktree
`~/ws/die-kartei-nav-redesign`). The why, the problem list and the option boards are in
`docs/navigation/NAVIGATION_AUDIT.md` (option B), the code facts in `docs/navigation/inventory.md`.

## Kyle's decisions (2026-12-07)

1. Go straight to option B on this branch, with the quick fixes. The old navigation stays one switch
   away (Settings ▸ Appearance ▸ Navigation: Neu / Klassisch) until the branch merges; the switch and
   the classic code are removed once Kyle has used the new one.
2. Grammatik stays its own tab.
3. Settings stays a tab. So the bar is five: **Heute · Üben · Grammatik · Meins · Settings**.
4. Labels: a setting for the language of UI labels, app-wide: **Beide** (today's "Deutsch · English",
   default), **Deutsch**, **English**. Kyle knows this is a big sweep; it is its own phase.
5. Android on this branch, checked on the emulator and Kyle's Pixel before merging.
6. App Store screenshots: raw captures here, Kyle lays them out in Affinity (file not on the Mac mini yet).
   Docs-site screens that show Home/Library are retaken on this branch, so they merge together.

Decided by the agent (change by message):
- **Search** lives in Üben (`.searchable`: every exercise by German/English name and synonyms, plus
  your things). With Settings as a tab there is no room for a sixth search tab on iPhone.
- **Tab labels by mode:** Beide and Deutsch show German (Heute, Üben, Grammatik, Meins,
  Einstellungen); English shows Today, Practice, Grammar, Library, Settings. Screen titles show both in
  Beide ("Hören" large, "Listening" small).
- **Heute's plan** = today's Up Next intents (`TodayView` logic) capped at 3–5, plus one rotating
  skill slot. No new generator.

## Kyle's answers to the open questions (2026-12-19, phone board)

From https://questions.diekartei.app/b/nav-redesign (all 26 answered). "Default" = the app already does it; changes are listed with the follow-up that takes them.

- **1. Settings in the sidebar's top group**: Tabs into sections (Settings last, one-item sections) → **W1** — **built** (nav-followups)
- **2. Search stays inside Üben**: default — Search inside Üben (current default)
- **3. Plan tick when started, not finished**: default — Tick when started (current default)
- **4. Four rows in the plan**: default — 4 rows (current default) *Note:* I am fine with having 4 rows, but I want to enhance the goal selection for users in this app. For example, I am using and creating this app to prepare for German IT job interviews, and one of the exercises I am over indexing on is vocab. I am especially finding the iPad exercises with writing German IT vocab words with my Apple Pencil helpful to reinforce learning this vocab. the grammar exercises are important to me too, but I am a bit more ok with not focusing on them as much. but I want to setup this app to have a richer "goal" selection. maybe could have something in the onboarding to help identify the users goals, but some other goals I could see from people using this app are: learning basic from a beginner standpoint, trying to learn German for a specific industry (like me with IT), trying to learn basic German for traveling and ordering food from markets, restaurants, coffeeshops, etc, preparing for a formal exam (Goethe, etc), practicing German "for fun", learning German as a second or third language. and any other potential goals you can think of, but depending what a user selects for their goal this goal section should reflect that. Should also be able to adjust your goal after you pick one. → **goals research**
- **5. Pins stay on this device**: Sync pins through iCloud (more work) → **W1** — **built** (nav-followups)
- **6. Segments: Lernen · Statistik**: default — Lernen · Statistik (current default)
- **7. Badges on Meins and Settings**: default — Fine as is (current default)
- **8. Weiter = newest item, not a saved spot**: Resume the exact spot (line, page): more work *Note:* I know it is more work, but makes the app seem higher quality. → **W1** — **built** (nav-followups)
- **9. App opens on the last tab**: default — Last tab used (current default) *Note:* yeah this would be a good upgrade. then also if you're on a page that needs a model it loads the model in the background as you're going too. I've had the app crash on me a bit, so it would be nice to have it open where I left off instead of the homepage. → **W1 (+ crash research)** — **built** (nav-followups; crash research separate)
- **10. Tutor card is a one-line row**: default — Fine as is (current default)
- **11. Quick fixes also in Klassisch**: default — Fine as is (current default)
- **14. German word for the streak**: default — Deine Serie (current default) *Note:* I think I had some spike at some point to look into changing the subtitles across the app to be in German, in English, or both (how it is now), but.. I am not sure how far along I go with that and that is a bit uplift too.
- **15. Settings rows in Beide**: default — English rows in Beide (current default)
- **16. Translate English-only labels?**: Do a translation pass → **later (translation pass)**
- **17. Some labels switch on next redraw**: Full refresh on change (tabs go back to their start) → **W1** — **built** (nav-followups)
- **18. German-only values in English mode**: default — Fine as is (current default)
- **19. What stays unswept**: default — Fine as is (current default)
- **20. A test could read the wrong mode**: default — Fine as is (current default)
- **21. Android tab labels at 11 sp**: default — 11 sp, keep Einstellungen (current default)
- **22. Android titles on one line**: default — Fine as is (current default)
- **23. Android-only exercises stay**: I'd like to bring these to iOS + MacOS too. there should be no android / iOS only features. → **parity**
- **24. Perfekt-Verben on Android**: same answer as above. there should be no platform specific features. → **parity**
- **25. Stammtisch on Android**: I want the platforms to match in their UX. whichever one has a better UX you can bring to both. → **parity**
- **26. Android label helpers (dev note)**: default — Fine as is (current default) *Note:* I am a bit confused at this question, but like I said above I want both platforms to match
- **27. No Weiter in Wortschatz on Android**: want iOS and android to match so if we have to bring this over we can. → **parity**
- **28. Weiter button colours in dark mode**: default — Keep Material's colours (current default) *Note:* I'm fine with themes being slightly different on each device.

Standing rule from 23–27: **no platform-only features**. iOS/iPad/Mac and Android get the same features and the same UX (bring the better flow to both); only theme details may differ per platform.

## Phases

| # | What | Who | Status |
|---|---|---|---|
| 1 | iOS/iPad/Mac shell + Heute, Üben, Meins, room template, quick fixes, label setting applied to the navigation | build agent | built, awaiting Kyle |
| 2 | Label setting swept through the rest of the app (~820 literal "X · Y" strings in ~210 files) | build agent | built, awaiting Kyle (branch `nav-labels`, merged) |
| 3 | Android: same tabs and screens (plain bottom bar, no sidebar), emulator + Pixel | build agent | built, awaiting Kyle (branch `nav-android`, merged) |
| 4 | Docs site: every shot and path that shows Home/Library/All Activities/For You; App Store raw captures (iPhone 6.9", iPad 13", Mac) | agent + Kyle (Affinity) | docs done on branch; App Store raws in ~/ws/kartei-appstore-raw/2026-12-nav (Kyle: Affinity; iPad portrait only, no Mac) |
| W1 | Follow-ups from Kyle's answers: sidebar sections (1), pins sync (5), Weiter at the exact spot (8), reopen the last screen + tutor preload (9), full refresh on a label change (17) | build agent | built, awaiting Kyle (branch `nav-followups`) |
| 5 | Kyle tries the TestFlight build; remove the classic switch; merge to main | Kyle, then agent | — |

## Target structure

- **Heute · Today**: week strip + streak count, "Dein Plan" (3–5 Up Next items with minutes, a
  check when done, one Weiter button), Zuletzt (recent items across kinds), a small Fortschritt row
  (level/XP → Fortschritt, pyramid). Tutor/model nudges stay as a compact card when relevant.
- **Üben · Practice**: every exercise grouped by skill: Wortschatz, Lesen, Hören, Sprechen,
  Schreiben, Spiele, then Ziele (Deutschkurs, Beruf). Chips jump to a section; each section shows its
  main tiles and "Alle ›" opens the room. Grammatik is a tab, so it isn't repeated here beyond one
  "Grammatik ›" link row. Batch lives under Wortschatz (it builds decks).
- **Meins · Library**: everything the learner made or saved, one list of kinds with counts (Decks,
  Gespräche, Phrasen, Geschichten, Lieder, Texte & Scans, Tagebuch, Schreibblätter, Bildermappe,
  Kurs-Handouts, Stellenanzeigen), pinned items, a recent feed, and one "+" menu for everything you
  can add. Empty kinds hide.
- **Rooms** follow one layout: Starten → Weiter → Deine … → Mehr.
- **iPad/Mac**: `TabView` + `TabSection` + `.sidebarAdaptable` shows the tree as a sidebar.

## Quick fixes (from the audit, all in phase 1)

- Single-door features get a door in their room: Fix your sentences / Coach's Notes (Sprechen),
  Stammtisch (Sprechen row), Perfekt Verbs (Grammatik ▸ Verben and Wortschatz), Hör-Check (Hören),
  Förderplan (Fortschritt), worksheet redo (Deutschkurs), story reading progress (Lesen ▸ Mehr),
  `.kartei` import (Meins "+").
- Gamification off hides decorations (XP, badges), never a screen's only door.
- Dead ends: empty Chats, Class Handouts and Worum geht's? get a working button.
- One name per thing (Phrasen, Fortschritt, Schreiben, "Create" vs "Generate Flashcards").
- Mac: Schreibblatt and Zeichnen in the sidebar, no duplicate ⌘ shortcuts.
- Tabs remember their place consistently (Meins included).

## Settings keys and debug arguments

| Key | Values (default first) | Where |
|---|---|---|
| `nav.layout` | `rooms` (Neu) · `classic` (Klassisch) | Settings ▸ Appearance ▸ Navigation. `NavLayout` |
| `ui.labelLanguage` | `both` (Beide) · `german` (Deutsch) · `english` | Settings ▸ Appearance ▸ Beschriftungen · Labels. `LabelLanguage` |
| `nav.selectedTab` | `heute` · `ueben` · `grammatik` · `meins` · `settings` · `room:<room>` · `kind:<kind>` | the rooms layout's tab, remembered across launches (`NavTab.rawValue`) |
| `meins.pins` | `kind:uuid` lines, newest first, max 12 | Meins ▸ long-press ▸ Anheften. Synced through iCloud on iOS/Mac (`MeinsPinsSyncDocument`); on Android this device only |
| `meins.pins.meta` | JSON: `setAt` + `pinnedAt` per key | what the pin sync merges by (`MeinsPins.Meta`), written with every pin change (`MeinsPinsStore`) |
| `nav.resumePoints` | JSON list of `ResumePoint` (key, offset, fraction, index, updatedAt), newest first, max 40 | where each story / text / song / Schreibblatt sheet was left; a room's Weiter. This device only |
| `nav.restorePaths` | JSON `{tab: [step]}` (`room:hoeren`, `feature:diktat`, `kind:lieder`, `item:geschichten:<uuid>`) | each tab's trail of restorable screens (`NavTrailTracker`) |
| `nav.restorePending` | Bool | set while a launch restore hasn't settled (8 s); found set at launch = no restore that once |
| (no key) previous session's end | read once per launch (`LaunchSession`): "Closed while in use" from the memory log's session marker, or a tutor load the app died in | the launch after such an end opens the tab's root and loads no tutor ahead that session (`NavRestore.launchPlan`) |
| `nav.restoreScreens` | `true` · `false` | Settings ▸ Appearance ▸ Reopen where you left off |
| `tutor.preloadOnScreens` | `true` · `false` | Settings ▸ Appearance ▸ Load the tutor ahead (`TutorPreloadRule`) |
| `nav.newTags.seen` | comma-separated feature ids | a NEU tag goes once its feature has been opened (`NewTags`) |
| `heute.done` | JSON: today's day stamp + checked rows | Heute ▸ Dein Plan. A row is checked when started from the plan; the log resets each day (`HeuteDoneLog`) |

DEBUG launch arguments (rooms layout; launch once with `-screenshots.debugFill 1` on a fresh sim for
demo data, then wait ~3 s for the streak celebration):

| Argument | Opens |
|---|---|
| `-nav.debugTab heute\|ueben\|grammatik\|meins\|settings` | that tab (also a room name such as `hoeren`, or `kind:decks`; on iPhone these fall back to their tab) |
| `-nav.debugRoom hoeren\|sprechen\|lesen\|schreiben\|wortschatz\|spiele\|deutschkurs\|beruf` | Üben with that room pushed (use with `-nav.debugTab ueben`) |
| `-nav.debugUebenSection <room>` | Üben scrolled to that section |
| `-nav.debugSearch <text>` | Üben searching for the text (`dictation`, `homework`) |
| `-nav.debugPlusMenu 1` | Meins with its "+" choices up (as a sheet; a Menu can't be opened by code) |
| `-nav.debugPin 1` | Meins with its two newest items pinned |
| `-nav.debugSettings appearance` | Settings ▸ Appearance (the two switches) |
| `-nav.layout classic`, `-ui.labelLanguage english\|german` | the settings themselves, for one launch |
| `-classNotes.debugSeed 1 -classNotes.intro.seen 1` | demo courses with open homework, past the Deutschkurs intro (for the Deutschkurs room) |
| `-nav.debugLabelSwitch english\|german\|both` | ~3 s after launch, switches the label language as the picker would (writes the real key): the full refresh, back on Appearance when launched with `-nav.debugTab settings -nav.debugSettings appearance` |
| `-nav.debugResume <points>` | records a resume point that far down the room's newest reader (with `-nav.debugTab ueben -nav.debugRoom lesen`), so the Weiter row shows "Weiter bei 50 %" |
| `-nav.debugOpenWeiter 1` | the pushed room's Weiter row opens by itself, at its spot |
| `-nav.restorePending 1` | the launch acts as if the last restore never settled: the tab opens at its root (crash guard) |
| `-nav.debugClosedInUse 1` | the launch acts as if the last session was killed on screen: the tab's root, no tutor preload this session (logs `[launch]` / `[restore] launch plan`). Real path on the sim: `simctl terminate` while the app is in front; leave to another app first for a normal end |
| `-nav.restoreScreens 0`, `-tutor.preloadOnScreens 0` | the two switches, off for one launch. Any `-nav.debug…` screenshot argument skips the launch restore on its own |

### Phase 1 build notes

- Shell: `App/RoomsShell.swift` (TabView + Tab + TabSection + `.sidebarAdaptable`). ContentView picks
  it or the untouched classic `tabShell` from `nav.layout`. Regular width (iPad, Mac tab-bar style)
  shows the tree (Räume, Ziele, Meins kinds); compact width (iPhone, iPad split view) builds only the
  five tabs, so there is never a "More" tab. The iPad sidebar is opened once per launch
  (`SidebarOpener`, a UIKit hook on the tab bar controller). Re-tapping any tab pops it to its root;
  switching tabs keeps each tab's stack (`NavTab.popsToRootOnReselect`).
- Old NavBar behaviours: generating pulse → `•` badge on Meins (where the deck lands); tutor download →
  an `NN%` badge on Settings; `DeckPicturesPill` → `.tabViewBottomAccessory(isEnabled:)`; Pencil drawing
  mode → `.hidesNavBar()` also applies `.toolbar(.hidden, for: .tabBar)` inside the rooms shell
  (`shellTabKey` environment); the ActivityRouter cover, SettingsRouter deep links (new route
  `.appearance`) and the celebration overlay hang off ContentView as before.
- Mac: the sidebar style keeps `MacSidebarShell` (lower risk than moving the Mac onto TabView) with a
  rooms tree when `nav.layout` is `rooms` (`MacRoomsSidebar`): Heute, Üben, Grammatik; Üben ▸ the six
  skills; Ziele ▸ Deutschkurs, Beruf; Meins ▸ kinds; Settings stays the ⌘, window. Go menu: ⌘1–⌘4 the
  tabs, ⌘5–⌘9 the first five skills. The classic Mac sidebar now has Schreibblatt and Zeichnen and one
  key per place (⌘1–⌘9, ⌘0 Library; `NavShortcuts`). The Mac's tab-bar style shows `RoomsShell`.
- Screens (`Features/Navigation/`): `HeuteView`, `UebenView` (+ search), `MeinsView` ("+" menu, pins,
  `.kartei` import), `RoomView` (skill rooms: Starten → Weiter → Deine … → Mehr), `FeatureDestination`
  (feature id / room / kind / item / "+" choice → the existing screen), `NavigationSupport` (NavServices
  environment, NEU tag, tiles, `startsOnce`), `MeinsStore` (SwiftData counts and feed).
- Pure, shared with Android (`DieKarteiCore/core_files.txt`): `LabelLanguage.swift`,
  `NavigationModel.swift`, `FeatureCatalog.swift`, `HeutePlan.swift`. Tests:
  `german-ai-flashcardsTests/Navigation/NavigationRedesignTests.swift` (8 suites, 38 tests).
- Heute's plan reuses `TodaySection` (new style `.heute`): the planner and every launcher are
  unchanged; `HeutePlan` caps it to 4 rows (3 recommendations + the rotating skill, clamped 3–5) and
  keeps checked rows for the day. Rotation by day of year: Hören, Lieder, Schreiben, Sprechen, Lesen,
  Spiele, Schreibblatt, skipping a skill the plan already covers (a chat covers Sprechen).
- Deutschkurs and Beruf keep their hubs: Deutschkurs puts open homework first (its hero), then a new
  Wiederholen · Review section for worksheets due again; Beruf was already in room order.
- Quick fixes, both layouts: Hör-Check row in Hören; Stammtisch (opens the setup with Stammtisch on),
  Satz verbessern (Coach's Notes), Aufsatz prüfen (opens the prompts), Lieder and Perfekt-Verben as
  Üben tiles; Perfekt-Verben also in Grammatik ▸ Verben ▸ Mehr dazu; Lesefortschritt in Lesen ▸ Mehr;
  Förderplan in Fortschritt while a plan runs; `.kartei` import in Meins "+". Gamification off hides the
  level card, XP and badges only: classic Home shows a plain Fortschritt row, and Fortschritt keeps
  Der Weg's Gespräche row and Dein Weg. Dead ends: empty chats get a New Conversation button (Library
  too), empty Class Handouts open Deutschkurs, Worum geht's? without stories opens Geschichten. One
  name per thing: Phrasen, Gespräche, Deck erstellen, Geschichten, Texte & Links, Foto scannen,
  Karten-Paare, Perfekt-Verben; Grammatik's segments are Lernen · Statistik (not Üben · Fortschritt);
  the Schreibblatt hub's first section is Starten (not Schreiben). This Week and the Monatsbericht show
  in Fortschritt in the rooms layout.

### Label language: the API (final, phase 2)

The API is documented at the top of `Features/Navigation/LabelLanguage.swift`. Beide renders every
label byte for byte as before; Deutsch shows the German half, English the English half (a lowercase
gloss gets a capital: "Bei null · from zero" → "From zero"; `BilingualLabel.standalone`).

| Where | Write |
|---|---|
| A view's text | `BiText("Zuletzt · Recent")` or `BiText("Zuletzt", "Recent")` (live: re-renders when the setting changes) |
| Controls | `Button(bi: "Prüfen · Check") {…}`, `Label(bi: "…", systemImage:)`, `Toggle(bi:isOn:)`, `Picker(bi:selection:)`, `Menu(bi:)`, `Section(bi:)`, `NavigationLink(bi:)`, `DisclosureGroup(bi:)` |
| Titles, headers | `.biNavigationTitle("A · B")`, `BiSectionHeader("A · B")`, `BiTitle("A", "B")` (German large, English small in Beide) |
| A String anywhere on iOS/Mac (custom row components, alerts, accessibility, placeholders, ternaries) | `String.bi("A · B")` / `String.bi(de, en)` (reads the stored mode when called; nonisolated) |
| Views Android compiles too (`shared_views.txt`) and core files (`core_files.txt`) | `Text(verbatim: BilingualLabel.text("A · B"))`, `BilingualLabel.text(de:en:)`: Foundation only |
| A count or value on both halves | `BilingualLabel.choose(both: "Paare · Pairs 12", de: "Paare 12", en: "Pairs 12")`, or `BiText(both:de:en:)` |
| Interpolated pairs | `"\(x.germanTitle) · \(x.englishTitle)"` → `BilingualLabel.text(de: x.germanTitle, en: x.englishTitle)` |
| Tight single words (tabs, chips) | `BilingualLabel.single(de:en:mode:)` |
| An English-only label that gets a German name in Deutsch | `BilingualLabel.choose(both: "Appearance", de: "Darstellung", en: "Appearance")` (Settings root does this) |

Rules: only UI chrome goes through it, never learning content (a word, a sentence, a card face, a
story title, the German forms of a table). A `static let` pair would freeze the mode at first use:
keep the literal and convert where it is shown (`KasusMnemonics`, `KasusExplainer.Group`), or make it
a computed `static var`. A German half that itself holds " · " (Der · Die · Das üben) goes through
`text(de:en:)`, never the literal split. Explanations written in English (captions, footers, the
English half when it explains rather than translates) stay as they are.

Lint: `python3 scripts/label_pairs_lint.py` lists raw `"Deutsch · English"` literals that bypass the
helper; the ones left on purpose are in `docs/navigation/label_allowlist.txt` (`path|literal`, grouped
by reason). Exit 1 on a new one. Not wired into any hook; run it after adding UI text.

### Phase 2 build notes

- Swept with `BiText`/`Button(bi:)`/… on iOS-only files and `BilingualLabel.text` on the shared and
  core ones (Android compiles them; no SwiftUI-only helper there). ~720 pairs in 186 app files:
  666 literal pairs mechanically, 28 interpolated German/English pairs, ~25 by hand (counts on both
  halves, `static let`s, the write face's cue lines, the Settings root). Every converted literal was
  checked to render byte-identical in Beide.
- Settings root: Beide and English unchanged (English row names, "Tastatur · Keyboard"); Deutsch shows
  German row and group names (Darstellung, Erinnerungen, Stimme, Dein Niveau, Karteikarten, Gespräche,
  Geschichten, Modell & Downloads, Hilfe & Doku, Neu, Quellen & Dank, Feedback senden; Konto, Lernen,
  Modell, Über, Entwickler) and the header "Einstellungen" (`SettingsPane.title`, `Group.title`).
- Heute: the plan comes straight after the week strip; the tutor card is a one-line row under the plan
  (`ModelUpgradeNudge(compact: true)`: symbol, title, "See the teacher"; a running download still shows
  the full card with its bar). The streak heading follows the setting ("Deine Serie · Your Streak",
  "62 Tage" in Deutsch). "Dein Plan · Your plan · 24 min" is one line. Plan rows take the planner's own
  estimate from the subtitle ("Spaced repetition · ~4 min" → the row says 4 min, the line "Spaced
  repetition"; `HeutePlan.timedSubtitle`), so the two numbers no longer disagree.
- Tests: `LabelLanguageTests` (+ choose, the English capital, byte-identical Beide, a German half with
  a dot) and `HeutePlanTests.planRowsTakeThePlannersOwnMinutes`.

### Not swept (on purpose)

The full list with file paths is `docs/navigation/label_allowlist.txt`. In short:

- **Not a pair:** Der · Die · Das (a name), lists of forms or cases ("Formen · Sinn · Takt",
  "Nom 6 · Akk 11 · Dat 9", "Goethe-Zertifikat A1 · A2 · B1"), three-part lines.
- **German · German:** both halves German identity words ("Diktat · Wörter", "Hören · Fragen",
  "Perfekt · Lektion", "Deutsch verdecken · Abruf", "Tabelle 2 geschafft · Weiter", "Noch mal ·
  gemischt", "Lektion · Verstehen"), and the rule "Wohin? → Akkusativ · Wo? → Dativ" (learning content).
- **German word + a name/level:** "Wortschatz · Goethe", "Goethe · Wortlisten", "Quelle · IDS grammis",
  "Genitiv · B1", "Der Kasus-Check · with examples", "Schreibblatt · other sheets".
- **German label + English explanation** (switching would drop the explanation): "Aufdecken · Mark each
  word ✓ or ✗", "Gespickt · A peek before writing counts as ✗", "Spickzettel aus · Crib sheet off. The
  list button brings it back.", "Gefunden · Found: „…“ doesn't fit there. Now fix it." (Fehler drill),
  "Vorgewählt · Suggested: … Tap a rating to count it.", "Quellen · Sources: Einstellungen ▸ About ▸
  Sources.", "Tutor · prüfen means ask your teacher".
- **Content or data:** seeds and debug probes (ClassNotesDebugSeeder, ScreenshotDataSeeder,
  MacPictureInbox, InkProbe rows, Kasus Lab lines), stored deck names ("Schreiben · Nachgeschlagen"),
  the printed Schreibblatt/worksheet PDFs, coach notes ("Diktat · Endung (…)"), card faces and
  answers, the picture caption "Bild · Picture: <word>, <gloss>", deck topic names in the topic browser.
- **Codes, not pairs:** level labels "A2 · Elementary" (the code + its English name stays together).
- **English-only labels** (no German half today, e.g. "Start Review", "Card settings…", most Settings
  screens below the root) stay English in Deutsch mode: see open question 16.

### Follow-ups (nav-followups)

Branch `nav-followups` off `nav-redesign` (W1 in Kyle's answers above).

- **17 · Full refresh on a label change.** `ContentView.shell` is keyed on `ui.labelLanguage`
  (`.id(labelLanguage)`): every tab rebuilds at its first screen, so no label built as a String
  keeps the old language. Sheets, covers and overlays hang off ContentView above the shell and
  stay. A learner on the Settings tab lands back on Settings ▸ Appearance (`labelRefresh`, the
  `.appearance` route after 0.35 s); the Mac's sidebar style keeps Settings in its own window,
  which isn't rebuilt.
- **1 · Sidebar sections.** `NavSidebarSection` (core, pure) is the order: Heute · Today ▸ Heute;
  Üben · Practice ▸ Üben + the six skill rooms; Ziele ▸ Deutschkurs, Beruf; Grammatik ▸ Grammatik;
  Meins · Library ▸ Meins + its kinds with counts; Einstellungen ▸ Einstellungen (last). At
  regular width `RoomsShell` builds only sections (loose tabs would be listed above them); the
  five tabs keep `.automatic` visibility for the floating bar, rooms and kinds are hidden there.
  Compact width (iPhone, split view) builds the plain five tabs. The Mac's rooms sidebar, its
  icon rail and the Go menu take the same sections without Settings (`MacRoomsSidebar.sections`).
- **5 · Pins sync.** A sync document, `MeinsPinsSyncDocument` (kind `MeinsPins`,
  `Services/Sync/SyncDocuments.swift`; merge row in ICLOUD_SYNC.md): `pins` keyed by item →
  pinned-at (keyed three-way merge: pins from every device are kept, an unpin is honoured),
  `order` + `setAt` as one group (the newest change's order). `MeinsPins.resolve` (core) puts pins
  the winning order doesn't know first, newest first, cap 12. `MeinsPinsStore` writes
  `meins.pins` and `meins.pins.meta` together; pins from before this build travel with the
  oldest dates. Meins' footer says pins follow you with iCloud Sync on.
- **8 · Weiter at the exact spot.** `ResumePoint` (core, Foundation-only, `core_files.txt`):
  offset, share of the page, optional unit index, when it was left; `ResumePoints.weiter` picks the
  room's thing left most recently that still exists. Screens record on the way out and when the
  app leaves the foreground, and scroll back when opened with `\.resumeTarget`
  (`ResumeSupport.swift`): `.resumableScroll` on the story, text and song readers' Lists (the
  List's `UIScrollView` is found by frame, `ScrollViewLocator`: SwiftUI's `ScrollPosition` does
  not move a List; restore waits for the page to be long enough, else the same share after 1.6 s),
  `.pencilResume` on the Schreibblatt canvas (sheet space, `PencilBoard.sheetHeight`, refreshed
  every 4 s while writing). Weiter targets:

  | Room | Weiter opens | Status |
  |---|---|---|
  | Wortschatz | the paused deck at its card (`pausedAt`, existing); caption "Pausiert bei Karte 12" | done (caption new) |
  | Lesen | the story or text left last, at its spot ("Weiter bei 40 %") | done, checked on the sim |
  | Hören | the song left last, at its spot | done (same modifier; no song in the sim's demo data) |
  | Schreiben | the Schreibblatt sheet left last at its spot on the page (iPad canvas); else the newest journal entry (the editor, no scroll spot) | done, not checked (needs an iPad with a written sheet) |
  | Sprechen | the newest chat itself, at its newest message (`ConversationListView(opensConversation:)`) | done |
  | Spiele | — (rounds aren't saved mid-game) | not done |
  | Deutschkurs, Beruf | their own hubs, unchanged | not done |

  Meins rows for a Schreibblatt sheet or a chat now open that sheet / chat (was: the kind's list).
- **9 · Reopen where you left off.** Screens safe to rebuild mark themselves
  (`.navRestoreStep`): `RoomDestination`, `FeatureDestination`, `KindDestination`, and the story,
  song and text readers; tab roots `.navRestoreRoot()`. `NavTrailTracker` (core) keeps each tab's
  trail (push, pop back to a step, the sidebar's own room/kind tabs are roots, depth ≤ 5; the root
  that appears once under a restored path is ignored) in `nav.restorePaths`. At launch `RoomsShell`
  pushes the selected tab's trail by value (`NavigationStack(path:)` + `RestoreDestination`; all
  other pushes stay view-based links on top). A reader opens at its resume point. A gone thing
  cuts the trail there (`NavRestore.restorable`); covers, chats, Schreibblatt sheets and decks'
  players never join it, so a relaunch opens the list they came from. Crash guard:
  `nav.restorePending` is set while a restore is unproven (8 s); a launch that finds it set opens
  the tab's root that once. Checked on the sim: Lesen ▸ story at 900 pt → terminate → relaunch
  opens Üben ▸ Lesen ▸ the story at the same spot; `-nav.restorePending 1` opens Üben's root.
- **9 · Tutor preload.** `.preloadsTutor(model, service:)` on the story, text and song readers
  (their own tutor) and the chat list (the chat tutor): after 1.2 s on the screen it calls
  `loadModel` when `TutorPreloadRule` allows (switch on, on disk: never a download, not loaded or
  loading, nothing generating, no pictures in memory, fits the live budget, not Apple
  Intelligence). `loadModel` keeps its one-heavy-resident guards (docs/MEMORY.md). On the sim it
  logs `[preload] … skip (on disk false …)`: MLX doesn't run there; needs a device.
- Settings ▸ Appearance gets two switches under Navigation: Dort weitermachen · Reopen where you
  left off, Tutor vorladen · Load the tutor ahead (both on).
- Tests (`german-ai-flashcardsTests/Navigation/NavFollowupsTests.swift`): `NavSidebarSectionTests`,
  `MeinsPinsSyncTests` (merges through `SyncMerge` with the document's spec), `ResumePointTests`,
  `NavRestoreTests` (steps, trail, fallback, crash guard, the root under a restore, preload rule).
- Not on Android yet (standing rule: owed, see question 33): pins stay on the device, no resume
  points, no screen restore, no preload. The new core files compile there.

### Crash fixes (nav-followups, from docs/research/CRASHES-2026-12.md)

- **C · No restore + preload loop after a memory kill.** The 8-s guard only catches a restore that
  dies at once; a memory kill on a tutor screen can come minutes later. `NavRestore.launchPlan`
  (core, pure) takes the restore switch, the 8-s flag and the previous session's end
  (`PreviousSessionEnd`: closed while in use, a tutor load the app died in) and returns what to
  open (the saved trail or the tab's root), whether to drop the trail, and whether screens may
  preload the tutor this session. After a bad end: the tab's root once, the trail dropped, no
  preload for the whole session (`TutorPreloadRule.State.sessionAllows`); the existing
  interrupted-load note still shows (`MemoryPressureMonitor.noteInterruptedLoad`). The next launch
  restores as usual. An app/iOS update or a kill in the background doesn't count.
  `MemoryDiagnostics.previousSessionClosedInUse` is set in `beginSession()` from the marker it
  reads (appState "active", not ended cleanly, same version). Order: `LaunchSession.start()`
  (`Services/LaunchSession.swift`) runs `beginSession()` + `takeInterruptedLoad()` once per
  process; ContentView's launch task, the rooms shell's `restoreLastScreen` and the preload all
  call it, so the restore can't read the diagnostics before they're set (SwiftUI gives no order
  between the shell's `onAppear` and ContentView's `.task`). Checked on the sim (iPhone): story
  open → app to Settings → terminate → relaunch = `launch plan: lastTrail`, the story at its spot;
  story open → `simctl terminate` in front → relaunch = `closed in use true`, `launch plan: tabRoot
  … preload false`, Üben's root; the launch after = `lastTrail` again.
- **A · `0xdead10cc` (suspended holding a file lock, iPad).** `Services/BackgroundWork.swift`:
  `BackgroundWork.begin(name) → Token` / `run(name) { }` wrap `beginBackgroundTask` /
  `endBackgroundTask` (thread-safe; `UIApplication.shared` captured at launch by `install()` in
  the app delegate). A token ends exactly once, by `end()` or by the expiration handler. No-op on
  the Mac and in tests (no scheduler). Used by: the `.background` scene phase (memory release, the
  sync save + push, and the practice reminders' refresh, now awaited inside the task instead of a
  loose Task); `SyncManager.appWillResignActive` (also skips `save()` when nothing changed);
  `PracticeReminderService.refresh`; the model downloader's commits (`cache.storeFile` of a cached
  blob and of a finished partial, under swift-huggingface's flock) and the background session's
  `append(temporaryFile:)` (delegate callbacks, sweep).
- **D · mic-less simulator abort.** `SpeechRecognitionService.start` checks
  `AVAudioSession.isInputAvailable` (iOS) after activating the session and before
  `audioEngine.inputNode`; without input it shows "No microphone is available right now.".
  `teardownAudio` touches `inputNode` only when a tap was installed (`cancel()` runs on every
  screen exit).
- Tests: `NavFollowupsTests` ▸ launch plan (clean → trail + preload; killed in use / interrupted
  load → root, trail dropped, no preload; 8-s guard; switch off; one bad end costs one launch),
  `sessionAllows` in the preload rule; `BackgroundWorkTests` (begin/end paired, expiry ends once,
  no scheduler / no time = no-op, overlapping tasks); core `NavLaunchPlanTests`.
- Needs a device: a real memory kill with E4B on the iPad (the relaunch should open the room's
  root with the note, the next one restore), and the background-task fix (start a model download
  or edit a deck, Home, lock a minute, reopen: no cold launch, no new "Closed in the background"
  row in Settings ▸ Speicher; `asc testflight crashes list` shows no new `0xdead10cc`).

## Open questions

(numbered; agents append here instead of asking in chat)

Answer on your phone: https://questions.diekartei.app/b/nav-redesign (the ids match; 12 and 13 are
left off the board: 12 is done, see 19, and 13 is stale since the Pro Max App Store captures;
29–38 added from nav-followups, with sim shots).

1. **iPad sidebar order.** SwiftUI lists the five tabs first (Heute, Üben, Grammatik, Meins,
   Einstellungen), then the sections (Räume, Ziele, Meins kinds), so Settings sits in the top group
   rather than at the bottom as in board p4. Moving every tab into sections would fix the order but
   gives one-item sections. Kept the system order. **Built (nav-followups): every tab in a section,
   Settings last.**
2. **Search tab.** `Tab(role: .search)` was not added (not verified on the iPhone sim that 5 tabs +
   search shows no "More"); search lives in Üben's `.searchable`.
3. **Done checks.** A plan row is checked when the learner starts it from the plan (and stays checked
   for the day), not when the exercise is finished. A "finished" signal per intent is possible later.
4. **Plan length.** Capped at 4 (3 recommendations + the skill slot). 5 is one argument away
   (`HeutePlan.build(cap:)`).
5. **Pins** are kept on the device (`meins.pins`), not synced; syncing needs a record and a codec. **Built (nav-followups): synced through iCloud on iOS/Mac.**
6. **Grammatik segments** renamed Üben · Fortschritt → Lernen · Statistik, so "Üben" names only the tab
   and "Fortschritt" only the progress screen. OK, or other words?
7. **Generating pulse** is now a system badge "•" on Meins (red, not the old orange pulse), and the tutor
   download an "NN%" badge on Settings. The picture pill is the bottom accessory; its own capsule now
   sits inside the accessory's (not seen yet while a picture run was going).
8. **Weiter in a room** is the newest thing of that room's kinds (a paused deck in Wortschatz), not a
   saved position inside a story or song. **Built (nav-followups): the exact spot (resume points).**
9. **Tab on launch.** The rooms layout reopens the last tab (as Android does) rather than always Heute. **Built (nav-followups): the last screen inside it too, plus the tutor preload.**
10. **The tutor card** on Heute is the existing `ModelUpgradeNudge` at full size; a smaller variant
    would change a shared nudge.
11. **Quick fixes in Klassisch.** The doors, renames and dead-end buttons apply to both layouts; only
    the shell switch separates them. The classic shell code is unchanged.
12. **Not swept yet (phase 2):** headings inside existing screens are still literal ("Your Streak" on
    Heute's week strip, the Hören and Deutschkurs hub sections, Settings rows).
13. **iPhone sim used** was an iPhone 11 Pro (375 pt wide, the only one free); the layouts fit there, so
    the 6.9" phones have more room, but App Store captures (phase 4) need a Pro Max.
14. **Streak name.** The app had no German word for the streak, so Heute's heading is now „Deine Serie ·
    Your Streak“ in Beide (was „Your Streak“), „Deine Serie“ / „62 Tage“ in Deutsch. OK, or another word
    (Lernserie, Strähne)? (Phase 2.)
15. **Settings root in Beide** stays as it was (English row names, so Beide is unchanged); only Deutsch
    shows the German names (Darstellung, Erinnerungen, Konto …). Should Beide show German there too, as
    the tabs do (Einstellungen), or pairs like the rest of the app?
16. **English-only labels** (no German half today: „Start Review“, „Card settings…“, most screens under
    Settings, explanations) stay English in Deutsch mode. Phase 2 only switched existing pairs. Want a
    translation pass that gives those German names too (a bigger, word-by-word job)?
17. **Live vs next redraw.** `BiText`, `Button(bi:)` and the other controls follow the setting at once.
    Labels built as Strings (`String.bi`, `BilingualLabel.text`: custom row components, alerts, the
    views Android shares) take the new mode the next time their screen redraws, so a screen kept in
    another tab can show the old language until then. A root `.id(mode)` would refresh everything but
    pops every tab to its root. Leave as is? **Built (nav-followups): full refresh, back on Settings ▸ Appearance.**
18. **German-only values in English mode.** Segment and picker values that only exist in German (Alle /
    Phrasen / Neue Wörter on the card options, whose footer names them in German; the Schreibblatt
    picture size) stay German in English mode.
19. **Item 12 is done** (phase 2 swept the screens' headings, Hören and Deutschkurs sections and the
    Settings rows); the „Not swept (on purpose)“ list above names what stays.
20. **Tests and the stored mode.** `LabelLanguageTests.storedChoiceDefaultsToBoth` swaps
    `SharedDefaults.store` for a moment; many labels now read `LabelLanguage.current`, so a test that
    asserts a Beide string could in theory read English if it ran in that window on another thread. Not
    seen; if it ever flakes, give `LabelLanguage.current` an injectable override instead.
21. **Android tab labels** are 11 sp instead of Material's 12 sp: at 12 sp "Einstellungen" broke as
    "Einstellunge / n" on a 411 dp phone (five labels share the bar). Alternative: "Settings" in Beide
    too, or "Optionen". Kept the German word at 11 sp.
22. **Android titles** are one line, Material's large top bar: "Heute · Today" in Beide (iOS: "Heute"
    large with "Today" small under it). Rooms the same ("Hören · Listening").
23. **Android-only exercises** in the catalog's rooms: Satz prüfen (Sprechen) and Wortsuche (Spiele),
    which the classic Android Home lists and iOS doesn't have. Kept as Android extras (search finds
    them); the shared catalog is unchanged.
24. **Perfekt-Verben on Android** opens Android's haben/sein + Partizip drill (`PerfektView`, the same
    word list), not iOS's past-tense card deck (`PastTenseLevelView`, not ported).
25. **Stammtisch on Android** opens the chat setup with Stammtisch switched on (iOS opens the
    conversation list first).
26. **Android label helpers**: `DieKarteiAndroid/…/LabelLanguage+Android.swift` mirrors iOS's
    `LabelLanguage+SwiftUI.swift` API (BiText, BiSectionHeader, BiTitle, .biNavigationTitle,
    String.bi), so linked iOS views that phase 2 sweeps compile on Android unchanged. Don't add the iOS
    file to `shared_views.txt` (the names would clash); a helper phase 2 adds there needs its Android
    twin.
27. **Android Weiter in Wortschatz**: Android's decks have no paused state (iOS `pausedAt`), so the
    Wortschatz room shows no Weiter row on Android; the other rooms show their newest item.
28. **Android Weiter button in dark mode** uses Material's prominent colours (dark text on the light
    primary blue on the Pixel), softer than iOS's white-on-blue. Force white text, or keep Material's?
29. **One-item sidebar sections** (nav-followups) repeat the place's name: "Heute · Today" over
    Heute, "Grammatik · Grammar" over Grammatik, "Einstellungen · Settings" over Einstellungen. Keep, or
    other headers for those (e.g. Start / Lernen / App)?
30. **Weiter in Spiele, Deutschkurs and Beruf** has no exact spot: game rounds aren't saved mid-game,
    and the two goal rooms keep their own hubs. Save a game in progress, or fine?
31. **Chats and journal entries** resume as a whole: Weiter opens the newest chat at its newest
    message and the newest journal entry in its editor, not a scroll position. OK?
32. **Mac:** readers record their spot, but scrolling back is only built on iOS/iPad (the Mac's List
    isn't moved by SwiftUI's `ScrollPosition`; it needs the same AppKit lookup), and the Mac's sidebar
    style doesn't reopen the last screen (only the rooms tab-bar style does). Do the Mac next?
33. **Android parity** (standing rule, no platform-only features): pins sync, resume points, the
    screen restore and the tutor preload are iOS/Mac only so far; the pure parts are in the core
    already. Schedule with the next Android pass?
34. **What a relaunch reopens:** rooms, lists and the story / song / text readers. A deck's player,
    a Schreibblatt sheet, a chat and other exercises reopen on the list they were started from (and
    the Wortschatz Weiter still resumes a paused deck). Should a Schreibblatt sheet reopen too?
35. **Preload switches tutors** when a screen's tutor differs from the loaded one (a story's tutor
    vs the chat tutor): the loaded one is replaced, never stacked. Only preload when no tutor is
    loaded, or as built?
36. **Resume points stay on the device** (not synced): reading a story on the iPad doesn't move its
    Weiter spot on the iPhone. Sync them like the pins?
37. **Not checked on the simulator** (idb taps fail): the back button out of a restored screen, the
    iPad's floating tab bar with the sidebar folded, and the Schreibblatt scrolling back. Worth a look
    on the iPad. Seen since on the iPad Pro 13 sim (Settings ▸ Appearance shot): with the sidebar
    folded, the bar at the top lists the section names (Heute · Today, Üben · Practice, Ziele · Goals
    …), not the five tabs.
38. **After a crash: the tab's root once** (crash fix C above): after a session that was killed while
    on screen or died mid tutor load, the next launch opens the tab's first screen and loads no tutor
    ahead that session; the launch after reopens as usual. Keep, ask "Reopen where you were?"
    instead, or always reopen?

## Android notes (for phase 3)

- Shared and ready (`DieKarteiCore`): `LabelLanguage` + `BilingualLabel`; `NavLayout`, `NavTab` (labels
  per mode, the re-tap rule, raw values for `nav.selectedTab`), `NavRoom`, `MeinsKind.visible(counts:)`,
  `MeinsAddAction`, `MeinsItemRef`/`MeinsFeedItem`/`MeinsPins`/`MeinsFeed`, `NavShortcuts`;
  `FeatureCatalog`/`FeatureSearch`/`NewTags`; `HeutePlan`/`HeuteSkill`/`HeuteDoneLog` (on top of the
  shared `TodayPlanner`). Settings keys are the iOS ones, read through `SharedDefaults`.
- iOS-only: `RoomsShell` (TabSection tree, `.sidebarAdaptable`, `SidebarOpener`,
  `tabViewBottomAccessory`), every view in `Features/Navigation/` (`HeuteView`, `UebenView`, `MeinsView`,
  `RoomView`, `FeatureDestination`, `NavigationSupport`, `LabelLanguage+SwiftUI`) and `MeinsStore`
  (SwiftData; Android needs the same counts and feed from its own stores).
- Android shell: a plain five-tab bar (Skip flattens `TabSection`; no sidebar, no bottom accessory),
  labels from `NavTab.label(LabelLanguage.current)`, a feature id → Android screen map like
  `FeatureDestination`. `MenuTab` stays for the classic layout.
- Phase 2: the shared views (`shared_views.txt`) and core files already switch through
  `BilingualLabel.text`/`choose` (Foundation only), so Android gets those labels for free; the
  Android-only screens' own literal pairs are phase 3's job (`scripts/label_pairs_lint.py` scans only
  `german-ai-flashcards/`). `SettingsPane.title` and `SettingsPane.Group.title` (the German names in
  Deutsch) are shared too; Android's Settings tab can use `group.title` instead of `rawValue`.

### Phase 3 build notes (Android, branch `nav-android`)

- Shell: `DieKarteiAndroid/…/ContentView.swift` picks the rooms bar or the untouched classic four tabs
  from `nav.layout`; five `.tabItem` + `.tag(NavTab)` tabs (no `Tab`: no badge in SkipFuseUI), labels
  `NavTab.label(ui.labelLanguage)` at 11 sp, the selected tab in `nav.selectedTab` (a stored room/kind
  falls back to its bar tab), every tab its own stack popped on a re-tap (`TabResets.roomsTokens`,
  `RoomsStack`). The download badge and ring stay on the Settings tab.
- Screens: `HeuteView.swift` (week strip, tutor card, `HeutePlanSection` on the shared `HeutePlan` +
  `TodayPlanner` fed from Android's stores, Zuletzt cards, Fortschritt row + Lernpyramide),
  `UebenView.swift` (chips, two tiles a row, Ziele, Grammatik row, a search field over
  `FeatureSearch` + your things), `MeinsViews.swift` (`MeinsSource` = iOS `MeinsStore` on the
  `RecordStore` libraries; pins, kinds with counts, Zuletzt, "+" menu), `RoomView.swift` (Starten →
  Weiter → Deine … → Mehr), `RoomsNavigation.swift` (`AndroidCatalog`, Feature/Room/Kind/Item/Add
  destinations, tiles, rows, NEU, `startsOnce`), `LabelLanguage+Android.swift` (the label helpers).
- Settings ▸ Appearance: Navigation (Neu / Klassisch) and Beschriftungen · Labels (Beide / Deutsch /
  English) above the System/Light/Dark rows. Same keys as iOS.
- Label setting on Android-only screens: ~75 literal "X · Y" labels (section headers, titles, rows,
  buttons) now go through BiText / BiSectionHeader / .biNavigationTitle, or
  `BilingualLabel.text(…, mode: labelMode)` with an `@AppStorage` mode in the view so they redraw.
  Learning content and data lines ("3 due · 7 new", "der · die · das") are untouched.
- "+" doors: `SongListView(startsAdding:)`, `JobPrepHubView(startsAdding:)`,
  `ClassNotesHubView(startsLogging:)`, `SchreibblattHubView(startsAdding:)`,
  `SchreibenHubView(opensEssayPicker:)`, `GespraechView(opensStammtisch:)`, `LibraryDecksList`
  without the Library's segments (`OwnDecksView`).
- No debug launch arguments on Android: reach a state by editing `shared_prefs/defaults.xml`
  (`nav.layout`, `ui.labelLanguage`, `nav.selectedTab`, `meins.pins`).
- Checked (2026-12-08): a private emulator (every Üben feature through search, every room and its
  Mehr rows, the "+" doors, pin + restart, all three label modes, Klassisch ↔ Neu live, no FATAL),
  then Kyle's Pixel 9a (installed over main's build, Level 1 · Neuling and his chats/song intact; the
  five tabs, the Hören room, English and back to Beide).

### Android: not ported

- The iPad/Mac sidebar tree (Räume, Ziele, Meins kinds as places): Skip flattens `TabSection`, and
  Kyle chose a plain bar.
- `tabViewBottomAccessory` (the deck-pictures pill): unavailable in SkipUI, and deck pictures aren't
  on Android. The generating "•" badge on Meins: Android doesn't generate decks.
- Catalog features with no Android screen, hidden in Üben, the rooms and search: Deck erstellen,
  Aus einem Dokument, Batch, Text oder Link, Foto scannen, Zeichnen. The same three in Meins' "+"
  (Deck erstellen, Text oder Link, Foto scannen).
- Meins kinds with no Android store: Texte & Scans, Bildermappe (never counted, so never shown).
- Heute plan rows Android can't open yet (filtered as on the classic Home, `TodaySection.opens`):
  review due cards of your own decks, resume a paused deck, build a drill deck, generate a deck, verb
  review, easy round, class words, worksheet redo, before/after class, Förderplan.
- Wortschatz room's Weiter (a paused deck): no paused state on Android decks.
- iOS's `.searchable` and the large-title subtitle: a search field on the page and a one-line title.
- DEBUG launch arguments (`-nav.debug…`): Android has none.
- nav-followups: Meins pins stay on the device (no sync document on Android), no resume points
  (Weiter opens the newest item), no reopening of the last screen and no tutor preload. The core
  parts (`MeinsPins.resolve`, `ResumePoint`, `NavRestore`, `NavTrailTracker`, `TutorPreloadRule`)
  build for Android already. Question 33.
