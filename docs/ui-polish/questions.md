# Questions for Kyle (UI polish run)

From the phases of `docs/UI_POLISH.md`. Each has my pick; write your answer after **Answer:**
(a word is enough). Evidence lives in `~/ws/kartei-ui-review/`.

## Waiting on you before work starts

1. **Tab titles: which language?** (Phase 6, skipped until you answer.) Home says "Home", Grammar
   "Grammatik · Grammar", Library "Library", Settings "Settings", on both apps.
   *My pick:* German · English on all four, like Grammar already does.
   **Answer:**

2. **Home order** (Phase 8a). "Up Next → Start" sits about three screens down on both apps, under
   the level card, a full streak calendar and This Week; the streak shows three times.
   A: Up Next first, then level card, a one-week streak strip (tap → month), This Week.
   B: same order as now, calendar collapsed to a week strip. C: a setting "Home starts with".
   *Prototype* (branch `ui-polish-phase8-proto`, `c7f2d8d`, switch `home.layout`): Start sits
   2.20 screens down today on iOS / 1.71 on Android; A: 0.60 / 0.47 (first screen on both);
   B: 1.72 / 1.41. Sheet: `~/ws/kartei-ui-review/polish/p8/p8-home-options.png`.
   *My pick:* A.
   **Answer:**

3. **Flashcard setup before every session** (Phase 8b). Six choices before Start; Android forgot
   the study mode between two openings. A: remember the last choices per deck, show deck + Start +
   an "Options" disclosure. B: a setting "Skip setup when I've studied this deck before", off.
   *Prototype* (`c7f2d8d`, switch `cards.setupLayout`): Start 1.14 screens down on iOS / 0.85 on
   Android today, ~0.26 compact; per-deck mode survives a relaunch. Not an Android bug: both apps
   reset the mode to the Settings default each time a deck opens (the emulator's default is Anki).
   Sheet: `polish/p8/p8-setup-options.png`. Notes: `docs/ui-polish/phase8-prototype.md` on that branch.
   *My pick:* A.
   **Answer:**

4. **Android setup picture** (Phase 8). The card-stack picture on the flashcard setup screen draws
   as a blank pale shape on Android (`android/a50-setup.png`). Fix it, or drop it on Android?
   Cause found: SkipUI applies the colour's 15 % opacity twice (~2 %). One-line fix `9fd1e43` on
   `ui-polish-phase8-proto`, cherry-pickable.
   *My pick:* cherry-pick `9fd1e43`.
   **Answer:**

## Choices made during the run (say if you want them otherwise)

5. **Inactive tab labels, iOS** (Phase 1). They were pale blue at 1.79:1; system secondary grey
   only reached 3.3:1 on the bar, so they're now black/white at 60 % (5.5–6.8:1, all four themes).
   `polish/p1/ios-tabbar-themes.png`. *My pick:* keep.
   **Answer:**

6. **Wider study top bar** (Phase 1). To give Close/Pause/Aa 44 pt (iOS) and 48 dp (Android), the
   iOS group got ~30 pt wider and Android's icons sit 16 dp further apart. `polish/p1/p1-before-after.png`.
   *My pick:* keep.
   **Answer:**

7. **What's New is over the cap if 1.7 isn't live** (Phases 1–4). 1.7 alone renders 3,974 of
   4,000 chars; the run's one `unreleased` bullet ("Bedienung · Easier to use", ~145 chars, now
   covers names, tap targets, tab labels, card flip) would push the merged text to ~4,120 and
   deploy would stop. If 1.7 is on the App Store, nothing to do. If not, which 1.7 bullets may be
   trimmed? Later phases don't add to the bullet.
   *My pick:* merge the two "Schreibblatt" bullets in 1.7 and shorten two details.
   **Answer:**

8. **iOS deck card flip: keep iOS's own or use the shared one?** (Phase M1, item 5.) Today's: a fast
   spring (edge-on ~98 ms), both faces show at once for the first ~80 ms, small overshoot. Shared
   `FlipCard`: 0.45 s ease, front stays until edge-on (~200–230 ms), no ghost, no overshoot; calmer,
   slower. Frame strips: [today's](../../../kartei-ui-review/polish/m1/side-by-side/ios-current-flip-strip.png),
   [shared](../../../kartei-ui-review/polish/m1/side-by-side/ios-shared-flipcard-strip.png),
   [side by side](../../../kartei-ui-review/polish/m1/side-by-side/ios-flip-side-by-side.png)
   (`~/ws/kartei-ui-review/polish/m1/side-by-side/`). Switch: `FlashCardFlip.adoptsSharedFlipCard`
   (false now); try it with launch arg `-flip.sharedCard 1` in a debug build.
   *My pick:* shared flip (no ghost face); keep today's if the slower pace feels sluggish.
   **Answer:**

9. **iOS Präposition/verb cards now ease instead of spring** (Phase M1). They're shared with
   Android, so they moved to the shared flip; the settle is an ease, not a spring bounce. Inside the
   swipe pager the back still shows faintly in ~3 of 8 frames on iOS (`polish/m1/ios-prepan-after-strip.png`).
   *My pick:* keep; look at the pager ghost later only if you notice it.
   **Answer:**

10. **Rating colours** (Phase 4). ✗/✓ and Leitner Wrong/Correct now use the deck's tint (outlined →
    filled when chosen); Anki's four are one indigo at four strengths; pills grey unless a gender.
    On iOS the deck tint is the generating model's colour: Gemma blue on Sanft light gives the ✗
    outline 2.96:1 (just under 3:1). Alternative: ✗/✓ and Leitner in the strongest indigo too
    (≥ 7.4:1 everywhere). `polish/p4/p4-before-after.png`, `polish/p4/p4-themes-rating.png`.
    *My pick:* the strongest indigo for ✗/✓ and Leitner (one-line change).
    **Answer:**

11. **iOS secondary grey in light mode** (Phase 2, left open). After moving 108 sentences/values
    from `.tertiary` to `.secondary`, iOS light reaches 3.2–4.1:1, not 4.5:1: the system
    `.secondary` itself is that pale on the themes' grounds (~1,250 uses). Dark is now 4.6–8.3:1.
    Fix: an app-wide secondary = the theme's text colour at ~60 % (what the tab bar got in Phase 1),
    applied at the theme root or swept in. `polish/p2/p2-before-after.png`.
    *My pick:* yes, app-wide; I can run it as a last phase once you say so.
    **Answer:**

12. **Android light text is now near-black** (Phase 2). Secondary text went 3.5–3.7:1 → 5.4–5.6:1 by
    darkening Material's `onBackground` in light mode (`Main.kt`, `readableSecondaryText`); a side
    effect is that body text is near-black instead of #30323B. Dark unchanged.
    *My pick:* keep.
    **Answer:**

13. **Matching game on Android: the matched pair fades before the column closes** (Phase M2). Was:
    both tiles vanish and the column snaps in one frame. Now they shrink and fade in place for
    ~200 ms, then the column closes in one frame (`polish/m2/and-match-after-strip.png`). iOS unchanged.
    *My pick:* keep.
    **Answer:**

14. **Android shake and slip haptic** (Phase M3). The Android shake dies down (7, 7, 5, 5, 2 pt)
    where iOS's keeps one width; a slip (light mistake) ticks (`.selection`) instead of the full
    thud SkipUI gave `.impact(.light)`. `polish/m3/m3-before-after.png`.
    *My pick:* keep both.
    **Answer:**

15. **Android springs** (Phase M4). On Android, springs are now real springs (game summary cards
    still bounce a little) and short changes ease out, with no wind-up. The Home goal ring now fills
    over ~600 ms (it jumped before). iOS unchanged. `polish/m4/m4-before-after.png`.
    *My pick:* keep.
    **Answer:**

16. **Library ⓘ stats column: drop it?** (Phase 3.) I kept it (removing a visible way in is your
    call) and reserved its width on every row so chevrons line up; Stats is now also in the swipe
    and the long-press menu on both apps. It costs ~60 pt of title width (Goethe A2 wraps).
    `polish/p3/p3-before-after.png`. *My pick:* drop it now that swipe and long press reach Stats.
    **Answer:**

17. **Library small choices** (Phase 3). The divider before ⓘ stays (it marks a second tap target);
    ⓘ is read out as "Stats" on both apps (was "Info" / "Results").
    *My pick:* keep both.
    **Answer:**

18. **Shorter labels** (Phase 5). Week tiles: "Cards reviewed" → "Reviewed", "Grammar drills" →
    "Grammar", "Words retained" → "Words" (screen readers still say the long names). Level card:
    the English rank on its own line ("Level 14 · Sprachfreund" / "Language friend"). Grammar rows:
    "② Akkusativ" as the title, "The direct object" + example below. `polish/p5/p5-before-after.png`.
    *My pick:* keep.
    **Answer:**

19. **Android big text: pickers become menus** (Phase 5). At font size 150 %+ the streak range,
    streak shading (Items/Time, shows as "Items ▾" with no label) and the Library sections become
    drop-down menus; tab labels stop growing at 1.3×.
    *My pick:* keep; give the Items/Time menu a "Shade by" label later.
    **Answer:**

20. **Android Settings tab during a download** (Phase M5). The gear becomes a ring filling in
    eighths (a quarter arc while connecting/loading); the ↓ badge stays; TalkBack: "Settings,
    downloading the model, 40 percent" (wording mine). `polish/m5/m5-before-after.png`.
    *My pick:* keep.
    **Answer:**

21. **Grundform lists** (Phase 7). Settings, Grammar and Library on Grundform are now plain lists
    with square bordered rows; section headers stay pinned while scrolling (system frosted band);
    Settings headers go through the theme (Grundform: uppercase Futura; Kritzel: Noteworthy, the one
    deliberate Kritzel change). Kritzel itself stays grouped. Klar/Sanft/Android pixel-identical.
    `polish/p7/p7-before-after.png`. *My pick:* keep all.
    **Answer:**
