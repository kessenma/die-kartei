# Navigation audit: Home, Library and finding things

Status: proposal, nothing built. Written 2026-12-07 against main `e72fee8`.

Files in this folder:
- `inventory.md`: the code facts. Every screen, its path, its tap count and duplicate doors, with file:line.
- `research.md`: how other apps and Apple/Material handle this, with 64 sources.
- `wireframes/wireframes.html`: the boards. Open it to see all of them; `#p0` … `#p5` shows one. `wireframes/render.sh` writes `wireframes/png/`.

## In short

The app grew from flashcards into about 15 rooms, and the navigation never caught up:

- Home's All Activities is a flat list of rooms in the order they were built (13 entries).
- Library is a second copy of half of Home, under different names.
- For You, the default, never links to a single room.

The fix is less about layout and more about giving each place one job:

1. **Heute** · Today: what to do now.
2. **Üben** · Practice: every exercise, grouped by skill.
3. **Meins** · Mine: everything you made or saved.
4. **Grammatik**: the course, which stays a tab.

Search sits at the end of the bar, and Settings moves to an avatar. This is option B. Option A is a cheaper first step with the same ideas inside today's four tabs, and its fixes are worth doing whichever option you pick.

## 1. How it works today

- **Four tabs:** Home · Grammar · Library · Settings. The bar is a custom `NavBar`, not a `TabView`. iPad gets exactly the iPhone layout. The Mac has its own 13-place sidebar.
- **Home** has two modes behind a segment:
  - **For You** (the default): tutor card, level, streak, This Week, Monatsbericht, then Up Next.
  - **All Activities**: 7 tiles and 6 wide cards.
- **Library** has a segment: Decks · Chats · Reading · Phrases. Reading holds six lists: stories, papers, scans, job ads, songs, handouts.
- **About 50 places** are one tap from a tab root (inventory §6.1). The deepest task, doing homework, takes 5–6 taps.

Board **0** (`png/p0.png`) marks the problems on today's screens.

## 2. What's wrong, most important first

1. **There's no rule for what goes where.** "Things to do" and "my things" are mixed on both Home and Library:
   - Library's own header comment says it is browse-only, yet it can start a new story, a song, a job ad and a phrase.
   - Journal entries, Schreibblätter, drawings and courses never appear in Library (inventory §5).
2. **Duplicate doors with different names.** One screen is reachable from several places, each calling it something else:
   - "Read a Short Story" = "Short Stories"; "Study a Paper or Link" = "Papers & Links" = "Study a Paper".
   - The phrase library has 5 doors and 3 names. Der · Die · Das has 5 doors.
   - The Lernpyramide pushes a second copy of the Grammar hub inside Home (inventory §3).
3. **The default Home view hides the app.**
   - For You never links to a room, and Up Next is its last section, about three screens down.
   - Everything else sits behind the "All Activities" segment.
   - On iPhone, 7 of the 13 entries are below the fold, including Hören, Lieder and Schreibblatt: the newest features.
4. **Some features have one obscure door**:

   | Feature | Only door |
   |---|---|
   | Fix your sentences | Settings ▸ Conversation ▸ Coach's Notes |
   | Story reading progress | Settings ▸ Stories |
   | Perfekt Verbs | Wortschatz ▸ More |
   | Stammtisch | a toggle in the New Conversation sheet |
   | Förderplan, Hör-Check, worksheet redo | Up Next only |
   | `.kartei` import (iPhone/iPad) | no in-app button |

5. **Settings can make whole areas disappear.** Gamification off removes Fortschritt, Dein Weg, badges, conversation quality and the pyramid. They have no other entry.
6. **Mixed language at the same level.** Home has 7 English and 6 German labels. Phrasen's code case is `.listening` with an ear icon. "Schreiben" means three different things, and "Fortschritt" names two different screens.
7. **Dead ends:**
   - Library ▸ Chats when empty says "Tap New Conversation", but there is no such button there.
   - Class Handouts and Worum geht's? tell you to go elsewhere without a link.
8. **Inconsistent behaviour:**
   - Library is the only tab that keeps its place on re-tap and resets its segment every launch.
   - Android remembers the tab; iOS doesn't.
   - New Story is a push; every other "new" is a sheet.
9. **Big screens are wasted.** iPad shows the phone layout. The Mac sidebar is missing Schreibblatt and Zeichnen, and ⌘0 is bound to four places (`MacNavigator.swift:87-90`).

## 3. What other apps do (details and links in `research.md`)

- **Today + browse.** Most learning apps split "continue / today" from "browse everything": Duolingo Learn/Practice, Babbel Home/Practice, Speak, LingQ 7. Headspace says it dropped per-category tabs for Today + Explore after user research.
- **Practice by skill.** Practice hubs group by skill (Babbel: Vocabulary / Listening / Speaking / Grammar). They show only what applies.
- **A separate Library** only pays off when people make or collect a lot of things: Apple Books, Apple Music, Readwise, Anki. Die Kartei qualifies, because learners make decks, chats, stories, songs, journals and sheets.
- **Apple HIG:** tabs are for navigation, not actions. Don't use a "More" tab. Complex apps should turn the tab bar into a sidebar on iPad and Mac (`TabSection` + `.sidebarAdaptable`). iOS 26 adds a search tab and a bottom accessory, both available at our 26.2 target.
- **NN/g:**
  - Hidden navigation roughly halves discoverability.
  - Deep trees need shortcuts.
  - A home page that only launches other pages costs a step every time.
  - Listing an item in two places helps, but only in moderation.
  - Few people customise.

## 4. Rules for the new structure

1. Each tab has one job. Saved things live in one place (Meins); doing things lives in Heute or Üben.
2. Every room uses the same layout: **Starten** (what you can do) → **Weiter** (resume) → **Deine …** (your items) → **Mehr** (stats, settings).
3. Every feature has at least one door in its room. Up Next and search are extra doors, never the only one.
4. A feature has one home skill, at most two (Lieder: Hören + Lesen).
5. Labels follow the repo rule: German for identity words, English for explanation. Top level is "Deutsch · English" everywhere, matching the docs site's rooms (Karten · Grammatik · Lesen · Hören · Sprechen · Schreiben · Spiele · Deutschkurs · Beruf).
6. A settings switch never removes a door. Gamification off hides decorations, not screens.

## 5. Options (wireframes in `wireframes/png/`)

### A · Aufräumen (tidy up, same four tabs) · `p1.png` · effort small
- **Home:**
  - One scroll with no segment: Weiter (Up Next) first, then a one-week strip.
  - Then Üben grouped by 6 skills and Ziele (Deutschkurs, Beruf).
  - This Week and the Monatsbericht move into Fortschritt.
- **Library:** a list of every kind of saved thing with counts, editable order, a "+" per list and no 4-way segment.
- **Rooms:** all of them follow the room layout. Hör-Check, Förderplan and the worksheet redo get rows. A one-time "NEU" tag marks new features.
- **Pros:** small change for current users; most of it is reordering existing views. Same shape on Android.
- **Cons:** Home still mixes "today" and "browse"; Settings keeps a tab it doesn't need.

### B · Heute · Üben · Grammatik · Meins + Suche (recommended) · `p2.png` · effort medium
- **Heute:**
  - A short plan of 3–5 items (today's Up Next intents) with one rotating skill slot, so Hören, Lieder and Schreiben get surfaced.
  - The week strip, Zuletzt and a small Fortschritt row.
  - An avatar in the corner for Settings, level and badges.
- **Üben:** every exercise as tiles under skill headings, with chips to jump. "Alle ›" opens the room. Hidden features become tiles: Stammtisch, Aufsatz prüfen, Satz verbessern.
- **Grammatik:** unchanged, the course keeps its slot.
- **Meins:** pinned items, then a mixed recent feed with type chips, plus one "+" menu for everything you can add (board E).
- **Suche:** iOS 26 search tab over features and your things. Empty, it shows an A–Z list of every exercise.
- Optional: a "Weiter" bar above the tabs (bottom accessory) to resume the last item.
- **Pros:** one job per tab; matches what learners know from other apps; scales as features are added. Settings off the bar frees a slot.
- **Cons:**
  - The Heute plan needs tuning. Current users relearn where things are.
  - The custom `NavBar` becomes a system `TabView`: the generating pulse becomes a `.badge`, and Pencil drawing mode hides the bar with `.toolbar(.hidden, for: .tabBar)`.

### C · Heute · Üben · Meins + Suche · `p3.png` · effort medium–large
- The same as B, but Grammatik becomes the first course card in Üben ("Die vier Fälle · Weiter") and the current Grammar root becomes a page under it.
- **Pros:** the calmest bar (3 tabs + search). Grammar stops being special-cased, and the Home Grammar tile no longer jumps tabs.
- **Cons:** the biggest, most-used course loses its permanent slot and gains a tap. Only worth it if most learners don't come for grammar.

### D · iPad and Mac sidebar · `p4.png` · pairs with B or C
- Build the tabs as `TabView` + `TabSection` with `.sidebarAdaptable`: Heute, Suche; Üben ▸ 7 skills; Ziele ▸ 2; Meins ▸ kinds.
- iPad and Mac get a sidebar with every room one click away. iPhone and iPad split view collapse to the tab bar.
- This also fixes the Mac's missing Schreibblatt and Zeichnen and the ⌘0 clash, and replaces most of `MacSidebarShell`/`MacNavigator`.
- **Skip check (read from skip-ui's `TabView.swift`):**
  - `Tab`, `TabSection` and `.sidebarAdaptable` compile.
  - Android **flattens sections into a flat list of tabs**, so the sidebar tree must be iOS-only and Android keeps a 4–5 item bar.
  - `tabViewBottomAccessory` and `customizationBehavior` are unavailable on Android. `tabBarMinimizeBehavior` is a no-op.
  - `Tab(role: .search)` becomes a plain "Search" tab.

### E · Shorter paths · `p5.png` · works with any option
- One "+" menu in Meins: deck, story, song, text/link, photo, journal entry, Schreibblatt, class, job ad, phrase. Rooms keep their own "+".
- Deutschkurs puts the open homework at the top, and it appears in Heute when due.

| Task | Today (taps) | After |
|---|---|---|
| Do homework | 5–6 | 1–2 |
| Fix your sentences | 4 (in Settings) | 2 |
| New story | 4 | 3 |
| Translate a song | 3 + scroll | 2 |
| Stammtisch | 4 | 2 |
| Perfekt verbs | 4 | 2 |

## 6. Recommendation and order of work

1. **Quick fixes now (any option; the same in shared views for Android):** the dead ends, a door in each room for the single-door features, Gamification not hiding screens, one name per thing, the Mac ⌘0 and missing rooms, an in-app `.kartei` import on iOS, and the stale "six-tile" comments.
2. **Option A** behind the existing `home.layout` switch (a new `byRoom` case), because UI_POLISH Phase 8a already asked for Up Next first. Live with it for a week.
3. **Option B** if A still feels like two launchers. Build the shell as a `TabView` with `TabSection`s so **D** (the iPad/Mac sidebar) comes almost free, and keep a 4-tab bar on Android.
4. Before committing to B or C, run the check below. It is cheap and settles the Grammar-tab question with data rather than taste.

## 7. How to check it before building

- **Tree test** (paper or a free tool like Treejack's trial, 5–10 people who don't know the app). Same tasks on today's tree and on B's tree; count first-click success and taps:
  - "Practise a dictation."
  - "Find the notes from your last class."
  - "Translate a song."
  - "Get the AI to grade an essay."
  - "Talk to several people at once."
  - "See how your accusative is going."
  - "Practise the past tense of *gehen*."
- **Open card sort** of ~35 feature cards with 5+ people, to check the skill groups. Watch where Lieder, Zeichnen, Phrasen and Beruf land.
- **Count usage.** Log which room each session opens, on device and DEBUG only, for two weeks. That sets the Heute rotation and the Üben order.

## 8. Questions for Kyle

1. Keep Grammatik as its own tab (B) or fold it into Üben (C)?
2. Settings: avatar on Heute, or keep it a tab?
3. Tab names: German ("Heute · Üben · Meins") or English ("Today · Practice · Library")?
4. Heute: a generated plan (needs tuning), or just today's Up Next moved to the top?
5. Start with A behind `home.layout`, or go straight to B?
