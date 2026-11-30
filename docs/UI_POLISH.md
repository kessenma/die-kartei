# UI Polish

Fixes from a UI review of main @ `ef43ce3` (Nov 30, 2026): iPhone 17 simulator, iOS 27.2, light,
dark, AX-Large text and the Bauhaus theme. Each phase is a self-contained unit an agent can take on
its own.

- **Branch:** `ui-polish` (worktree `~/ws/die-kartei-uipolish`), off main.
- **Evidence:** screenshots and the short review in `~/ws/kartei-ui-review/` (`UI_REVIEW.md`,
  `shots/NN-*.png`). Shot names are cited per phase below.
- **Status:** ☐ not started. Phases 1–7 are agent-ready. **Phase 8 needs Kyle's choice first.**
- **Platforms:** the review was iOS-only. Each phase carries a **Platform** line (iOS only /
  both / shared file), and Phase A carries the cross-platform fixes over to the Android port.
  Read "iOS and Android" below before starting.

### How to work this doc

1. Take **one phase**. Re-read the files before editing; other threads touch this repo.
2. Make the change, run the verify step, tick the phase's boxes, add a line to the changelog at
   the bottom.
3. Phases are independent, apart from Phase 0 (do it once per agent), the order hint on
   Phase 7 (after 3), and Phase A (after the matching iOS phase reaches `android-port`). Phase 1 is the quickest win.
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

### iOS and Android

The Android port (branch `android-port`, worktree `~/ws/die-kartei-android`, Skip Fuse: SwiftUI
rendered as Jetpack Compose / Material 3) mostly has **its own screens**
(`DieKarteiAndroid/Sources/DieKartei/`: HomeView, LibraryView, KartenView, GrammatikView,
SettingsView, ContentView). A few iOS files are **compiled by both apps** through symlinks in
`DieKarteiAndroid/Sources/DieKartei/SharedViews/` (list: `DieKarteiAndroid/shared_views.txt`). The
ones this doc touches:

- `Features/Shared/ThemeEnvironment.swift` (Phase 7)
- `Models/AppTheme.swift` (Phase 7, if tokens change)
- `Models/Grammar/GrammarPalette.swift` (Phase 4, if a rating palette goes here)
- `Features/Cards/FlashcardPreviewOptionsView.swift` (Phase 2, Phase 8b)

**Edits to a shared file must still compile under Skip.** No `private` on `@State`/`@Environment`
and no private view types, `#Preview` under `#if !os(Android)`, no `Grid`, no
`AccessibilityTraits` array literals (`[.isButton, .isSelected]` crashes Android; use
`.isButton.union(.isSelected)`). The full list is in the swift-android-skip skill. Main doesn't run
the Android build, so a shared-file phase notes "Android: check on merge". The next agent to merge
main into `android-port` runs `scripts/check_android.sh` and an emulator pass.

**The rules that hold on both platforms:** WCAG contrast (4.5:1 text, 3:1 large text/icons),
gender colours only for gender, a spoken name for every icon-only control, no truncation on short
labels, the German-heading/English-explanation copy rule, and the Phase 8 product decisions.

**Where the guidelines differ.** Don't port an iOS-specific fix to Android literally:

| | iOS (HIG) | Android (Material 3) |
|---|---|---|
| Min tap target | 44×44 pt | 48×48 dp |
| Tab bar | Die Kartei's custom `NavBar` (pill highlight) | Material `NavigationBar` from Skip's `TabView`, with an active indicator. Leave it to the system |
| Titles | large title that collapses | top app bar; Skip maps `navigationTitle` |
| Lists | grouped inset sections (the iOS 27 ~21pt clip is iOS-only) | flat lists with dividers/cards; no grouped clip |
| Secondary text | `.secondary` / `.tertiary` label colours | `onSurfaceVariant`. The Android shim maps `.tertiary` → `.secondary` |
| Back | Close/Back button in the nav bar, edge swipe | system back gesture (predictive back). Every screen and study session must handle it |
| Row actions | swipe actions, context menu | swipe works (Library uses it); long press for menus |
| Screen-reader label | `.accessibilityLabel` | `.spokenAs("…")` / `Label(_, decorativeSystemImage:)` (a plain `accessibilityLabel` on an image adds a node *next to* the symbol name). Enforced by `scripts/android_a11y_lint.py` |
| Big text | Dynamic Type, AX sizes | font scale up to 200 % (`adb shell settings put system font_scale 2.0`, back to `1.0`) |
| Icons | SF Symbols | symbolsets mapped in `docs/android-parity/icon-map.csv` (`android_symbols.py --check`) |
| Copy | | no iPhone / iCloud / Apple Intelligence (`android_copy_lint.py`) |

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

**Platform:** both, separate code. The iOS files are iOS-only. NavBar's pale label is
iOS-only (Android uses Material's NavigationBar). Android's rating buttons in `KartenView.swift`
need the same spoken names via `.spokenAs`: Phase A.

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

**Platform:** effectively iOS only. Android's shim already renders `.tertiary` as `.secondary`.
`FlashcardPreviewOptionsView.swift` is a shared file, so swapping its styles is safe to compile
but changes Android pixels too (to the same thing it already shows). Android: check on merge.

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

**Platform:** iOS only. Android's `LibraryView.swift` is its own flat Material list and doesn't
show user deck rows with stats yet. When it does (parity task), copy this phase's *outcome*
(steady columns, stats behind long press/swipe), not iOS's grouped-section layout. Better still,
make the fixed `SavedDeckRow` a shared view if its types are in the core.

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

**Platform:** both. Android's `KartenView.ratingColor` paints Again/Hard/Good/Easy red, orange,
green and blue, so three of the four are gender hues. Put the rating colours in **one shared
place** (e.g. a `RatingPalette` beside `GenderPalette` in `GrammarPalette.swift`, which both apps
compile; Android needs an `ld-` colour asset per new `Color(light:dark:)`:
`scripts/android_colors.py`). iOS uses it here, Android in Phase A. The card-jump fix is iOS
layout code. Check Android for the same jump in Phase A.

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

**Platform:** the level card and stat tiles are iOS-only (Android's Home has neither yet). The
Grammar row rule (German name on line 1, English gloss as subtitle) is for both. Android's
`GrammatikView.swift` rows get it in Phase A.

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

**Platform:** the language rule is for both apps. Android already titles "Grammatik" where iOS
says "Grammatik · Grammar", so they already disagree. The title *style* is per platform: large
titles on iOS, the Material top app bar on Android (leave Skip's default). The Library picker move
is iOS-only.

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

**Platform:** iOS visuals. `ThemeEnvironment.swift` is a **shared file**, so the change must
compile under Skip (see "iOS and Android"), and Klar must stay unchanged (the only theme Android
offers today). Android: check on merge. Android has no grouped clip, so when it gets the other
themes (parity task 9.x) the square Bauhaus rows come for free if they go through the same
modifier.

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

Both decisions are product choices for **both apps**. Android's Home already leads with "Today"
(the next exercise first, `v2-home.jpg` in `docs/android-parity/shots/` on `android-port`). That's
a working example of option A.

**8b. Flashcard setup before every session.** Six choices, Start below the fold on first open
(`Features/Cards/FlashcardPreviewOptionsView.swift`, `13-card.png`, `14-card-setup2.png`).
Options:
- A (recommended): remember the last choices per deck. Show the deck, "Start", and an "Options"
  disclosure. First open of a deck still shows everything.
- B: a setting, "Skip setup when I've studied this deck before", off by default.

`FlashcardPreviewOptionsView.swift` is shared, so 8b lands on Android too. Store "last choices"
through `SharedDefaults.store`, not `UserDefaults.standard` (on Android the package's own defaults
are a file the app never writes; `check_android.sh` enforces this).

---

## Phase A — Android follow-ups (branch `android-port`)

**Objective:** the fixes that apply to both platforms, done in Android's own screens. Do this after
the matching iOS phase lands on main and main is merged into `android-port`.

**Before starting:** the swift-android-skip skill (emulator, `px.py`, the Pixel rules). Check
`git status` in `~/ws/die-kartei-android` first: other threads work there (there were uncommitted
edits to `FaelleView.swift` and `.githooks/pre-push` when this doc was written). Do tap-throughs
that rate cards on the **emulator**, not Kyle's Pixel (they change his study data).

| Item | After iOS phase | Android file | Change |
|---|---|---|---|
| A1 Spoken names | 1 | `KartenView.swift` (+ any icon-only control in study screens) | `.spokenAs("Again")` etc.; `android_a11y_lint.py --strict` passes; `docs/android-parity/tools/device/a11y_dump.py` shows no symbol names |
| A2 Rating colours | 4 | `KartenView.ratingColor` | use the shared `RatingPalette`; no gender hues next to a gendered word |
| A3 Card jump | 4 | `KartenView.swift` | reserve the rating row's height; card frame equal front/back (`px.py ui`) |
| A4 Grammar rows | 5 | `GrammatikView.swift` | German name line 1, English gloss subtitle; no truncation at font scale 2.0 |
| A5 Headings | 6 | all tab views | Kyle's title-language choice; section headers German · English |
| A6 Shared files | 2, 7 | — | `scripts/check_android.sh --full`, emulator pass over screens using `FlashcardPreviewOptionsView` and themed rows, light + dark |
| A7 Back | — | study sessions, sheets | system back mid-session behaves like iOS's Close (pause/confirm, no lost progress) |
| A8 Tap targets | — | rating buttons, chips | ≥ 48 dp |

**Verify:** emulator shots of each changed screen in light and dark at font scale 1.0 and 2.0,
logcat free of FATAL, `check_android.sh --full` green. Add the shots to
`docs/android-parity/shots/` and tick the items in `docs/ANDROID_PARITY_TASKS.md` if one matches.

**Done when**
- [ ] A1–A8 ticked (or marked "n/a" with the reason)
- [ ] Contrast ≥ 4.5:1 on the changed screens in both modes

---

## Changelog

- 2026-11-30: Added platform notes per phase, the iOS/Android guideline table and Phase A.
- 2026-11-30: Doc written from the UI review (`~/ws/kartei-ui-review/`). Nothing implemented yet.
