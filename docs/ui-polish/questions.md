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
   *My pick:* A.
   **Answer:**

3. **Flashcard setup before every session** (Phase 8b). Six choices before Start; Android forgot
   the study mode between two openings. A: remember the last choices per deck, show deck + Start +
   an "Options" disclosure. B: a setting "Skip setup when I've studied this deck before", off.
   *My pick:* A.
   **Answer:**

4. **Android setup picture** (Phase 8). The card-stack picture on the flashcard setup screen draws
   as a blank pale shape on Android (`android/a50-setup.png`). Fix it, or drop it on Android?
   *My pick:* drop it on Android until a fix is cheap.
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

7. **What's New is full** (Phase 1). `unreleased` + 1.7 come to ~3,990 of 4,000 chars if 1.7 isn't on
   the App Store yet. The polish run adds one short bullet ("Bedienung · Easier to use") and folds
   later phases into it only if it fits. Is 1.7 live? If not, which 1.7 bullets may be trimmed?
   *My pick:* trim two 1.7 bullets (e.g. merge the two Schreibblatt ones) to make room.
   **Answer:**
