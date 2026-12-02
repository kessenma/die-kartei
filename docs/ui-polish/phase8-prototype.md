# Phase 8 prototype — Home order, flashcard setup, Android setup picture

Throwaway branch `ui-polish-phase8-proto` (from `ui-polish` at a50e562). Nothing here is decided:
each option sits behind a switch, today's screens stay the default, so Kyle can compare them in one
build on both apps. Questions 2–4 in `questions.md` are his.

Evidence (shots, measuring scripts, the two comparison sheets): `~/ws/kartei-ui-review/polish/p8/`
- `p8-home-options.png` — iOS / Android × classic / A / B, full-height scroll captures, Start marked
- `p8-setup-options.png` — setup classic / compact (closed, Options open, remembered), and the
  Android picture before / after

Devices: iPhone 17 simulator (iOS 27, 402×874 pt, debugFill data) and the Android emulator
(1080×2400 px, 420 dpi = 411×914 dp, the review's data). "Screens" = Start's centre measured from
the top of the page divided by the screen height (874 pt / 2400 px). Distances come from AX / uiautomator
frames with the scroll offset tracked between screens (`ios_scroll.py`, `and_scroll.py`), not
estimated.

## Switches

| Key | Values | iOS | Android |
|---|---|---|---|
| `home.layout` | `classic` (default), `nextFirst` (A), `weekStrip` (B) | launch arg `-home.layout nextFirst` | `<string name="home.layout">nextFirst</string>` in `shared_prefs/defaults.xml` |
| `cards.setupLayout` | `classic` (default), `compact` (A) | `-cards.setupLayout compact` | `<string name="cards.setupLayout">compact</string>` |

Both are `@AppStorage` reads, so a launch arg (iOS) or a defaults.xml edit with the app stopped
(Android, `polish/p8/and_pref.sh KEY VALUE`) switches them without a rebuild.

## 8a. Home order

| Variant | What it looks like | iOS Start | Android Start |
|---|---|---|---|
| classic (today) | level card, full streak calendar (range picker, month/3-month grid, legend, time), This Week, Monatsbericht, Up Next | 1919 pt = **2.20 screens** | 1568 dp = **1.71 screens** |
| A `nextFirst` | Up Next + "Also good right now" first, then level card, a one-week streak strip, This Week | 524 pt = **0.60** (first screen) | 426 dp = **0.47** (first screen) |
| B `weekStrip` | today's order, the calendar collapsed to the one-week strip | 1502 pt = **1.72** | 1288 dp = **1.41** |

The strip is the shared `WeekStrip` without its ‹ dates › pager, under the "Your Streak" header with
the flame count, and the footer "This week. Tap it to see the month." Tapping it (any day, or the
row) opens the full calendar in place on Month, with the range picker and a "Show this week only"
button to fold it again. Same on both apps (shared `StreakCalendarSectionBody(compact:)`).

A moves Start onto the first screen on both platforms. B saves about half a screen (the calendar)
but leaves Start below the fold on both. The tutor banner on iOS ("Du nutzt Apple Intelligence")
adds ~90 pt above everything in all three.

**C (not built): a setting "Home starts with: Next exercise / Progress"**, default Progress. It
would be `home.layout` exposed in Settings ▸ Home as a two-value picker (Next exercise = A,
Progress = classic), i.e. this prototype's key plus one Settings row per app (iOS
`GamificationSettingsView`/Home settings, Android `SettingsView`). Cost: small; the open question is
only whether learners should have to find a setting to get Start on screen.

Notes for whoever ships it:
- The streak strip's VoiceOver label lists the seven dates (combined element); it should say
  "This week, N active days" with the hint "Shows the month". TalkBack reads the cells.
- Opening the month from the strip sets the stored range (`streak.calendarRange`) to Month.
- On Android, a learner's stored range of 3 Mo / Year still shows when they open it again
  without the strip (classic).

## 8b. Flashcard setup

| Variant | iOS Start (Goethe A2, 120 cards) | Android Start (Meine Schwachstellen, 65 cards) |
|---|---|---|
| classic (today) | 994 pt = **1.14 screens** (one scroll) | 781 dp = **0.85** (on screen, near the bottom) |
| A `compact` | 234 pt = **0.27** | 237 dp = **0.26** |

Compact = deck name, "N cards ready", the due line (Anki / Leitner), Start (or the paused
session's Continue / Start Fresh), then an **Options** row whose second line says what Start will
do ("Leitner · German first · deck order"). Tapping it opens today's choices (`FlashcardPreviewOptionsView`
+ iOS's Card settings…) below. The deck's tools (dictionary check, Illustrate, source document)
follow on iOS. The card-stack picture is left out of compact on both.

Remembered per deck (`CardSetupMemory`, `SharedDefaults.store`, keys
`cards.setup.<deck uuid>.style` / `.examplesOnGerman`): the study mode and the examples side, saved
at Start and applied on the next open, only where the launcher left the mode to the app-wide
setting (a due-cards review that asks for Anki keeps Anki) and not for auto-start launchers
(Wortschatz). Front side, shuffle and auto-advance are app-wide settings already and carry over by
themselves. Proved on both: pick Leitner, Start, close, relaunch the app, reopen → Leitner.

**B (not built): a setting "Skip setup when I've studied this deck before"**, off by default. It
would reuse `CardSetupMemory` (the remembered mode) and the existing `autoStart` path (iOS
`CardDeckView.autoStart`, Android `CardPlayerView.autoStart`): when on and the deck has a memory,
open straight into the cards. Risk: no visible way to change mode except the in-session menu.

### "Android forgot the study mode" — not an Android bug

Both apps set the setup screen's study mode from **Settings ▸ Cards ▸ study mode** every time a
deck opens; the setup picker is a one-session override on both:
- iOS: `CardDeckView.onAppear` → `localStyle = flashcardStyle`, which is
  `MLXModelManager.flashcardStyle` (key `flashcardStyle`) via `StudySession`/`DeckStore`.
- Android: `CardPlayerView.load()` → `style = initialStyle`, default
  `AnkiSessionRules.flashcardStyle()` (same key, `SharedDefaults.store`).

The review's emulator has `flashcardStyle = Anki` in Settings, so a deck reopened after picking
Default comes back as Anki. Reproduced on the emulator (pick Default, Start, close, reopen → Anki)
and the same on the iOS simulator (Settings = Default; pick Leitner, Start, close, reopen →
Default). No fix to cherry-pick: the behaviour is by design and identical; option A (or a write-back
of the pick to the app-wide setting) is what changes it.

## Android setup picture

The `rectangle.stack.fill` picture drew at RGB (246,245,251) on a (250,248,254) background, i.e.
invisible. Cause (SkipUI `Image.swift`, `RenderSymbolImage` → `RenderScaledImageVector`): a bundled
SF-symbol is turned into a vector whose paths are filled with the foreground colour *and* then drawn
by Compose `Icon(tint:)` with the same colour, which tints with SrcIn, so the colour's alpha applies
twice: `Color.accentColor.opacity(0.15)` → 0.15 × 0.15 ≈ 2 %. (The measured pixels match 2.25 %
exactly.) Any symbol drawn with a translucent foreground colour has the same problem on Android; a
grep finds no other such symbol in the Android-compiled code (the other `.opacity(0.1x)` uses are
backgrounds, which are fine).

Cheapest fix (prototyped, Android-only file `CardPlayerView.swift`, one line): put the opacity on
the view, `.foregroundStyle(Color.accentColor).opacity(0.15)`. Now draws at (224,225,237), a
visible pale stack like iOS's (iOS uses the blue tint, Android's accent is the theme's slate
primary). Dropping it on Android instead is a delete of the `Image`; compact (8b A) drops it on both.
The fix is its own commit on this branch, **9fd1e43**, so it can be cherry-picked to `ui-polish` alone (`git cherry-pick 9fd1e43`; it touches only that file).

## Recommendation (Kyle decides)

- 8a: **A** — the only variant that puts Start on the first screen on both apps (0.60 / 0.47 screens
  vs 2.20 / 1.71 today); the strip keeps the streak one tap from the month.
- 8b: **A** — Start moves from 1.14 / 0.85 screens to 0.27 / 0.26, and the remembered mode removes
  the "it forgot my mode" surprise without a new setting.
- Picture: **cherry-pick the one-line fix**; it costs nothing and matches iOS. If 8b A ships, the
  picture is gone from compact anyway.

## Files

- Shared (both apps): `Features/Home/HomeLayout.swift` (new), `Features/Cards/CardSetupLayout.swift`
  (new: `CardSetupLayout`, `CardSetupMemory`, `FlashcardOptionsRow`),
  `Features/Home/StreakCalendarView.swift` (`compact` strip mode, `WeekStrip.showsPager`),
  `DieKarteiAndroid/shared_views.txt` (+2).
- iOS: `HomeHubView.swift`, `StreakCalendarSection.swift`, `CardDeckView.swift`,
  `CardDeckView+Setup.swift`.
- Android: `HomeView.swift`, `CardPlayerView.swift`.
