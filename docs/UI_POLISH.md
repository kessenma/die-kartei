# UI Polish (iOS and Android)

Fixes from two UI reviews: iOS (Nov 30, main @ `ef43ce3`, iPhone 17 simulator, iOS 27.2) and
Android (Dec 1, `android-port` @ `6e8758c`, arm64 emulator, Android 17), both in light, dark, the
biggest text size and (iOS) the Bauhaus theme. Each phase is a unit one agent can take.

- **Branch:** `ui-polish` (worktree `~/ws/die-kartei-uipolish`). It carries `android-port`
  merged in, because the Android refactor split many iOS screens into shared row files. Work on
  this branch, and merge `origin/android-port` in again before each phase.
- **Evidence:** `~/ws/kartei-ui-review/`. iOS shots in `shots/`, Android shots in `android/`
  (`a*` light, `b*` dark, `c*` font scale 200 %), screen recordings and frame strips in
  `animation/`. Cited per phase.
- **Animation inventory:** `docs/ui-polish/ANIMATION_INVENTORY.md`: every animation the Android
  app compiles, checked against the SkipUI source, with file:line evidence. Phases M1–M5 fix it.
- **Status:** ☐ not started. Phases 1–7 and M1–M5 are agent-ready. **Phase 8 needs Kyle's choice
  first.**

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
6. **One agent at a time.** Phases share this worktree, the SwiftPM/gradle caches, the
   simulator and the emulator. Don't run two phases in parallel.
7. Fill in the Progress table below when a phase is done (commit hash) or partly done ("part:
   hash" plus what's left in that phase's Done-when list).

### Order and progress

| # | Phase | Needs | Status |
|---|---|---|---|
| 1 | Phase 1 — Spoken names and tap targets | – | ✅ bd56400 |
| 2 | Phase M1 — The card flip | – | ✅ 1fd9a0f, abb518e, 4655c4d |
| 3 | Phase 4 — Study screen colour and stability | M1 (the flip view and still column land there first) | ✅ fe39678, 1ade90c |
| 4 | Phase 2 — Readable secondary text | – | part: e255266…07bcd7e (iOS, 24 commits), 652165c (Android); iOS light grey is Kyle's call |
| 5 | Phase M2 — Things that pop | – | ✅ ddbc275 (lesson-page fade-out left) |
| 6 | Phase M3 — Answer feedback motion | – | part: 9d5b75a, 0372e4d (ending blocks' wrong block: shake not seen on Android) |
| 7 | Phase M4 — Springs and the motion helper | M1 (reuse its easing) | ✅ 075a0ad |
| 8 | Phase 3 — Library deck list | – | ✅ deb73e2, fc52ab0 |
| 9 | Phase 5 — Truncation and wraps | – | ✅ 7c92404, 5ad7e4e |
| 10 | Phase M5 — Download progress, read-aloud | – | ✅ c448dba, b0e6ea2, 6f25c62 |
| 11 | Phase 6 — Header consistency | Kyle's title-language answer | ☐ |
| 12 | Phase 7 — Bauhaus without the pills | Phase 3 | ✅ 25fda40 |
| – | Phase 8 — Needs Kyle | Kyle's picks; prototype only | prototype merged to main behind switches, today's layout by default (9fd1e43, c7f2d8d, ba58027); waiting on questions.md Q2–4 |

Phase 0 is setup, done once per agent, not a row. The order puts the most-seen problems first;
any row whose Needs are done may go earlier.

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
| Secondary text | `.secondary`/`.tertiary` label colours | SkipUI's `.secondary` (Material `onBackground` at 60 %; its light-mode value is set in `Main.kt` `readableSecondaryText`); the shim maps `.tertiary`/`.quaternary` → `.secondary` (`SharedViews/IOSViewShims.swift`) |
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

## Motion on Android: how Skip animates

SwiftUI animation code runs on Android, but SkipUI implements it differently, so the same code
feels different. The full table with evidence is in `docs/ui-polish/ANIMATION_INVENTORY.md` §0–1.
What every motion phase needs to know:

1. **Transitions only run in a stack whose children all have an `.id`.** SkipUI's H/V/ZStack
   switch to Compose `AnimatedContent` (what applies `.transition`) only when every child carries
   an `.id` (`skip-ui …/Containers/ZStack.swift` ~L42–56, `VStack.swift` ~L90–157). `ForEach`
   children, `if/else` branches, `.overlay {}` and `ScrollView` content never qualify, so most
   `.transition(...)` calls and SwiftUI's default fade **pop** on Android. A lone `.id`'d child in its
   own `ZStack` does animate in and out.
2. **Every spring is a tween with `EaseInOutBack`.** `.spring`, `.snappy`, `.bouncy`, `.smooth`
   (`Animation/Spring.swift` ~L23–118): damping is ignored, the value first moves ~10 % the
   *wrong way*, then overshoots. Only `.interpolatingSpring(mass:stiffness:damping:)` is a real
   spring (no delay or repeat on it). `.easeInOut`/`.easeOut`/`.linear` are faithful.
3. **No custom interpolation.** No `GeometryEffect`, `animatableData`, `keyframeAnimator`,
   `phaseAnimator`, `withAnimation(completion:)`, `contentTransition`, `symbolEffect`,
   `matchedGeometryEffect`. The app's shims for them are no-ops (`SharedViews/IOSViewShims*.swift`,
   `ShakeEffect.swift` L5–12). What does animate: opacity, offset, scaleEffect (anchor honoured),
   rotationEffect, rotation3DEffect, blur, colours, frame, padding, `Shape.trim`.
4. **`rotation3DEffect` is a per-view Compose `graphicsLayer`** whose camera distance comes from
   that view's own size, so nested rotations (card + counter-rotated face) get different
   perspectives and drift apart mid-turn.
5. Smaller: `scrollTo(_, anchor:)` ignores the anchor; Fuse puts `.delay` inside every
   `.repeatForever` cycle (staggered loops drift); `.sensoryFeedback(.impact(weight: .light))` is a
   full-strength thud.

**Rules for the motion phases**
- **One construction that's right on both platforms**, in the shared file, when it keeps iOS's feel
  (show Kyle a side-by-side). Otherwise an `#if os(Android)` branch or a `+Platform` file, so iOS
  is untouched.
- **A small shared `Motion` helper** (e.g. `Features/Shared/Motion.swift`, shared) holds the
  per-platform curves: on iOS the springs as now, on Android `.easeOut(duration:)` or
  `.interpolatingSpring(...)`. Call sites ask for `Motion.snappy`, not `.snappy`.
- **Material motion** for Android-only choices: easing out for things entering, in for things
  leaving, 200–300 ms for small elements, 300–500 ms for large ones; nothing winds up before it
  moves.
- **Record, don't guess.** Every motion phase records before and after on both platforms (Phase 0,
  "Recording") and compares frame strips. A build that compiles hasn't proven a motion fix.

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

**Recording (motion phases).** The mobile-ui-audit skill has the scripts: `rec_android.sh` /
`rec_ios.sh` (record while tapping), `motion.py` (which frames move), `strip.py` (frames side by
side). Android: `adb shell screenrecord --size 540x1200` while px.py taps, then ffmpeg at 20 fps
(`~/.hermes/tools/ffmpeg-*/ffmpeg`). iOS: `xcrun simctl io <udid> recordVideo` in the background,
stopped with SIGINT. Look at the frame strip of the moving frames, not the video.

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
- [x] No icon-only control in a study session reads as a symbol name, on either app
- [x] iOS controls ≥ 44 pt, Android ≥ 48 dp
- [x] iOS inactive tab label ≥ 4.5:1 in every theme, light and dark

**Done (bd56400).** Shared `DecorativeLabel.swift` has `minimumTapTarget()` (44 pt iOS / 48 dp
Android) and `accessibilityChoice(selected:)` (iOS takes off the "Selected" an SF checkmark adds
by itself). iOS: ✗/✓ read "Didn't know" / "Knew it" (Leitner: "Wrong, back to box 1" /
"Correct, to box N"), selected only once picked; prev/next/finish, Listen, Full screen, Card
options, rotate named; maker logo and gender symbol hidden. Tab bar idle labels are
`Color.primary.opacity(0.6)` (`Color.secondary` only reached 3.3:1 on the bar): 5.5–5.7:1 light,
5.9–6.8:1 dark over Klar/Sanft/Kritzel/Grundform. Top-bar icons 48×36 pt AX frames inside the
system's 44 pt glass capsule; taps 3 pt above and below the frame still hit (the toolbar sets the
item's frame at 36 pt tall). Android: the 16 dp gap let Pause's area cover Close's (32 dp left); now a
48 dp area each with no gap (126×126 px), rating/prev/next/Anhören explicit 48 dp. Left as is:
the conjugation table's speaker buttons (named "Listen to …", still small: a 44 pt row would
triple the table) and the picture face's buttons were changed but not checked on the device (no
pictured deck in the seed). Evidence: `~/ws/kartei-ui-review/polish/p1/` (`p1-before-after.png`,
`ios-tabbar-themes.png`).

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
  - [x] remaining tertiary uses are decorative (90 left: glyphs, chevrons, dividers, placeholders,
    fills, unselected/disabled states, the PDF export palette)
  - [ ] **left: iOS light mode.** Dark now 4.6–8.3:1, but light reaches 3.2–4.1:1 only, because
    iOS's own `.secondary` (secondaryLabel) is 3.2–3.7:1 on white/grouped grounds in every theme.
    Reaching 4.5 means an app-wide darker secondary grey on iOS (Kyle's call, questions file).
- [x] Android secondary text ≥ 4.5:1 in light, dark unchanged
- [x] Hierarchy still reads on Settings, Library, the flashcard setup

**Done in part (e255266…07bcd7e iOS, 652165c Android).** iOS: 108 sentence/value uses of
`.tertiary` → `.secondary` in 59 files (one commit per feature folder; glyphs, chevrons, dividers
and placeholders such as the composer/journal placeholders, `•`, `=`, `/`, `· · ·` kept). Measured
(contrast.py, iPhone 17 sim, Klar/Sanft/Kritzel/Grundform): Library legend and setup helper lines
light 1.7–2.3 → 3.2–4.1:1, dark 2.2–2.7 → 5.7–8.3:1; Library dates light 1.8 → 3.9–4.0:1,
dark 2.2–2.3 → 4.6–5.2:1. Android: SkipUI draws `.secondary` as Material `onBackground` at 60 %
alpha (M2 `ContentAlpha.medium`), so one change in `Main.kt` (`Material3ColorScheme`, light only:
`onBackground` 80 % of the way to black) lifts every secondary line: Home subtitles 3.53 → 5.35,
legend 3.51 → 5.38, dates/card counts/setup helper/Settings values 3.67 → 5.58, „Tap to see
Answer“ on the card 3.62 → 5.52:1; dark re-measured unchanged (4.90–5.99:1). Primary text goes from
#30323B to near-black (12 → 19.8:1); titles still read clearly above the grey. Evidence:
`~/ws/kartei-ui-review/polish/p2/` (`p2-before-after.png` setup, `p2-library-before-after.png`,
`ios-*-ratios.txt`, `and-*-ratios.txt`).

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
- [x] Chevrons and badges line up on every row, both apps
- [x] "1 card", no mid-word breaks at the biggest text
- [x] iOS corners consistent in every theme

**Done (deb73e2, fc52ab0).** The ⓘ column stays (removing an entry point is Kyle's call, questions
file): shared `DeckRowTrailing` (`LibraryRows.swift`) draws the chevron and ⓘ, and a deck without
results keeps an invisible, unspoken 60.5 pt slot, so both shells line up. Measured chevron x:
iOS (iPhone 17, idb + pixels) 302.7 / 363.0 pt before → 302.7 pt on every row after, in all four
themes light and dark; Android (emulator, pixels) 775 / 934 px before → 775 px on every row. The
divider before ⓘ stays on both (it marks a second tap target and sits inside the reserved width).
ⓘ is named "Stats" on both (iOS read "Info", Android "Results") and its whole 60×44 pt column is
tappable on iOS (it was the 17 pt glyph). Stats is also a leading swipe action (after Share/Course)
and a long-press menu item on both apps, for decks with results; swipe Share/Delete unchanged.
At the biggest text (iOS accessibility sizes; Android font size ≥ 150 %, read through
`DeviceFacts.fontScale` → `BigText`, since the shim's `dynamicTypeSize` is always `.large`) the
empty slot goes and ⓘ narrows to 44 pt / 48 dp, so titles keep their room
("Softwareentwickler" whole at 200 %). "1 card". The legend is one line when it fits, else one
item per line (`ViewThatFits`, Android 200 %), and left out at iOS accessibility sizes. iOS: Mix
decks in its own Section (four corners), the legend as the decks Section's header, deck rows 8 pt
top/bottom; the chevrons are no longer read out ("Forward"). Left: at iOS AX XXXL one long
compound still breaks inside the word even on a full-width row ("Aufbauwortschat-z": the
headline is wider than the screen; Phase 5 territory). Seen, not changed: Android 200 % squeezes a
results row's date line to "20 · 14s (2.8s/card)" (Phase 5). Evidence:
`~/ws/kartei-ui-review/polish/p3/` (`p3-before-after.png`, `p3-bigtext-legend.png`,
`ios-after-themes.png`, `after-and-big.png`; swipe/long-press shots `*-swipe*`, `*-contextmenu*`,
`and-after-longpress.png`).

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
- [x] No gender hue on rating controls or pills, both apps
- [x] No jump on flip, every mode, both apps
- [ ] Before/after shots shown to Kyle (the rating must still be obvious at a glance) — sheets in
  `polish/p4/`; the colour pick is in questions.md

**Done (Phase 4).** Shared `RatingPalette` (`GrammarPalette.swift`): Anki's four are one ink-indigo
hue at four strengths (light 6158C7→332C84, dark 8780D5→D8D6F1; ld- assets on Android), every
step ≥4.5:1 as text on every theme's page; ✗/✓ and Leitner's Wrong/Correct are in the screen's tint. Shared
`ratingTile(_:chosen:)` draws every rating tile outlined while unchosen and filled once chosen
(label in `RatingPalette.onFill`); `neutralPill()` makes the word-class, validation and in-session
Leitner-box pills grey, and only "Should be der/die/das" keeps its gender colour
(`ValidationResult`). iOS: the rating row, the example line (speaker button laid out on both sides)
and the conjugations keep their slot on both faces (`keepsPlace(shown:)`, FlashCardView.swift), on
the deck screen and in full screen; this works for today's flip and for `adoptsSharedFlipCard`.
The verb back's sein/haben/trennbar/unregelmäßig pills are neutral too. Android's column already
held still (M1); it got the colours. Measured (label/card frame front → back, before → after):
iOS Default 283→251.7 pt (31 pt jump) → 251.7/251.7, Anki 284→221 (63) → 221/221, Leitner
271.3→214.7 (57) → 213.7/213.7, full screen 288.7→255.3 (33) → 255.3/255.3, light and dark, all
four themes, and `-flip.sharedCard 1`; Android card 709/764/676 px top, equal front/back before
and after. Evidence: `~/ws/kartei-ui-review/polish/p4/` (`p4-before-after.png`,
`p4-themes-rating.png`, `ios-flip-before-after-strips.png`).
Left: on Klar/Sanft/Kritzel/Grundform the deck screen's tint is the generating model's accent, not
the theme's (pre-existing `.tint(brandAccent)`); Gemma blue on Sanft's light beige measures 2.96:1
for the unchosen ✗ outline (the Next button there too), and white caption text on a chosen
Leitner tile in that blue is 3.56:1 (like the app's prominent buttons). Anki's "Didn't know" still wraps to two
lines on iOS (Phase 5). The setup screen's Leitner box distribution and the Library's word-class
colours keep their hues.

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
- [x] No "…" on these screens at the default size, either app
- [x] No mid-word breaks at the biggest size, either app

**Done (7c92404, 5ad7e4e).** New shared `Features/Shared/TextFit.swift` (linked into Android):
`WholeWordsText` (iOS: steps the size down AX5 → AX3 → AX1 → xxxLarge → default until the widest word
fits a line, measured by a small `Layout` under `ViewThatFits`; plain `Text` on Android, whose 200 %
never gets that wide), `RowOrStack` (icon and trailing marks on one line above the words at big text),
`TextFit.isBig` (iOS accessibility sizes / Android `BigText`, font ≥ 150 %) and
`.segmentedOrMenuPicker()`. Changes, both apps unless marked:
- Level card: "Level 14 · Sprachfreund", English rank on its own caption line; stacks at big text.
- Week tiles: titles "Cards reviewed" → "Reviewed", "Grammar drills" → "Grammar", "Words retained"
  → "Words" (the screen reader keeps the long names; "Active days" unchanged); the delta sits on the
  value line; one tile a row when two don't fit (iOS `ViewThatFits`, Android at ≥ 150 %).
- Grammar hub rows: German name as title ("② Akkusativ"), English role over the example as subtitle,
  from the shared `GrammarShelfText` (KasusHubRows.swift) in iOS `GrammarHubView` + `GrammarBereichView`
  topic rows and Android `KasusPathViews`; `GrammarShelfRow` and the Weiter card stack at big text.
- Settings rows (`SettingsPaneLabel`): the summary drops under the title at big text (or when it
  doesn't fit); whole-word titles.
- Library: whole-word deck titles ("Aufbauwortschatz" whole at AX XXXL); date and generation time
  stack when they don't fit. Android 200 %: rows with ⓘ lost their last line (the date squeezed to
  "20", or cut off): the row-high divider made the row measure its text too wide; at ≥ 150 % it is
  48 dp high now, and every row shows all its lines.
- Pickers, Android at ≥ 150 % only (accessibility fallback): Home streak range (Week/Month/3 Mo/Year),
  the streak legend's Items/Time, and the Library's Decks/Chats/Reading/Phrases become menu pickers.
  iOS keeps segmented controls (it caps their text). The legend's Less/More never wrap.
- Tab labels: Android caps their text at 1.3× (12 sp × 1.3, `BigText.tabLabelFont`); iOS `NavBar`
  labels stop growing at xxxLarge, with the large-content viewer on long press. Wording unchanged.
Verified: iOS iPhone 17 at large and AX XXXL (light; Grundform at large), Android emulator at 1.0 and
2.0 (light; dark at 1.0); Home, Grammar hub, Library, Settings scrolled through, crops read for
"…" and breaks. Evidence: `~/ws/kartei-ui-review/polish/p5/` (`p5-before-after.png`, `sheet-*`).
Left (seen, not changed): iOS AX XXXL — the streak calendar's month title hyphenates ("Decem-ber")
and its day cells show "…"; the system hyphenates long words in paragraphs and section headers
("Nachschla-gen", "Adjektiven-dungen") at syllables. At AX sizes each whole-word title picks its own
step, so neighbouring Settings rows can differ in size. Android 200 %: the Grammar tab's large title
reads "Grammatik · Gramm…" (Phase 6), the streak grid's weekday labels are clipped ("We"). Unit
screens' `GrammarTaskRow` doesn't stack yet. What's New untouched (at its cap, Q7).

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
- [x] Grundform rows square on Settings, Grammar, Library (25fda40; light and dark, Grammar Üben and
  Fortschritt, Library Decks and Reading; `polish/p7/p7-before-after.png`)
- [x] Klar pixel-identical on iOS, Android unchanged (one emulator shot per tab). PIL diff below the
  status bar: Klar and Sanft max 0 on all three tabs except the Library nav-bar picker's glass
  (max 1–2, the same noise two baseline runs show); Android max 0 on all three tabs.

Done how: `AppTheme.usesPlainLists` (Grundform) + `.themedListScreen(plain: true)` on the three tab
roots → `.listStyle(.plain)` on iOS and `\.themedListIsPlain` in the environment; `.themedListRow()`
then draws the theme's own corner, inset 16 pt; `.themedPlainInset()` (picker row, Library legend) and
`.themedSectionFooter()` (plain footers come out in body type inside the row card otherwise). Settings
headers now go through `.themedSectionHeader()` (words unchanged), which also gives Kritzel's Settings
its Noteworthy headers like its Grammar tab. Kritzel stays grouped: its 6 pt card is close to the
clip, so the change wouldn't read. Section headers pin while scrolling on Grundform (plain list).

---

## Phase M1 — The card flip (both apps; do first)

**Objective:** a flashcard turns over like a real index card on both phones. The text is printed on
the card: it turns with it, the back appears at the halfway point, and nothing winds up or spins
on its own.

**Found** (recordings in `~/ws/kartei-ui-review/animation/`)
- **Android deck cards don't flip at all.** The text swaps in one frame and the column around the
  card reflows (word-type pill, example line, rating row appear): `android-deck-flip-frames.png`,
  `flip1.mp4`. `CardPlayerView.swift` L333–336 calls `withAnimation { flipped.toggle() }`, but
  `StudyCardFace` (`DeckViews.swift` L106–220, Android-only) has no `rotation3DEffect`, so nothing
  animates.
- **Android Präpositionen and verb cards** (shared `PrepositionCardsView.swift` ~L355–381,
  `VerbPrepositionCardsView.swift` ~L263–273): the card first tilts the wrong way (EaseInOutBack
  standing in for the spring), overshoots past flat, the back face shows from the first frame, and
  the counter-rotated text gets a different perspective from the card, so it squeezes and turns out
  of step: `android-preposition-flip-frames.png`, `android-preposition-flip-mid.png`, `flip2.mp4`.
  **This is the "text spins on its own" effect.**
- **iOS** (`FlashCardView.swift` ~L358–431, the same nested construction): reads as one card
  turning, settling with a spring, but the two faces cross-fade during the first quarter
  (`ios-flip-frames.png`, `ios-flip.mp4`).

**Changes**
1. A shared `FlipCard` view (`Features/Shared/FlipCard.swift`, add to `shared_views.txt`): two faces
   in a `ZStack`, each with its own card background and **one** `rotation3DEffect`, the front from
   0° to 180°, the back from −180° to 0°. Opacity flips at 90° with
   `.animation(.linear(duration: 0).delay(d / 2), value: flipped)` on each face's opacity.
   Driven by `withAnimation(.easeInOut(duration: d))`, d ≈ 0.45. Sketch and SkipUI evidence:
   ANIMATION_INVENTORY.md §4.1. No counter-rotation, no nested 3D layers.
2. Android `CardPlayerView`/`StudyCardFace`: render the two faces through `FlipCard`. Hoist
   `revealed` (the article-quiz state) into the player so both faces read it. The hidden face
   gets `.accessibilityHidden(true)`.
3. Keep the column still: the word-type pill, example line and rating row hold their slots
   (`.opacity` instead of `if`, or fixed-height containers), the same fix as Phase 4 item 3.
4. Präpositionen + verb cards: replace the nested rotations with `FlipCard` (shared files, so
   both apps change; check the RealityKit scene on iOS still sits on the front face, see the
   comment at `PrepositionCardsView.swift` ~L144).
5. iOS `FlashCardView`: adopt `FlipCard` too **only if** Kyle prefers it in a side-by-side
   (it removes the early cross-fade, but the spring settle becomes an ease). Otherwise leave iOS
   alone. iOS can keep its spring through the `Motion` helper as long as the opacity switch
   still lands at 90°. Measure where 90° falls in the iOS recording.
6. If the delayed-opacity trick misbehaves on Android, the fallback is a `Task.sleep(d/2)` that
   flips a `showBack` state (timing-fragile; say so in the commit).

**Verify:** record the flip on both apps (deck card, Präposition card) in light and dark. In the
frame strip: (a) no frame shows the card turning the wrong way first, (b) the face changes only
when the card is edge-on, (c) the text keeps the card's perspective in every frame, (d) the
controls under the card don't move. Flip back too. TalkBack/VoiceOver reads only the visible face.

**Done when**
- [x] Android deck cards flip in 3D; Präpositionen/verb cards no longer wind up or spin the text
- [x] Face switches at 90° on both apps; the column doesn't reflow (Android deck column; the iOS
  deck card keeps today's flip until Kyle picks (item 5), and its ~30 pt column jump stays Phase 4
  item 3)
- [ ] Before/after strips for both apps in `~/ws/kartei-ui-review/animation/` and shown to Kyle —
  strips are there (`m1-*`); side-by-side in questions.md

**Done (M1).** Shared `Features/Shared/FlipCard.swift` (+ `FlipMotion`): two faces, one
`rotation3DEffect` each, no counter-rotation. iOS: one ease-in-out turn (0.45 s) with the faces'
opacity switched at d/2 by a delayed 1 ms tween. Android: the card turns in two halves of its own
(ease-in to edge-on, `Task.sleep(d/2)`, switch, ease-out flat) — the plan's Task.sleep fallback,
because SkipUI's delayed switch showed the back mirrored inside the Präpositionen pager and a plain
timed switch showed one mirrored frame on the emulator. Two Fuse rules found on the way: a modifier
animates only if its *own* arguments read the state `withAnimation` wrote (so `FlipCard` takes a
`Binding`), and an animated read left pending by the parent attaches to the next animatable
modifier (a no-op `.offset` absorbs it). Resets that skip the flip re-key the card
(`flipEpoch`). iOS `FlashCardView` keeps its spring flip: `FlashCardFlip.adoptsSharedFlipCard`
(false) or `-flip.sharedCard 1` (DEBUG) switches it for Kyle's comparison. Evidence:
`~/ws/kartei-ui-review/polish/m1/` (`m1-before-after.png`, `side-by-side/`).
Left: on iOS the Präposition card inside the page `TabView` still shows the back faintly
(cross-fade) during the first half of the turn; the deck card doesn't. Both constructions tried
did it there, so it looks like the pager; not chased further.

---

## Phase M2 — Things that pop instead of appearing (both apps' shared files)

**Objective:** feedback and summary cards fade/slide in on Android the way they do on iOS.

**Found** (ANIMATION_INVENTORY.md §2b): the transitions below don't run on Android because of the
`.id` rule (Motion on Android, point 1):
- **Verdict / why card in every Kasus drill** (`GrammarDrillShell.swift` ~L184–197): pops in and
  the inputs jump. **High: every answer.**
- Game summary cards (`ArticleGameView.swift` ~L81, `PrepositionCaseGameView.swift` ~L96,
  `MatchingGameView.swift` ~L76).
- Matching: matched tiles vanish and the column snaps (`MatchingGameView.swift` ~L188–191).
- Article/preposition game hint row (`ArticleGameView.swift` ~L220–226, same in
  `PrepositionCaseGameView`).
- Lesson paging (`KasusLessonView.swift` ~L62–66, inside a ScrollView), ending blocks' wrong
  block (`EndingBlocksFlat.swift` ~L36–40), the endings table reveal (`KasusEndingsView.swift`
  ~L921–941).

**Changes**
1. Put each conditional view in **its own** `ZStack` with an `.id` (e.g.
   `ZStack { if let answer { card.id(answer.id).transition(...) } }`), so the stack holds only
   id'd children. Driven by `withAnimation` or `.animation(_, value:)` on the stack.
2. ForEach children that leave with a transition: `.id(tile.id)` on each.
3. Lesson paging: move the page out of the ScrollView's direct content into
   `ZStack { page.id(index) }`.
4. `.scale(anchor:)` ignores the anchor on Android; accept centre scaling, or use
   `.opacity.combined(with: .offset(y: 8))` on both.
5. These are shared files: `.id` on an already-conditional view changes nothing visible on iOS
   (it only resets state when the id changes). Record iOS before/after to prove it.

**Verify:** record a right and a wrong answer in a Kasus drill, a game finish, a matching pair and
a lesson page turn on both apps. The card fades/scales in over 3+ frames and nothing below it jumps.

**Done when**
- [x] The verdict card animates in on Android; inputs don't jump
- [x] Summary cards, matching tiles, lesson pages animate on Android (matching: the pair fades in
  place, then the column closes in one frame; lesson: the new page slides in, the old one vanishes)
- [x] iOS recordings unchanged (verdict right + wrong, matching pair, matching summary)
- [x] Ending blocks' wrong block and the endings-table reveal recorded on Android (orchestrator,
  emulator, ddbc275): the wrong block fades in over 3 frames (~45–80 ms) before the right ending
  drops in (`polish/m2/and-endblock-wrong-after-strip.png`); the table fades in over 2 frames and is
  fully drawn at ~150 ms (`and-table-open-after-strip.png`). Seen, not fixed: for one frame the
  toggle's old and new labels overlap, and in the next the fading table shows faintly behind the
  ending buttons while the tray grows. The wrong block stays over the right ending at rest
  (offset −18, as before M2). Lesson pages still have no fade-out.

**Done (M2).** Shared `transitionSlot()` (`Features/Shared/TransitionSlot.swift`): on Android the
conditional view sits alone in a `ZStack` (with an `.id` on the view), on iOS it returns the view
unchanged, so iOS layout and motion stay as they were. Used for the Kasus verdict card, the three
game summaries, the article hint / preposition reveal and the lesson page. Two Android-only fixes
the recordings forced: `KasusCappedScroll` showed a 1-pt sliver for ~4 frames that then grew, so
the fading card overflowed the inputs while its slot tweened (it now shows its content unscrolled
first); and `.snappy`'s EaseInOutBack stand-in kept the card invisible for ~200 ms, so
`Animation.slotSnappy` is an ease-out on Android (`.snappy` on iOS). Matching tiles: an `.id` on
the `ForEach` children made SkipUI's `AnimatedContent` draw the old and new columns on top of each
other for 2 frames, so instead the matched pair shrinks and fades in place (0.2 s ease-in,
`leavingPairs`) before it leaves. Measured (emulator real frames): verdict card fades over 5 frames
(~90–210 ms after the tap) where it popped in 1 frame after a 3–4 frame sliver; inputs and Weiter at
the same y in every frame; matching summary fades over 5 frames (was 1); hint row fades over 3
frames (was 1); lesson page slides in over ~10 frames (was a 2-frame jump after ~170 ms blank).
Evidence: `~/ws/kartei-ui-review/polish/m2/` (`m2-before-after.png`, `*-strip.png`, `*.mp4`).

---

## Phase M3 — Answer feedback motion (Android branches of shared files)

**Objective:** a wrong answer shakes and a right one pops on Android as on iOS, and haptics match
the moment.

**Found:** the shake is a no-op on Android at 7 sites. `ShakeEffect.swift` L5–12 and
`KasusFeedback.swift` ~L357–364 return the content unchanged (iOS uses `GeometryEffect`). The
right-answer pop (`KasusFeedback.swift` ~L242–247, `keyframeAnimator`) draws nothing. A "light"
haptic slip buzzes at full strength (SkipUI maps `.impact` to a full THUD).

**Changes** (all inside the existing `#if os(Android)` branches, so iOS is untouched)
1. Shake: on `shakes` change, a `.task(id: shakes)` steps `@State var dx` through
   `[-7, 7, -5, 5, -2, 0]` with `withAnimation(.linear(duration: 0.06))` + 60 ms sleeps, and
   applies `.offset(x: dx)`. One change covers all 7 call sites.
2. Pop: `withAnimation(.easeOut(duration: 0.14)) { pop = 1.08 }`, then
   `.interpolatingSpring(mass: 1, stiffness: 300, damping: 18)` back to 1, with `.scaleEffect(pop)`.
3. Haptics: where iOS uses `.impact(weight: .light)`, use `.selection` on Android (a light tick).
4. Respect reduce-motion on both: Android's "Remove animations" setting
   (`Settings.Global.ANIMATOR_DURATION_SCALE == 0`) and iOS `accessibilityReduceMotion` skip the
   shake and pop and keep colour + haptic.

**Verify:** record a miss and a hit in der/die/das, the preposition game and a Kasus drill on
Android. The shake shows as ±offset across ~6 frames, the pop as a scale bump.

**Done when**
- [ ] Shake and pop visible on Android at every listed site (all but one) — recorded: der/die/das, the preposition
  game, the Kasus answer tiles (miss + hit); the two concept panels and the English-anchor panel use
  the same `KasusShake` call as the tiles (by code). **Left:** the ending blocks' wrong block
  (`EndingBlocksFlat`, Bau das Wort) showed one +8 px frame and no swing in the recording
  (`polish/m3/and-bau-miss-after-strip.png`); it appears already at `shakes = 1` (inserted, then
  0 → 1 in one pass), so the `onAppear` start may race its fade-in. iOS likely doesn't shake there
  either for the same reason (not recorded).
- [x] Light slips tick, errors buzz (by code; a person check is in
  `docs/android-parity/manual-tests.md` § Answer haptics)
- [x] Reduce-motion respected on both apps (Android: Remove animations, recorded; iOS: Reduce Motion
  set through the simulator's `com.apple.Accessibility ReduceMotionEnabled`, recorded for the shake;
  the pop by code)

**Done (M3, part).** One change covers the shake: shared `ShakeEffect` (`Features/Shared/ShakeEffect.swift`;
`KasusShake` now wraps it at 7 pt). On Android it is six `.offset`s, one per leg of the path
(−1, 1, −0.7, 0.7, −0.3, 0 × amplitude, 65 ms each), each a linear tween `.delay`ed to start when
the one before ends, all set in the `onChange` so Compose's clock runs the whole shake; the next
shake runs the legs back to 0 (mirrored), so nothing resets without animation. A first version
stepped one offset from a task: it started ~290 ms late and its steps coalesced (+5/−2 px). iOS
keeps its `GeometryEffect` (`ShakeOffset`) behind a `ShakeEffect` modifier that passes 0 with
Reduce Motion. Pop (`KasusFeedback.swift` `AnswerPop`, Android only): `scaleEffect` up to 1.08
(ease-out 0.14 s) in the tap's frame, back with `interpolatingSpring(mass: 1, stiffness: 300,
damping: 18)` after 140 ms; iOS's `keyframeAnimator` trigger adds `&& !reduceMotion`. Haptics:
`SensoryFeedback.lightTap` = `.impact(weight: .light)` on iOS, `.selection` (SkipUI: one TICK at
0.3) on Android, for drill slips (`GrammarDrillShell`, `KasusEndingsView`), Hangman misses and the
endings-table beat; errors stay `.error` (three LOW_TICKs). Measured on emulator real frames
(540-px-wide recordings, 1 px ≈ 0.76 dp): der/die/das miss −6/−7, +5, +1, +5, −2, 0 px over
~390 ms (before: still); preposition miss −7.5, +7.5, −3, +4.5, −1.5, 0 over 16 frames / ~380 ms
(before: still); Kasus tile miss −4, +9, −5, +6, −1 over ~320 ms (before: still); right tile 157 →
167 px wide (×1.064) at 140–175 ms, back at ~330 ms (before: 157 throughout). Remove animations:
no movement in any frame (tile box fixed), colours and verdict as usual. iOS: the shake's edge
sequence before/after is the same frame for frame; with Reduce Motion the wrong tile doesn't swing.
Evidence: `~/ws/kartei-ui-review/polish/m3/` (`m3-before-after.png`, `*-strip.png`, `*.mp4`,
`ledge.py`/`tilebox.py` for the measurements).

---

## Phase M4 — Springs, rings and the motion helper (both)

**Objective:** nothing on Android winds up before it moves.

**Found:** ~60 call sites use `.spring`/`.snappy`/`.bouncy`. On Android each becomes
EaseInOutBack (wind-up + overshoot). Most visible: the Tagesziel ring dips before it fills
(`LevelCardRows.swift` ~L91–95, Home); article table drag scales (`ArticleTableBoardView.swift`);
the drill progress dots (`KasusFeedback.swift` ~L437); chips and filter bars.

**Changes**
1. Add the shared `Motion` helper (see "Rules for the motion phases"): `Motion.snappy`,
   `Motion.spring(response:)`, `Motion.bouncy`. iOS returns the same springs as today. Android
   returns `.easeOut(duration:)` (same duration) or `.interpolatingSpring` where there's no delay or
   repeat.
2. Replace the call sites in shared files with the helper, highest-visibility first: the ring,
   drill progress, article table, flips (M1 already uses ease), chips. `grep -rnE
   '\.(spring|snappy|bouncy|smooth)\b'` over the files in `shared_views.txt` lists them.
3. `GeneratingStoryAnimations.swift` ~L170–173, L216–219: staggered loops drift on Android
   (Fuse's delay-inside-repeat). Start each loop after a staggered `Task.sleep(i * 0.8)` instead
   of `.repeatForever().delay()`.

**Verify:** record the Home ring filling (log study time first, or the debug args in
`docs/GAMIFICATION.md`) and a drill's progress dots on Android: no frame where the value moves
backwards. iOS recordings unchanged.

**Done when**
- [x] No spring, snappy or bouncy left in shared files outside `Motion`
- [x] Ring and dots fill without a dip on Android; iOS unchanged

**Done (075a0ad).** `Features/Shared/Motion.swift` (shared): iOS returns the same springs; Android eases
`snappy`/`smooth` out over the same duration and plays `spring`/`bouncy` as `.interpolatingSpring` with iOS's
physics (a delayed spring eases out: SkipUI drops a spring's delay). grep over `shared_views.txt`: 57
`.spring`/`.snappy` call sites + 3 `slotSnappy` before, 0 outside `Motion.swift` after (`slotSnappy` folded into
`Motion.snappy`). Recorded (`~/ws/kartei-ui-review/polish/m4/`, `m4-before-after.png`, arc per real frame in
`*-arc.txt`): on Android the ring didn't dip, it **snapped** in one frame (the trim's value came from the parent);
it now copies `progress` into its own state inside `withAnimation` and fills 81°→225° monotonically in ~600 ms.
iOS before/after within 2° per frame. Drill dots: one-frame swap before and after on Android (SkipUI doesn't tween
between the `switch` branches), no frame smaller than the last. Debug: `-home.debugGoalSweep 1` (Android: a
`home.debugGoalSweep` boolean in defaults.xml) steps the ring 20/60/100 % every 2.5 s. The story-generation loops
(Android stagger by `Task.sleep`) compile but weren't recorded (needs a tutor run).

---

## Phase M5 — Download progress, read-aloud, small gaps (Android)

**Objective:** Android shows what's happening as clearly as iOS, in Material's way.

**Found**
- **Model download on the tab bar.** iOS draws a progress pie / spinning arc on the Settings tab
  (`App/NavBar.swift` `DownloadBadge`). Android shows a static "↓" or "…" Material badge
  (`ContentView.swift` L53–59, L89), because a tab badge only holds `Text`, so the progress
  never moves. The shared `DownloadBadge` does animate inside Settings ▸ Model & Downloads
  (`SettingsPaneLabel.swift`), and a progress notification exists (`GermanVoice/BackgroundWork.swift`
  ~L337).
- Read-aloud scrolls the spoken sentence to the top, not the centre (`StoryReadAloud.swift`
  ~L86–90; SkipUI ignores the `scrollTo` anchor).
- Navigation push appears in one frame; back slides out over ~0.4 s (`animation/push1.mp4`).
- Cross-fades and symbol effects that are no-ops: subtitle swaps, `SettingsHeader` symbol morph,
  toggle-revealed rows (`Binding.animation`), number rolls. Low; list in ANIMATION_INVENTORY.md §2c.

**Changes**
1. Download progress on the tab: SkipUI's tab item renders a `Label`'s image
   (`skip-ui …/Containers/TabView.swift` ~L909–930), so swap the Settings tab's icon while a model
   downloads: `Label("Settings", image: "dl-pie-N")` with N = 0…8 from `transferProgress`, as
   asset images on Android (`scripts/android_images.py` / the symbolset tooling), and a spinner
   frame for the indeterminate phase. Keep the badge dot as the "something is happening" cue. Spike
   it first: confirm the tab icon updates live while a download runs. **Fallback (Material's own
   pattern):** a thin `LinearProgressIndicator`-style bar pinned above the tab bar while a
   transfer runs.
2. Read-aloud: scroll to `index - 1` so the spoken line sits second from the top, or a tiny
   transpiled helper calling `LazyListState.animateScrollToItem(i, scrollOffset = -viewport/2)`.
3. Navigation push: check whether Skip's Navigation 3 transition is off for `NavigationLink`s
   pushed from a `List` (README says slide+fade). If it's an app-side cause, fix; if SkipUI, note
   it in the skill and leave.
4. Cheap cross-fades: `Text(x).id(x).transition(.opacity)` in a lone-child `ZStack` (the M2
   pattern) for the story-generation subtitle and the recruiter warm-up subtitle. Leave the rest.

**Verify:** a real model download on the **emulator** (the smallest model or voice on offer; check
`adb shell df -h /data` first, see the swift-android-skip skill's storage recipe) with the tab bar
recorded. Read-aloud on a story, recorded.

**Done when**
- [x] The Settings tab shows moving progress during a download (or the fallback bar), on Android
- [x] Read-aloud keeps the spoken line in view near the middle
- [x] Push animation checked (fixed or documented)

**Done (c448dba, b0e6ea2, 6f25c62).** Recorded on the emulator (`~/ws/kartei-ui-review/polish/m5/`, `m5-before-after.png`).
1. *Download progress:* the spike held. SkipUI re-reads a `tabItem` Label's image on every change of the view
   holding the TabView, so the Settings icon updates live. While a model downloads, the gear becomes a ring
   that fills in eighths (`dl-pie-0…8`, `dl-wait` while it connects/loads into memory; Android symbolsets
   drawn by `scripts/android_symbols.py --drawn`); the ↓/… badge stays. No fallback bar needed. Material's
   `NavigationBarItem` clears its icon's semantics (badge too) when there's a label, so TalkBack gets the
   progress through the title: "Settings, downloading the model, 40 percent". Test download: the emulator
   can't hold a second model next to the tutor (the app keeps 500 MB free), so `dl_rec.sh` makes the Granite 2B
   `.part` a *sparse* 400 MB file and the app downloads the remaining 1.1 GB for real from Hugging Face; the
   file then fails its checksum and the app deletes it (tutor GGUF untouched). Before: a static red "↓" badge
   for 40 s. After: ring 2/8 → 7/8 over 60 s, then back to the gear.
2. *Read-aloud* (`StoryReadAloud.swift`, Android-only): `ReadAloudScroll.topRow` picks the row to scroll to the
   top from the rows' measured heights (+16 dp SkipUI row insets) so the spoken row's centre lands nearest the
   list's middle. Measured per real frame (`band.py`, 540 px frames, list middle y = 480): before, every spoken
   sentence settled at y = 150 (330 px above the middle) until the list ran out; after, sentences 1–5 are read
   where they stand (no scroll), then the spoken row holds at y = 500 (20 px ≈ 15 dp below the middle) from
   sentence 6 until the list end clamps, as iOS's `.center` does.
3. *Push:* SkipUI's push animates: Settings ▸ Appearance slides + fades in over ~220 ms (real frames). The
   Grammar hub ▸ Akkusativ push (the review's `push1.mp4`) still shows in one frame: no intermediate frame
   between the hub (+412 ms) and the finished screen (+446 ms), `gfxinfo` median frame 57 ms vs 25 ms for
   Appearance. Likely cause (not proven): the unit screen's first composition takes longer than the
   transition, so Compose's clock has run out by the first drawn frame. Not an app setting and not SkipUI
   turning the animation off; a fix is making that screen's first composition cheaper. Left.
4. *Cross-fades:* shared `crossFadeText(_:)` (`TransitionSlot.swift`): iOS returns exactly the old
   `.contentTransition(.opacity)`; Android keys the text in a lone `ZStack`, digits left out of the key. Story
   generation and the recruiter warm-up subtitles use it. Recorded (story generation on the emulator's tutor):
   before, every subtitle change was a one-frame swap; keyed by the whole text, the fade restarted on every
   token count and kept the line dim, so the key ignores digits: a new status line now fades out/in over ~200 ms
   and "N tokens written" updates in place at full opacity. The recruiter warm-up uses the same helper but
   wasn't recorded (needs a job-interview run). The other §2c no-ops (`SettingsHeader` symbol morph,
   `Binding.animation` rows, number rolls) are left, as planned.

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

- 2026-12-02: Phase 8 prototype merged (Kyle asked): `home.layout` / `cards.setupLayout` stay `classic`
  until he picks; the Android setup-picture fix ships.
- 2026-12-01: Phase 8 prototyped on `ui-polish-phase8-proto` (Home order, compact setup behind
  switches; Android setup picture fix 9fd1e43). Waiting on Kyle (questions.md Q2–4).
- 2026-12-01: Phase 7 done (25fda40): Grundform's Settings, Grammar and Library are plain lists on iOS with
  square row cards (no more outlined pills), Settings headers through `.themedSectionHeader()` (uppercase
  Futura; Noteworthy on Kritzel); Klar and Sanft pixel-identical, Android unchanged.
- 2026-12-01: Phase M5 done (c448dba, b0e6ea2, 6f25c62): Android Settings tab shows download progress as a ring
  filling in eighths (TalkBack: "Settings, downloading the model, 40 percent"); read-aloud holds the spoken
  sentence at the middle; story-generation / warm-up subtitles cross-fade on a new status (counts in place);
  push checked (animates; the Kasus unit push pops from a slow first composition, left). iOS unchanged.
- 2026-12-01: Phase 5 done (7c92404, 5ad7e4e): shared `TextFit` (whole-word titles, rows that stack at big
  text, menu pickers on Android at ≥ 150 %); level card and week tiles without "…", grammar rows German title /
  English subtitle on both apps, Settings summaries under the title, Android tab labels capped at 1.3×, Android
  200 % Library rows keep their last line.
- 2026-12-01: Phase 3 done (deb73e2, fc52ab0): Library chevrons and badges line up on both apps (ⓘ kept, its
  width reserved; given back at the biggest text), Stats in the swipe and long-press actions, "1 card", the
  legend never breaks mid-word; iOS Mix decks in its own section, legend as the decks header, 8 pt row insets.
- 2026-12-01: Phase M4 done (075a0ad): shared `Motion` helper, all shared springs through it (no wind-up on
  Android); the Tagesziel ring now fills on Android (it snapped before); iOS curves unchanged.
- 2026-12-01: Phase M3 in part (9d5b75a, 0372e4d): wrong answers shake and right tiles pop on Android
  (six-leg offset, `AnswerPop`), light slips tick (`lightTap`), Reduce Motion / Remove animations skip both
  on both apps. Left: the ending blocks' wrong block doesn't visibly shake.
- 2026-12-01: Phase M2 done: ending blocks and endings table recorded on Android (no code change).
- 2026-12-01: Phase M2 in part (ddbc275): verdict card, game summaries, hint row, lesson pages fade/slide in
  on Android (`transitionSlot`, `slotSnappy`); matched tiles fade before leaving; iOS unchanged. Left: record
  ending blocks + endings table on Android.
- 2026-12-01: Phase 2 in part (e255266…07bcd7e, 652165c): 108 iOS `.tertiary` sentences/values → `.secondary`
  (90 `.tertiary`/`.quaternary` references left, all decorative); Android light secondary 3.5–3.7 → 5.4–5.6:1.
  Left: iOS light secondary (system grey 3.2–3.7:1), Kyle's call.
- 2026-12-01: Phase 4 done (fe39678, 1ade90c): shared `RatingPalette` (tint ✗/✓, one-hue Anki), outlined/filled
  rating tiles and neutral pills on both apps; the iOS deck and full-screen card no longer jump on flip.
- 2026-12-01: Phase M1 done (1fd9a0f, abb518e, 4655c4d): shared `FlipCard` for the Android deck and both apps'
  Präpositionen/verb cards; Android column holds still; iOS deck flip switchable for Kyle.
- 2026-12-01: Phase 1 done (bd56400): spoken names and tap targets on both apps, tab bar contrast.
- 2026-12-01: Animation audit (Android): recordings on the emulator and simulator, the SkipUI
  inventory (`docs/ui-polish/ANIMATION_INVENTORY.md`), "Motion on Android" and phases M1–M5.

- 2026-12-01: Android review (android-port @ `6e8758c`, emulator, light/dark/200 %) added; phases
  rewritten for the shared views; branch merged with android-port.
- 2026-11-30: Platform notes and an Android phase (now folded into each phase).
- 2026-11-30: Doc written from the iOS UI review. Nothing implemented yet.
