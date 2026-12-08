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

## Phases

| # | What | Who | Status |
|---|---|---|---|
| 1 | iOS/iPad/Mac shell + Heute, Üben, Meins, room template, quick fixes, label setting applied to the navigation | build agent | built, awaiting Kyle |
| 2 | Label setting swept through the rest of the app (~820 literal "X · Y" strings in ~210 files) | build agent | waiting on 1 |
| 3 | Android: same tabs and screens (plain bottom bar, no sidebar), emulator + Pixel | build agent | built, awaiting Kyle |
| 4 | Docs site: every shot and path that shows Home/Library/All Activities/For You; App Store raw captures (iPhone 6.9", iPad 13", Mac) | agent + Kyle (Affinity) | waiting on 3 |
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
| `meins.pins` | `kind:uuid` lines, newest first, max 12 | Meins ▸ long-press ▸ Anheften. On this device only, not synced |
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

### Label language: how phase 2 applies it

The API is documented at the top of `Features/Navigation/LabelLanguage.swift`. Mechanically:
`Text("Zuletzt · Recent")` → `BiText("Zuletzt · Recent")`; a section header
`Text("A · B").themedSectionHeader()` → `BiSectionHeader("A", "B")`; `.navigationTitle("A · B")` →
`.biNavigationTitle("A", "B")`; a big screen title → `BiTitle("A", "B")` (German large, English small
in Beide); a tight single word (tab, chip, tile) → `BilingualLabel.single(de:en:mode:)`; outside a view
body → `String.bi("A", "B")`. Android calls `BilingualLabel` with `LabelLanguage.current`. Never pass
learning content (a word, a sentence, a story title) through it. Applied in phase 1 to: tab labels,
the iPad/Mac sidebar, Heute/Üben/Meins headings, room titles and sections, Üben tiles and chips, Meins
kinds, the "+" menu, Settings ▸ Appearance's two new rows, and the renamed list titles.

## Open questions

(numbered; agents append here instead of asking in chat)

1. **iPad sidebar order.** SwiftUI lists the five tabs first (Heute, Üben, Grammatik, Meins,
   Einstellungen), then the sections (Räume, Ziele, Meins kinds), so Settings sits in the top group
   rather than at the bottom as in board p4. Moving every tab into sections would fix the order but
   gives one-item sections. Kept the system order.
2. **Search tab.** `Tab(role: .search)` was not added (not verified on the iPhone sim that 5 tabs +
   search shows no "More"); search lives in Üben's `.searchable`.
3. **Done checks.** A plan row is checked when the learner starts it from the plan (and stays checked
   for the day), not when the exercise is finished. A "finished" signal per intent is possible later.
4. **Plan length.** Capped at 4 (3 recommendations + the skill slot). 5 is one argument away
   (`HeutePlan.build(cap:)`).
5. **Pins** are kept on the device (`meins.pins`), not synced; syncing needs a record and a codec.
6. **Grammatik segments** renamed Üben · Fortschritt → Lernen · Statistik, so "Üben" names only the tab
   and "Fortschritt" only the progress screen. OK, or other words?
7. **Generating pulse** is now a system badge "•" on Meins (red, not the old orange pulse), and the tutor
   download an "NN%" badge on Settings. The picture pill is the bottom accessory; its own capsule now
   sits inside the accessory's (not seen yet while a picture run was going).
8. **Weiter in a room** is the newest thing of that room's kinds (a paused deck in Wortschatz), not a
   saved position inside a story or song.
9. **Tab on launch.** The rooms layout reopens the last tab (as Android does) rather than always Heute.
10. **The tutor card** on Heute is the existing `ModelUpgradeNudge` at full size; a smaller variant
    would change a shared nudge.
11. **Quick fixes in Klassisch.** The doors, renames and dead-end buttons apply to both layouts; only
    the shell switch separates them. The classic shell code is unchanged.
12. **Not swept yet (phase 2):** headings inside existing screens are still literal ("Your Streak" on
    Heute's week strip, the Hören and Deutschkurs hub sections, Settings rows).
13. **iPhone sim used** was an iPhone 11 Pro (375 pt wide, the only one free); the layouts fit there, so
    the 6.9" phones have more room, but App Store captures (phase 4) need a Pro Max.
14. **Android tab labels** are 11 sp instead of Material's 12 sp: at 12 sp "Einstellungen" broke as
    "Einstellunge / n" on a 411 dp phone (five labels share the bar). Alternative: "Settings" in Beide
    too, or "Optionen". Kept the German word at 11 sp.
15. **Android titles** are one line, Material's large top bar: "Heute · Today" in Beide (iOS: "Heute"
    large with "Today" small under it). Rooms the same ("Hören · Listening").
16. **Android-only exercises** in the catalog's rooms: Satz prüfen (Sprechen) and Wortsuche (Spiele),
    which the classic Android Home lists and iOS doesn't have. Kept as Android extras (search finds
    them); the shared catalog is unchanged.
17. **Perfekt-Verben on Android** opens Android's haben/sein + Partizip drill (`PerfektView`, the same
    word list), not iOS's past-tense card deck (`PastTenseLevelView`, not ported).
18. **Stammtisch on Android** opens the chat setup with Stammtisch switched on (iOS opens the
    conversation list first).
19. **Android label helpers**: `DieKarteiAndroid/…/LabelLanguage+Android.swift` mirrors iOS's
    `LabelLanguage+SwiftUI.swift` API (BiText, BiSectionHeader, BiTitle, .biNavigationTitle,
    String.bi), so linked iOS views that phase 2 sweeps compile on Android unchanged. Don't add the iOS
    file to `shared_views.txt` (the names would clash); a helper phase 2 adds there needs its Android
    twin.
20. **Android Weiter in Wortschatz**: Android's decks have no paused state (iOS `pausedAt`), so the
    Wortschatz room shows no Weiter row on Android; the other rooms show their newest item.
21. **Android Weiter button in dark mode** uses Material's prominent colours (dark text on the light
    primary blue on the Pixel), softer than iOS's white-on-blue. Force white text, or keep Material's?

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

