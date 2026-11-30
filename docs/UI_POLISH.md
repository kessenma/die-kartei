# UI Polish

Fixes from a UI review of main @ `ef43ce3` (Nov 30, 2026): iPhone 17 simulator, iOS 27.2, light,
dark, AX-Large text and the Bauhaus theme. Each phase is a self-contained unit an agent can take on
its own.

- **Branch:** `ui-polish` (worktree `~/ws/die-kartei-uipolish`), off main.
- **Evidence:** screenshots and the short review in `~/ws/kartei-ui-review/` (`UI_REVIEW.md`,
  `shots/NN-*.png`). Shot names are cited per phase below.
- **Status:** ☐ not started. Phases 1–7 are agent-ready. **Phase 8 needs Kyle's choice first.**

### How to work this doc

1. Take **one phase**. Re-read the files before editing; other threads touch this repo.
2. Make the change, run the verify step, tick the phase's boxes, add a line to the changelog at
   the bottom.
3. Phases are independent, apart from Phase 0 (do it once per agent) and the order hint on
   Phase 7 (after 3). Phase 1 is the quickest win.
4. When a phase changes something a learner will notice, add one bullet to `unreleased` in
   `german-ai-flashcards/Resources/whats_new.json` (rules in CLAUDE.md, "What's New
   maintenance"), then run `python3 scripts/whats_new.py check`.
5. Commit per phase. Push the branch. **Don't merge to main**; Kyle decides when.

### Rules for every phase

- **Use theme tokens, not literals.** `.themedListRow()`, `.themedCard()`, `.themedSectionHeader()`,
  `theme.innerRadius(_)`, `theme.pillShape`, and `.tint` as a ShapeStyle (`docs/theme-upgrade.md`
  §3, "Standard migration recipe"). Check every screen you touch in all four themes (`-app.theme
  klar|sanft|kritzel|grundform`), light and dark.
- **Gender colours belong to der/die/das** (`GenderPalette`, `Models/Grammar/GrammarPalette.swift`).
  Don't use the gender hues for anything else, and don't mark right/wrong in green/red where genders
  are shown (theme-upgrade.md, recipe step 7).
- **Mac twins.** A shared view with a `+macOS` file gets the same change there. Keep `import UIKit`
  inside `#if canImport(UIKit)`. Run the Mac build before you push.
- **Changes to behaviour** go in as settings, off by default. Phases 1–7 are visual and
  accessibility fixes, so they ship on.

---

## Phase 0 — Setup and baseline (once per agent)

**Objective:** a build, a free simulator, and "before" shots of the screens your phase touches.

- Disk: `df -h ~`. A fresh DerivedData is ~3 GB. Reuse an idle one (`mv` it, see the
  die-kartei-ios skill). The review build's is `~/.hermes/cache/scratch/uireview/dd`.
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project
  german-ai-flashcards.xcodeproj -scheme german-ai-flashcards -destination 'platform=iOS
  Simulator,id=<udid>' -derivedDataPath <dd> -skipPackagePluginValidation -skipMacroValidation`
- Simulator: boot one that is shut down (the review used iPhone 17
  `9F97E659-61A8-429C-80AA-26062F8EFD04`). Install, then
  `simctl spawn <udid> defaults write kyle-essenmacher.german-ai-flashcards hasSeenOnboardingV2 -bool YES`
  (and `hasSeenOnboardingWizard`). Launch with `-screenshots.debugFill 1` twice: the first launch
  shows What's New. **Shut the simulator down when you're done.**
- Driving: `~/.hermes/skills/software-development/product-docs-site/scripts/ios_sim.py` with
  `DOCS_SIM_UDID=<udid> DOCS_RAW=<your shot dir>`: `ls`, `tap <label>`, `tapxy x y` (points),
  `swipe up`, `top`, `shot <name>`. On iPhone 17 the tab bar is at y≈833. Tab x positions:
  Home 57, Grammar 153, Library 249, Settings 345.
- Variants: `xcrun simctl ui <udid> appearance dark|light`,
  `xcrun simctl ui <udid> content_size accessibility-large|large` (reset both when done).
  `-app.theme grundform` themes one launch. `-home.showAllActivities 1` opens the tile hub.
- Pitfalls: a debugFill launch can raise the system "Enjoying Die Kartei?" sheet. idb can't find
  its "Not Now" by label: tap 200,563. `tap Start` matches any label containing "start", so read
  the Start button's point from `ls`.
- Contrast check: the review measured it with PIL on the 3× PNGs (darkest text pixel against the
  most common background pixel in a box). Target **4.5:1** for text under 17pt, 3:1 for large text
  and icons.

---

## Phase 1 — Quick accessibility wins

**Objective:** VoiceOver names the rating buttons, and inactive tab labels are readable.

**Evidence:** `shots/16-card-back.png` (idb reads ✗ as "Close" and ✓ as "Selected"),
`shots/01-home.png` (inactive tab labels are pale blue, 1.79:1).

**Files**
- `Features/Cards/CardDeck/CardDeckView+Quiz.swift`: `quizButtons`. The icon-only ✗/✓.
- `Features/Cards/CardDeck/CardDeckView+Leitner.swift` (~L75–125): has caption text. Check that
  VoiceOver reads the caption, not the symbol name.
- `Features/Cards/CardDeck/CardDeckView+CardContent.swift`: the prev/next `chevron.*.circle.fill`
  buttons (currently "Go Left"/"Go Right").
- `Features/Cards/FullscreenCardView.swift` ~L405–420: the same ✗/✓ pair in full screen.
- `App/NavBar.swift` L235: `.foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))`.

**Changes**
1. ✗ → `.accessibilityLabel("Didn't know")`, ✓ → `.accessibilityLabel("Knew it")`. Add
   `.accessibilityAddTraits(.isSelected)` when chosen. Prev/next → "Previous card"/"Next card".
2. NavBar: the unselected state resolves `.secondary` against the tint inside a tinted container.
   Use `Color.secondary` (or `Color(.secondaryLabel)`) explicitly. Check Grundform, which has its
   own tint.
3. While you're in these files, add labels to any other icon-only `Button` in `Features/Cards/`
   that reads as a symbol name in `ios_sim.py ls`.

**Verify:** in a study session, `ios_sim.py ls` shows the new labels. Inactive tab label ≥ 4.5:1 in
light and dark, in all four themes.

**Done when**
- [ ] No icon-only control in a study session reads as a symbol name or "Close"/"Selected"
- [ ] Inactive tab labels ≥ 4.5:1, every theme, light and dark
- [ ] iOS + Mac build green

---

## Phase 2 — Readable secondary text

**Objective:** text meant to be read passes 4.5:1. `.tertiary`/`.quaternary` stays only on
decoration (chevrons, dividers, timestamps next to a primary value are OK if they still pass 3:1
at their size).

**Evidence:** measured 1.7–1.8:1 on flashcard setup helper lines (`13-card.png`), Library deck
dates (`09-library.png`), the deck icon legend (`09-library.png`).

**Files:** 163 uses of `foregroundStyle(.tertiary|.quaternary)`. List them with
`grep -rnE 'foregroundStyle\(\.(tertiary|quaternary)\)' german-ai-flashcards --include=*.swift`.
The heaviest are `Settings/CoachNotesView` (10), `Cards/FlashcardPreviewOptionsView` (6),
`Progress/JourneyView` (5), `ImageModelInfoSheet` (5), `Settings/SourcesView`,
`Onboarding/PlacementQuizStages`, `ModelInfoSheet`, `Library/UnifiedLibraryView` (4 each).

**Changes**
1. For each use, decide: is it a sentence or a value someone reads? → `.secondary`. Is it a
   chevron, glyph or divider? → leave it.
2. Don't touch the size. If two greys were giving the hierarchy, use weight or `.font` instead
   (e.g. caption vs caption2).
3. Start with the three measured screens, then sweep the list in file order. Commit per folder so
   review stays readable.

**Verify:** re-measure the three evidence spots. Spot-check five other screens from the list in
light and dark.

**Done when**
- [ ] Three measured spots ≥ 4.5:1
- [ ] Every remaining tertiary/quaternary use is decorative (note the count in the changelog)
- [ ] No visual hierarchy lost on Settings, Library, the flashcard setup screen

---

## Phase 3 — Library deck list

**Objective:** the Decks list reads as one clean list with steady columns.

**Evidence:** `shots/09-library.png`, `10-library2.png`, `22-dark-library.png`, `32-ax-library.png`.
- "Mix decks" has a rounded top and square bottom; the deck rows' section has square corners.
  The legend row (`listRowBackground(.clear)`) sits between them inside one Section.
- Deck rows use `listRowInsets(top: 0, bottom: 0)`, so the date line touches the separator.
- The ⓘ stats column only exists on decks with quiz results. Chevrons and the generator badge
  move sideways between rows.
- AX-Large: the legend breaks mid-word ("Ex-amples", "Ver bs", "Conj ugations").

**Files:** `Features/Library/UnifiedLibraryView.swift`: `decksList` (~L96–200), `DeckIconLegend`
(~L280), `SavedDeckRow`.

**Changes**
1. "Mix decks" in its own `Section`.
2. `DeckIconLegend` becomes the decks Section's header (`.themedSectionHeader()` styling for the
   words). Hide it at `dynamicTypeSize.isAccessibilitySize`, or let it wrap per item, never
   mid-word.
3. Row insets: keep leading 16 / trailing 0 for the ⓘ column, give top/bottom 8 (or remove the
   override and pad inside `SavedDeckRow`).
4. Steady columns. Recommended: move stats to the row's `.contextMenu` and a leading swipe
   ("Stats"), and drop the ⓘ column. If you keep it, reserve its 60pt on every row with a
   disabled/clear placeholder.
5. Check Grundform (`42-bh-library.png`): rows must still go through `.themedListRow()`.

**Verify:** shots of Library in light, dark, Grundform, AX-Large, with decks that do and don't
have results. Swipe actions (Share, Course, Delete) still work.

**Done when**
- [ ] Consistent corners on both sections in every theme
- [ ] Chevrons and badges line up across all rows
- [ ] No mid-word breaks at AX-Large
- [ ] Stats still reachable for decks with results

---

## Phase 4 — Study screen colour and stability

**Objective:** right/wrong never borrows the gender colours, and the card doesn't jump when
flipped.

**Evidence:** `shots/16-card-back.png`, `23-dark-card.png`. "das Geschirr" is green (neuter), and
just below it the ✓ is green and the ✗ red. The pills under the card are also coloured.
`15-card-front.png` vs `16-card-back.png`: the card sits ~30pt higher on the back because the ✗/✓
row appears.

**Files**
- `Features/Cards/CardDeck/CardDeckView+Quiz.swift`, `+Leitner.swift`, `FullscreenCardView.swift`:
  the ✗/✓ colours.
- `Features/Cards/FlashCardView.swift` ~L280–310 (the `aux`/orange/red capsules) and
  `ValidationBadgeView.swift`: the pills under the card.
- `Features/Cards/CardDeck/CardDeckView+CardContent.swift`: the layout of the fixed chrome below
  the card (see the comment ~L254 in FlashCardView about fixed chrome in a plain VStack).

**Changes**
1. ✗/✓ in a pair that isn't a gender hue. Recommended: both in `.tint`/primary, outline when
   unselected, filled when chosen (the symbol already switches to `.fill`). If Kyle wants colour,
   use orange/teal, not red/green/blue/gold.
2. Pills: neutral (`.secondary` on a `.fill.tertiary` capsule) except where the pill *is* gender.
   The Verified state can keep a small checkmark glyph instead of a green fill.
3. Reserve the rating row's height on the front of the card too (hidden with `.opacity(0)` +
   `.accessibilityHidden(true)`, or a fixed-height container), so the card stays put.
4. Check Anki, Leitner and quiz modes, and full screen.

**Verify:** front/back shots at identical card position (diff the card frame from `ls`). All four
themes. Dark mode.

**Done when**
- [ ] No green/red/blue/gold on rating or pills next to a gendered word
- [ ] The card's frame is the same on front and back in every study mode
- [ ] Rating still obvious at a glance (show Kyle before/after)

---

## Phase 5 — Truncation and wraps

**Objective:** no ellipses on short labels at default size, and no wraps mid-phrase.

**Evidence:** `shots/01-home.png`, `02-home-scroll.png`, `07-grammar.png`.
- Home level card: "Level 14 · Sprachfreund (Language…": `Features/Home/LevelCardSection.swift`
  L75 `.lineLimit(1)`.
- Week stat tiles: "Cards rev…", "+…", "Gramma…": `Features/Home/WeekInReviewSection.swift`
  `StatTile` (~L308, `lineLimit(1)` + `minimumScaleFactor(0.8)`).
- Grammar hub case rows wrap "Akkusativ · The / direct object" because the progress dots and level
  column take the width: `Features/Grammar/Hub/GrammarHubView.swift`, labels from
  `Models/Grammar/GrammarTerms.swift`.

**Changes**
1. Level card: drop the English gloss from the title line, or move it to the subtitle; allow 2
   lines at AX sizes.
2. Stat tiles: shorter titles ("Reviewed", "Words", "Grammar") or `ViewThatFits` from 3 columns to
   2. Let the delta ("+3×") sit under the value, not beside it.
3. Grammar rows: German case name on line 1, English gloss as the subtitle line, dots/level on the
   trailing edge.

**Verify:** shots at default and AX-Large. iPhone 17e (narrowest phone) if free.

**Done when**
- [ ] No "…" on these three screens at default size on iPhone 17
- [ ] AX-Large wraps on word boundaries, nothing overlaps

---

## Phase 6 — Header consistency

**Objective:** the four tabs share one header pattern, and section headers follow one language
rule.

**Evidence:** `shots/01-home.png` (large title "Home"), `07-grammar.png` (inline "Grammatik ·
Grammar" + ? button), `09-library.png` (no title, segmented control in the nav bar),
`11-settings.png` (big icon + title). Section headers mix "Fortschritt · Progress" with
English-only "Your Streak", "This Week", "Up Next".

**Rule to apply** (from CLAUDE.md: German for identity words and headings, plain English for
explanations):
- Tab titles: German · English, like Grammar already does, or German only. **Pick one and ask Kyle
  before committing.** Recommended: German only for titles (Start, Grammatik, Kartei, Einstellungen)
  with the English in the tab label.
- Section headers: German · English everywhere, like "Fortschritt · Progress".
- One title style: large title on all four tabs. Library keeps its segmented picker *below* the
  title (in the list header or `.safeAreaInset(edge: .top)`), not in the nav bar.

**Files:** `Features/Home/HomeHubView.swift` (`navigationTitle("Home")`),
`Features/Grammar/Hub/GrammarHubView.swift` L74, `Features/Library/UnifiedLibraryView.swift` (the
`.principal` toolbar picker ~L62), `Features/Settings/SettingsView.swift` / `SettingsPane.swift`,
and the section headers in `Features/Home/*Section.swift`, `TodayView.swift` L81/L92.

**Done when**
- [ ] Kyle has picked the title language (note it here)
- [ ] All four tabs use the same title style
- [ ] Every section header follows the rule. List any you left in English on purpose and why

---

## Phase 7 — Bauhaus without the pills (do after Phase 3)

**Objective:** Grundform screens are square like the hub tiles, instead of ~21pt rounded rows with
black outlines.

**Evidence:** `shots/40-bh-home.png` (square tiles, good) vs `41-bh-grammar.png`,
`42-bh-library.png`, `43-bh-settings.png` (rounded outlined capsules). Settings section headers
aren't uppercase Futura; Grammar's are.

**Background:** `ThemedListRow` (`Features/Shared/ThemeEnvironment.swift` ~L153) deliberately
rounds Grundform rows to `theme.groupedRowRadius`, because iOS 27 clips grouped sections to ~21pt.
theme-upgrade.md §3 ("Known limitation") says the real fix is leaving grouped chrome, the way the
hub did.

**Changes**
1. On Grundform (and Kritzel, if it helps), render Settings, Grammar hub and Library with
   `.listStyle(.plain)` plus the theme's own section spacing and headers, or a `ScrollView` +
   `LazyVStack` for screens without swipe actions. Library needs swipe actions, so it stays a
   `List`: use `.plain`.
2. Klar keeps grouped style, pixel-identical. Sanft can keep rounded.
3. Route all section headers through `.themedSectionHeader()` (Settings first).

**Verify:** all three screens in all four themes, light and dark. Klar before/after must be
identical.

**Done when**
- [ ] Grundform rows square on Settings, Grammar, Library
- [ ] Klar pixel-identical
- [ ] Section headers uppercase Futura on Grundform everywhere

---

## Phase 8 — Needs Kyle (proposals only until he picks)

These change behaviour, so don't build them until Kyle chooses. Write up the options with mockups
(simulator shots of a quick prototype on a throwaway branch are fine), send them, and stop.

**8a. Home order.** Today the "For You" list is: mode picker, tutor nudge, level card, a
full-height month calendar, week in review, monthly note, then "Up Next → Start" about three
screens down (`HomeHubView.forYouList`). The streak shows three times. Options:
- A (recommended): Up Next first, then the level card, a one-week streak strip (tap → month), then
  the week in review.
- B: keep the order, but collapse the calendar to the week strip.
- C: a setting, "Home starts with: Next exercise / Progress", default Progress (today's
  order), per the settings-off-by-default rule.

**8b. Flashcard setup before every session.** Six choices, Start below the fold on first open
(`Features/Cards/FlashcardPreviewOptionsView.swift`, `13-card.png`, `14-card-setup2.png`).
Options:
- A (recommended): remember the last choices per deck. Show the deck, "Start", and an "Options"
  disclosure. First open of a deck still shows everything.
- B: a setting, "Skip setup when I've studied this deck before", off by default.

---

## Changelog

- 2026-11-30: Doc written from the UI review (`~/ws/kartei-ui-review/`). Nothing implemented yet.
