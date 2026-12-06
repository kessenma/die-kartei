# Lautpaare: questions for Kyle

Built on branch `ai-lautpaare` (2026-12-06). Each question has the behaviour as built (my
assumption) and my recommendation. Answer like `1 keep, 2 …`; where you say nothing, the build
stays as it is. Build notes: `docs/ON_DEVICE_AI.md` ▸ 4. Lautpaare.

1. **A native speaker's listen-through is still owed.** The pairs were checked on the Mac only:
   every word in all 10 German macOS voices, played to the German tutor (Gemma E2B) as a listener
   (`training/lautpaare/VOICE_CHECK.md`). That listener is weak: it barely tells long from short
   vowels in any voice, and the iOS voices are not the macOS `say` voices (same names, other
   builds; your iPhone's Premium/Enhanced voices weren't in the check at all). Assumed: ship to
   your TestFlight with the 39 pairs the check kept. Recommended: you (or your teacher) play
   through Hören ▸ Lautpaare once in each of your installed voices and tell me any word that
   sounds wrong or like its partner; I drop those (about 15 minutes).

2. **26 of the 65 authored pairs were dropped by the Mac check**, among them some classics:
   Kirche / Kirsche, Beet / Bett, den / denn, ihn / in, wen / wenn, Hüte / Hütte, Bruder /
   Brüder, Apfel / Äpfel, Tier / Tür, vier / für, Liebe / lieber. Most of these are likely the
   listener failing, not the voices (it drops long/short vowels across the board). Assumed: leave
   them out until a human has heard them. Recommended: same; after your listen-through (1), I put
   back the ones you hear clearly in your voices.

3. **Which voices.** Every installed German voice takes its turn (shuffled, never the same twice
   running), including the Eloquence voices (Grandma, Grandpa, Rocko, Eddy…) if your iPhone has
   them, as Diktat's Zufällig does with none ticked. On the Mac those robotic voices rendered
   the contrasts worst (27–41 of 65 pairs passed vs 55 for Anna). Assumed: all voices.
   Recommended: keep all for now (more talkers is what the research credits), and tell me if
   any voice sounds wrong; an option „Nur natürliche Stimmen · Natural voices only“ is a small
   addition.

4. **Day credit.** As every Hören drill: each item counts as one Hören item (1 XP), right or
   wrong. A 20-item round takes about two minutes and gives 20 XP; a Diktat sentence gives 1.
   Assumed: the Hören rule as it is. Recommended: keep for now; if Lautpaare starts to dominate
   your day's XP, count two items as one.

5. **The off switch.** The row is shown by default (`hoeren.lautpaareShown`, on). It hides from
   the row's swipe („Ausblenden“), or from the Lautpaare screen („Aus Hören ausblenden“); it comes
   back from Hören's ⋯ menu („Lautpaare zeigen“). Assumed: that. Recommended: keep.

6. **Round size and order.** 20 items, fixed. Every contrast at least once, the rest mostly to
   the weaker ones; the two weakest contrasts (with history) come first; never the same pair
   twice running. Assumed: no setting for the size. Recommended: keep 20 fixed.

7. **Stats sync as Hören rounds.** A round is a `HoerenRound` of the new kind `lautpaare`, so it
   reaches your other devices with iCloud Sync. A build from before this one (1.7 on your iPad,
   Android) shows it in Zuletzt / Verlauf as a plain „Hören“ row („17/20 right“) and counts it
   nowhere else. Assumed: fine. Recommended: fine (nothing to do).

8. **Contrasts beyond the plan.** Besides lang / kurz, ü / u, ö / o, Umlaut-Plural and ch / sch
   I added i / ü (Kiste / Küste, liegen / lügen), e / ö (kennen / können, lesen / lösen) and
   -e / -er (bitte / bitter, Wette / Wetter, eine / einer: the endings Diktat says are hard to
   hear). Assumed: keep all eight. Recommended: keep.

9. **Word stress is left out** (umfahren / umfahren, übersetzen / übersetzen): synthetic voices
   are unreliable at stress, and the Mac check can't judge it. Assumed: not in v1. Recommended:
   only with a carrier sentence and your listen-through.

10. **After a wrong pick** the drill shows the contrast's one-line tip („For ü, say i and round
    your lips.“) and both words as play buttons in the same voice. Misses don't go to the coach
    or any card schedule. Assumed: that. Recommended: keep.
