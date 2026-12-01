# UI Polish (iOS and Android)

Fixes from two UI reviews: iOS (Nov 30, main @ `ef43ce3`, iPhone 17 simulator, iOS 27.2) and
Android (Dec 1, `android-port` @ `6e8758c`, arm64 emulator, Android 17), both in light, dark, the
biggest text size and (iOS) the Bauhaus theme. Each phase is a unit one agent can take.

- **Branch:** `ui-polish` (worktree `~/ws/die-kartei-uipolish`). It carries `android-port`
  merged in, because the Android refactor split many iOS screens into shared row files. Work on
  this branch, and merge `origin/android-port` in again before each phase.
- **Evidence:** `~/ws/kartei-ui-review/`. iOS shots in `shots/`, Android shots in `android/`
  (`a*` light, `b*` dark, `c*` font scale 200 %). Cited per phase.
- **Status:** ☐ not started. Phases 1–7 are agent-ready. **Phase 8 needs Kyle's choice first.**

### How to work this doc

1. Take **one phase**. `git status` in this worktree and in `~/ws/die-kartei-android` first:
   other threads work in both.
2. Fix **shared files first** (they fix both apps at once), then each app's own shell.
3. Run the verify step on **both** platforms, tick the boxes, add a changelog line at the bottom.
4. A change a learner will notice gets one bullet in `unreleased` in
   `german-ai-flashcards/Resources/whats_new.json` (CLAUDE.md, "What's New maintenance").
5. Commit per phase. Commits that touch iOS files must keep `scripts/check_android.sh` green
   (the pre-push hook runs it). Push the branch. **Don't merge to main or android-port**; Kyle
   decides when.

---

## One design, two platforms

Since the Android refactor (parity tasks 2.x–8.x), **most of what you see is the same SwiftUI
code on both phones**. iOS screens were split into a thin per-platform shell plus shared row
files that Android compiles through symlinks (`DieKarteiAndroid/shared_views.txt`, 184 files).
Skip Fuse renders the shared code as Jetpack Compose / Material 3 on Android.

So most of Apple's rules carry over: they're really accessibility and clarity rules that Material
shares, and in most places one fix in a shared file lands on both phones.

**The same on both platforms (fix once, in shared code where possible):**
- Contrast: 4.5:1 for text, 3:1 for large text and icons (WCAG; HIG and Material both cite it).
- Every icon-only control has a spoken name.
- Colour never carries meaning alone, and the gender colours are only for der/die/das.
- Text scales (Dynamic Type / font scale) and wraps on word boundaries, never mid-word.
- Content first: the main action on a screen is reachable without scrolling.
- Consistency: one header pattern, one heading-language rule, steady columns in lists.
- Short labels aren't truncated at the default size.

**Where the platforms differ (each app keeps its own native chrome):**

| | iOS (HIG) | Android (Material 3) |
|---|---|---|
| Min tap target | 44×44 pt | **48×48 dp** (stricter) |
| Tab bar | Die Kartei's custom `NavBar` (`App/NavBar.swift`) | Material `NavigationBar` from Skip's `TabView`. Leave it to the system |
| Titles | large title that collapses | top app bar; Skip maps `navigationTitle` |
| Lists | grouped inset sections (the iOS 27 ~21pt clip is iOS-only) | flat Material list, no grouped clip |
| Secondary text | `.secondary`/`.tertiary` label colours | SkipUI's `.secondary`; the shim maps `.tertiary`/`.quaternary` → `.secondary` (`SharedViews/IOSViewShims.swift`) |
| Back | Close button, edge swipe | system back gesture. `CardPlayerView` keeps the place on back (`.onDisappear { leave() }`); keep it that way |
| Spoken name | `.accessibilityLabel` | `.spokenAs("…")` / `Label(_, decorativeSystemImage:)`. A plain `accessibilityLabel` on an image adds a node *next to* the symbol name. `scripts/android_a11y_lint.py --strict` enforces it |
| Big text | Dynamic Type, AX sizes | font scale to 200 % (`adb shell settings put system font_scale 2.0`, back to `1.0`) |
| Themes | Klar, Sanft, Kritzel, Grundform | Klar only (other themes are parity task 9.x) |
| Copy | | no iPhone / iCloud / Apple Intelligence (`android_copy_lint.py`) |

**Rules for shared files** (they must still build under Skip): no `private` on
`@State`/`@Environment`, no private view types, `#Preview` under `#if !os(Android)`, no `Grid`
(there's a stand-in), no `AccessibilityTraits` array literals (`[.isButton, .isSelected]` crashes
Android; use `.isButton.union(.isSelected)`), settings through `SharedDefaults.store`, and a colour
asset for every new `Color(light:dark:)` (`scripts/android_colors.py`). Full list: the
swift-android-skip skill. iOS-only code moves to a sibling `+Platform` file with the same names on
both sides.

**Theme rules (iOS):** use the tokens (`.themedListRow()`, `.themedCard()`,
`.themedSectionHeader()`, `theme.innerRadius(_)`, `.tint`; `docs/theme-upgrade.md` §3). Check iOS in
all four themes (`-app.theme klar|sanft|kritzel|grundform`), light and dark. Mac twins (`+macOS`
files) get the same change; the Mac build must stay green.

---

## Phase 0 — Setup and baseline (once per agent)

**iOS simulator**
- Disk: `df -h ~` (a fresh DerivedData is ~3 GB; reuse an idle one, see the die-kartei-ios skill;
  the review's is `~/.hermes/cache/scratch/uireview/dd`).
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project
  german-ai-flashcards.xcodeproj -scheme german-ai-flashcards -destination 'platform=iOS
  Simulator,id=<udid>' -derivedDataPath <dd> -skipPackagePluginValidation -skipMacroValidation`
- Boot a shut-down simulator (the review used iPhone 17 `9F97E659-61A8-429C-80AA-26062F8EFD04`),
  install, `simctl spawn <udid> defaults write kyle-essenmacher.german-ai-flashcards
  hasSeenOnboardingV2 -bool YES` (and `hasSeenOnboardingWizard`), launch with
  `-screenshots.debugFill 1` twice (the first shows What's New). Shut it down when done.
- Drive with `~/.hermes/skills/software-development/product-docs-site/scripts/ios_sim.py`
  (`DOCS_SIM_UDID`, `DOCS_RAW`): `ls`, `tap`, `tapxy` (points), `swipe up`, `shot`. iPhone 17 tab
  bar y≈833: Home 57, Grammar 153, Library 249, Settings 345.
- Variants: `simctl ui <udid> appearance dark|light`, `simctl ui <udid> content_size
  accessibility-large|large`, `-app.theme grundform`, `-home.showAllActivities 1`.
- Pitfalls: the "Enjoying Die Kartei?" sheet (tap 200,563); `tap Start` matches any "start" label,
  so read the point from `ls`.

**Android emulator** (read the swift-android-skip skill first)
- Take the emulator lock: `mkdir ~/.hermes/cache/scratch/kartei-emulator.lock` (fails = someone
  has it; wait). `rmdir` it when done. **Use `emulator-5554`, not Kyle's Pixel**: flashcard
  tap-throughs rate real cards.
- Build/install: `skip app launch --android` with `ANDROID_SERIAL=emulator-5554` (background), or
  `adb -s emulator-5554 install -r DieKarteiAndroid/.build/Android/app/outputs/apk/debug/app-debug.apk`
  when the APK is newer than the last code commit. Package `com.kessenma.diekartei`.
- Drive with a copy of the skill's `scripts/px.py` in your shot folder (it saves shots next to
  itself): `PX_SERIAL=emulator-5554 python3 px.py 'tap TEXT ; ui ; shot NAME ; xy X Y ; fatal'`.
  1080×2400 at 420 dpi: tab bar y≈2274 (Home 127, Grammar 403, Library 677, Settings 953).
- Variants: `adb -s emulator-5554 shell cmd uimode night yes|no`,
  `adb … shell settings put system font_scale 2.0` (back to `1.0`).
- Tap targets: `adb … shell "uiautomator dump /data/local/tmp/u.xml; cat /data/local/tmp/u.xml"`
  and read `bounds`; 48 dp = **126 px** on this emulator.
- Spoken names: `docs/android-parity/tools/device/a11y_dump.py`.
- Gates before pushing: `scripts/check_android.sh` (`--full` if KarteiStore changed).

**Contrast:** measure with PIL on the screenshots (darkest text pixel vs most common background
pixel in a box around the text). The review's numbers below come from that.

---

## Phase 1 — Spoken names and tap targets

**Objective:** every icon-only control has a spoken name and a full-size tap target on both apps.

**Found**
- iOS: the flashcard ✗/✓ read as "Close"/"Selected" (`shots/16-card-back.png`). Android already
  says "Didn't know"/"Knew it" (`CardPlayerView.swift` L419–426, `.spokenAs`): copy its wording.
- iOS: inactive tab labels are pale blue, 1.79:1 (`shots/01-home.png`). `App/NavBar.swift` L235
  resolves `.secondary` against the tint. Android's Material tab bar is fine (10.8:1).
- Android: the study screen's top icons are **16 dp** (Close, Pause, Card options: 42×42 px), the
  ✗/✓ are 40 dp, prev/next 44 dp (`android/a52-back.png`). The minimum is 48 dp.

**Changes**
1. iOS: `CardDeckView+Quiz.swift` `quizButtons`, `CardDeckView+Leitner.swift` (~L75–125),
   `FullscreenCardView.swift` (~L405–420): `.accessibilityLabel("Didn't know")` / `("Knew it")`,
   plus the `.isSelected` trait when chosen.
2. iOS: NavBar unselected → `Color.secondary` explicitly. Check Grundform.
3. Android: `CardPlayerView.swift` top-bar buttons and rating/prev/next get a 48 dp hit area
   (`.frame(minWidth: 48, minHeight: 48)` + `.contentShape(Rectangle())`), keeping the icon size.
4. iOS: check the top-bar icons (Close, Pause, Aa) reach 44 pt the same way.
5. Sweep the other icon-only buttons in `Features/Cards/` (iOS) and the Android study screens.

**Verify:** `ios_sim.py ls` and `a11y_dump.py` show names, not symbol names; uiautomator bounds
≥ 126 px; `android_a11y_lint.py --strict` passes.

**Done when**
- [ ] No icon-only control in a study session reads as a symbol name, on either app
- [ ] iOS controls ≥ 44 pt, Android ≥ 48 dp
- [ ] iOS inactive tab label ≥ 4.5:1 in every theme, light and dark

---

## Phase 2 — Readable secondary text

**Objective:** text meant to be read passes 4.5:1 on both apps, in light and dark.

**Found**
- iOS light: 1.7–1.8:1. Flashcard setup helper lines, Library dates, the icon legend
  (`shots/13-card.png`, `09-library.png`). 163 uses of `.foregroundStyle(.tertiary|.quaternary)`.
- Android light: **3.6:1** everywhere secondary (dates, card counts, the legend, setup helper,
  "Tap to see Answer", Home subtitles). One grey for all, since the shim maps tertiary →
  secondary. Android dark is fine (5.6–6.0:1).

**Changes**
1. iOS: for each tertiary/quaternary use, sentence or value → `.secondary`; glyph, chevron or
   divider → leave it. Keep hierarchy with weight/size, not paler grey. Start with the measured
   screens, then sweep (`grep -rnE 'foregroundStyle\(\.(tertiary|quaternary)\)'`), one commit per
   folder. Many of these files are now shared (e.g. `LibraryRows.swift`,
   `FlashcardPreviewOptionsView.swift`), so check those on Android too.
2. Android: find where SkipUI's `.secondary` gets its light-mode colour (likely Material
   `onSurfaceVariant` or an alpha on `onSurface`) and darken it for light mode only, in one place
   (the shim or `AppTheme+Platform.swift`), to ≥ 4.5:1 on the ground and on card surfaces.
   Don't touch dark mode.

**Verify:** re-measure the spots above on both apps, light and dark.

**Done when**
- [ ] iOS measured spots ≥ 4.5:1; remaining tertiary uses are decorative (count in the changelog)
- [ ] Android secondary text ≥ 4.5:1 in light, dark unchanged
- [ ] Hierarchy still reads on Settings, Library, the flashcard setup

---

## Phase 3 — Library deck list

**Objective:** the deck list reads as one clean list with steady columns on both apps.

**Found (both apps unless marked)**
- The ⓘ stats column only exists on decks with results, so chevrons and badges move sideways;
  Android adds a vertical divider before it (`shots/09-library.png`, `android/a30-library.png`,
  `a31-library2.png`). It lives in each shell: iOS `UnifiedLibraryView.swift` ~L158, Android
  `LibraryView.swift` ~L155.
- "1 cards": `LibraryRows.swift` L57 (shared).
- The icon legend breaks mid-word at big text ("Ex-amples", "Con juga tion s"):
  `DeckIconLegend`, `LibraryRows.swift` L14 (shared). (`shots/32-ax-library.png`,
  `android/c30-big-library.png`)
- iOS only: "Mix decks" has a rounded top and square bottom, the decks section square corners
  (legend row inside the same Section), and rows have 0 vertical insets.

**Changes**
1. Shared (`LibraryRows.swift`): the plural ("1 card"), and the legend hidden at accessibility
   sizes (iOS `dynamicTypeSize.isAccessibilitySize`; if SkipUI lacks it, let each item wrap
   whole, or have the shell decide).
2. Both shells: drop the ⓘ column. Stats go to a long press / context menu and a swipe action
   ("Stats"), which both apps already use for Share/Course/Delete. If it stays, reserve its width
   on every row.
3. iOS: "Mix decks" in its own Section, the legend as the decks Section header, row insets top and
   bottom 8. Check Grundform (rows through `.themedListRow()`).

**Verify:** both apps, light/dark/biggest text, decks with and without results. Swipe actions still
work; stats reachable on both.

**Done when**
- [ ] Chevrons and badges line up on every row, both apps
- [ ] "1 card", no mid-word breaks at the biggest text
- [ ] iOS corners consistent in every theme

---

## Phase 4 — Study screen colour and stability

**Objective:** right/wrong never borrows the gender colours, and the card doesn't jump when flipped.

**Found (both apps)**
- ✗/✓ are red/green next to gender-coloured words (`shots/16-card-back.png`,
  `android/a52-back.png`). The gender palette is der blue, die red, das green.
- Android Anki ratings Again/Hard/Good/Easy are red/orange/green/blue
  (`CardPlayerView.ratingColor`, ~L703, also the summary ~L665–696). Check iOS's Anki buttons.
- The card moves on flip: ~30 pt on iOS, ~27 dp on Android (`android/a51-front.png` vs
  `a52-back.png`), because the rating row appears and the card resizes.
- iOS: the "Noun" / "Verified" pills are coloured fills (`ValidationBadgeView.swift`, shared).

**Changes**
1. One shared `RatingPalette` beside `GenderPalette` in `Models/Grammar/GrammarPalette.swift`
   (shared), with an `ld-` colour asset per colour on Android. Recommended: ✗/✓ in the tint,
   outlined when unchosen and filled when chosen; Anki's four as one hue at four strengths, or
   orange → teal. Never red/green/blue/gold.
2. iOS: `CardDeckView+Quiz.swift`, `+Leitner.swift`, `FullscreenCardView.swift` use it.
   Android: `CardPlayerView.swift` uses it. Android's Perfekt drill (questions.md #4) can follow.
3. Reserve the rating row's height on the front of the card on both (hidden, not absent;
   `.accessibilityHidden(true)`), and give front and back the same card frame.
4. Pills: neutral unless the pill *is* a gender (`ValidationBadgeView.swift`, shared).

**Verify:** the card's frame is equal front/back (`ios_sim.py ls`, uiautomator bounds) in Default,
Anki and Leitner on both apps, and full screen on iOS. Light and dark.

**Done when**
- [ ] No gender hue on rating controls or pills, both apps
- [ ] No jump on flip, every mode, both apps
- [ ] Before/after shots shown to Kyle (the rating must still be obvious at a glance)

---

## Phase 5 — Truncation and wraps

**Objective:** no ellipses on short labels at the default size, and wraps only on word boundaries
at the biggest size.

**Found**
- Level card: "Level 14 · Sprachfreund (Language…" on iOS, "Level 4 · Anfänger" cut at 200 % on
  Android. `LevelCardLabel`, `Features/Home/LevelCardRows.swift` L28–32 (shared), `lineLimit(1)`.
- Week stat tiles: "Cards rev…", "+…", "Gramma…" on iOS. `WeekStatTile`,
  `Features/Home/WeekInReviewContent.swift` ~L210–231 (shared).
- Grammar case rows wrap mid-phrase ("Akkusativ · The / direct object") on both
  (`shots/07-grammar.png`, `android/a20-grammar.png`). The title is built in each shell: iOS
  `GrammarHubView.swift` ~L209, Android `KasusPathViews.swift` ~L96, into the shared
  `GrammarShelfRow` (`Features/Grammar/Shared/GrammarLauncherRow.swift`).
- Android at 200 %: segmented pickers break mid-word ("Deck s", "Chat s", "Read ing", "Wee k",
  "Mont h"); tab labels "Gramm ar"; Settings trailing values cut ("A1 ·", "In")
  (`android/c10–c40`).

**Changes**
1. Level card: English rank on a second line (or dropped where the German is clear); 2 lines
   allowed at big sizes.
2. Stat tiles: shorter titles ("Reviewed", "Words", "Grammar"), the delta under the value, and a
   2-column fallback (`ViewThatFits`) at big sizes.
3. Grammar rows: German name as the title, English role as `GrammarShelfRow`'s subtitle, in both
   shells (a small shared helper keeps them from drifting).
4. Android big text: segmented pickers with long labels become a menu picker at big font scales
   (or shorter labels); tab labels capped at ~1.3× (iOS caps tab-bar text too); Settings
   trailing values drop below the title when they don't fit.

**Verify:** iOS at default and AX-Large (iPhone 17, and 17e if free); Android at 1.0 and 2.0.

**Done when**
- [ ] No "…" on these screens at the default size, either app
- [ ] No mid-word breaks at the biggest size, either app

---

## Phase 6 — Header consistency

**Objective:** the four tabs share one header pattern, and section headers follow one language rule.

**Found (both apps; the Android refactor copied iOS here):** Home has a large "Home"; Grammar a
large "Grammatik · Grammar"; Library a small "Library" with the picker underneath (Android) or in
the nav bar (iOS); Settings a big gear + "Settings" (`SettingsHeader.swift`, shared). Section
headers mix "Fortschritt · Progress" and "Weiter · Up next" with English-only "Your Streak", "This
Week", "Up Next" (`TodayRows.swift`, `WeekInReviewContent.swift`, `StreakCalendarView.swift`, all
shared).

**Rule** (CLAUDE.md: German for identity words and headings, plain English for explanation):
section headers German · English everywhere. Tab titles: **ask Kyle**. Recommended: German · English
like Grammar already does on both apps.

**Changes**
1. Section headers: fix in the shared files once; both apps follow.
2. Title style: one style on all four tabs per platform (iOS large titles; Android whatever
   Skip's top app bar does, as long as all four match). Library's picker sits under the title on
   both (Android already does; questions.md #3).
3. Settings: keep the big-icon header (Kyle likes it, per iOS `SettingsView.swift`'s comment) but
   match its title to the other tabs' size and language.

**Done when**
- [ ] Kyle's title-language choice noted here
- [ ] All four tabs match, on each app
- [ ] Every section header follows the rule (list any exceptions and why)

---

## Phase 7 — Bauhaus without the pills (iOS; after Phase 3)

**Objective:** Grundform screens are square like the Home tiles, not ~21pt outlined capsules.

**Found:** `shots/40-bh-home.png` (square tiles, good) vs `41-bh-grammar.png`,
`42-bh-library.png`, `43-bh-settings.png`. `ThemedListRow` (`Features/Shared/ThemeEnvironment.swift`,
shared) rounds Grundform rows on purpose to match iOS 27's grouped clip; theme-upgrade.md §3 says
the real fix is leaving grouped chrome. Settings headers aren't uppercase Futura on Grundform.

**Changes:** on Grundform (and Kritzel if it helps), render Settings, Grammar and Library with
`.listStyle(.plain)` plus the theme's own section spacing and headers. Klar stays grouped and
pixel-identical. Route every section header through `.themedSectionHeader()`.

**Platform:** iOS visuals. `ThemeEnvironment.swift` is shared: keep it building under Skip, and
Klar (Android's only theme) unchanged. When Android gets the themes (parity 9.x), Material lists
have no grouped clip, so square rows come for free through the same modifier.

**Done when**
- [ ] Grundform rows square on Settings, Grammar, Library
- [ ] Klar pixel-identical on iOS, Android unchanged (one emulator shot per tab)

---

## Phase 8 — Needs Kyle (proposals only until he picks)

Product choices for **both apps**: the Android refactor gave Android iOS's Home and setup screen,
so a choice here changes both. Prototype on a throwaway branch, send shots of both, stop.

**8a. Home order.** "Up Next → Start" is about three screens down on both apps, under the level
card, a full streak calendar and This Week (iOS `HomeHubView.forYouList`, Android
`HomeView.swift` ~L72–92; `android/a10–a12`). The streak shows three times.
- A (recommended): Up Next first, then the level card, a one-week streak strip (tap → month), then
  This Week.
- B: same order, the calendar collapsed to a week strip.
- C: a setting "Home starts with: Next exercise / Progress", default Progress.

**8b. Flashcard setup before every session.** Six choices before Start; on Android the study mode
didn't keep the last pick between two openings (Default → back to Anki). Shared
`FlashcardPreviewOptionsView.swift`; iOS `13-card.png`, Android `a50-setup.png`.
- A (recommended): remember the last choices per deck (through `SharedDefaults.store`); show the
  deck, Start, and an "Options" disclosure.
- B: a setting "Skip setup when I've studied this deck before", off by default.

Also for Kyle (Android): the setup screen's card-stack picture renders as a blank pale shape
(`android/a50-setup.png`); fix or drop it on Android.

---

## Changelog

- 2026-12-01: Android review (android-port @ `6e8758c`, emulator, light/dark/200 %) added; phases
  rewritten for the shared views; branch merged with android-port.
- 2026-11-30: Platform notes and an Android phase (now folded into each phase).
- 2026-11-30: Doc written from the iOS UI review. Nothing implemented yet.
