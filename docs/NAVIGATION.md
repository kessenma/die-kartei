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
| 1 | iOS/iPad/Mac shell + Heute, Üben, Meins, room template, quick fixes, label setting applied to the navigation | build agent | in progress |
| 2 | Label setting swept through the rest of the app (~820 literal "X · Y" strings in ~210 files) | build agent | waiting on 1 |
| 3 | Android: same tabs and screens (plain bottom bar, no sidebar), emulator + Pixel | build agent | waiting on 1–2 |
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

(filled in by the build agents)

## Open questions

(numbered; agents append here instead of asking in chat)
