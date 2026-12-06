# Questions for Kyle · 1. The tutor as a scorer

Built on branch `ai-scorer` (2026-12-06). Answer like `1 keep, 2 …`; where you say nothing, the
current behaviour stays. Each question says what the app does now and what I recommend.

1. **The load at Start.** With „Passt auch prüfen · Tutor checks“ on (default on, your
   "visible with an off switch"), a deck with the Schreiben face or phrase-gap cards loads a German
   tutor in the background when you tap Start: E2B is about 2.7 GB in memory and takes a few seconds
   (5–17 s on the Mac mini, cold). Until it's in, every card works as before. Other decks load
   nothing. Recommend: keep it on. Alternative: off by default, or on only when a tutor is already
   in memory. *Assumed meanwhile: on, loads at Start.*
2. **Which tutor loads.** One already in memory if it's a German tutor; else your chat tutor if it's
   a German tutor and downloaded; else E2B, then E4B, then Granite 2B, then Granite 3B.
   Recommend: keep (E2B measured 97.6%, smallest Gemma). *Assumed: as above.*
3. **The tutor stays in memory after the deck.** It isn't unloaded when you close the deck (the
   next screen that needs a tutor reuses it; on an iPad with little room the app already drops it
   in the background). Recommend: keep. Alternative: unload when the deck closes if the deck
   loaded it. *Assumed: stays.*
4. **How close counts as „Passt auch“.** Write „anfangen“ where the card's sentence wants
   „beginnen“: if the tutor scores your sentence at most 1 nat below the card's (and the word is in
   the bundled dictionary), the face says „Passt auch · Also fits“ and chooses no rating. This is
   **unmeasured**: the probe only had closed choices (mir/mich, der/die/das). 1 nat is strict on
   purpose; one constant (`TutorScorer.alsoFitsMargin`). Recommend: keep 1 until a small probe of
   typed alternatives (say 100 card sentences, each with one synonym and one wrong word, marked by
   a native speaker) says how far to go. *Assumed: 1.*
5. **The English the tutor sees on the Schreiben face** is the card's English (the word's
   meaning, e.g. „to begin, to start“), not a translation of the sentence; cards don't have one. The
   probe used whole-sentence English. Recommend: keep, and measure it in the probe from Q4.
   *Assumed: the card's English.*
6. **A phrase gap with too few clearly wrong choices.** The scorer swaps a choice that scores
   within 3 nats of the key for the next one from the list (up to 12 tried). If it still can't find
   three, the card shows as a flip card, as it does today when a deck has too few words. Recommend:
   keep. Alternative: deal today's choices anyway. *Assumed: flip card.*
7. **Full screen.** The player's full-screen view shows the same Schreiben face but doesn't ask
   the tutor (it shows today's „Not the card's word“ there). Recommend: add it there too in a
   follow-up. *Assumed: not there yet.*
8. **Words on screen.** Switch: „Passt auch prüfen · Tutor checks“, with a caption naming the
   tutor it loads. Verdict: „Passt auch · Also fits — The tutor thinks „anfangen“ fits this
   sentence too. The card wanted beginnen. Rate it yourself.“ While it scores: „Prüfe … ·
   Checking“. Change any of them?

## Content check (training/scripts/gap_key_check.py, E2B, nothing changed)

331 bundled keyed gaps. The key loses on 8 and leads by less than 3 nats on 21 more. My read of the
8 (the full list of 29 is below):

9. `praep-wechsel-011` „Ich fahre das Auto vor [die] Garage.“ — English „I'm driving the car in
   front of the garage.“ doesn't say the car ends up there; the tutor prefers *der* (by 4 nats).
   Recommend: English „I'm driving the car up to the front of the garage.“ (or „…into position in
   front of…“). *Unchanged.*
10. `praep-wechsel-006` „Wir sitzen schon in [dem] Kino.“ — German says „im Kino“; the uncontracted
   form reads odd, and the tutor slightly prefers the wrong *der*. Recommend: another noun that
   doesn't contract naturally here, or accept that the exercise practises the long form. *Unchanged.*
11. `rx-s-case-kaemmen-1sg` „Ich kämme [mich].“ with „I comb my hair.“ — the English invites „Ich
   kämme mir die Haare“; the tutor picks *mir*. Same pattern in `rx-s-case-kaemmen-2sg`. Recommend:
   English „I comb myself.“ is odd too; maybe add „die Haare“ items with *mir* and keep these.
   *Unchanged.*
12. `pg-b2-modal-01` „Er ist nicht am Platz, er [dürfte] schon im Feierabend sein.“ — the tutor
   prefers *musste* by 1.8 nats; the key looks right to me. FYI.
13. Second person plural reflexives (`rx-s-person-kaemmen-2pl`, `-anziehen-2pl`, and *euch* items
   with small leads): the tutor prefers *sich* — a known weak spot of the model (IDEAS.md), the keys
   are right. FYI: these are exactly the gaps the 3-nat lead keeps the scorer quiet on.
14. `rx-s-case-ausziehen-2sg-mantel` „Du ziehst [dir] den Mantel aus.“ — tutor prefers *dich* by
   0.2; key right. FYI.
15. Two answers that may both be right, from the near list (key still wins, by under 3 nats):
   `pg-cloze-b1-01#2` „Ich freue mich [auf] Ihre Antwort.“ — „über Ihre Antwort“ is German too
   (glad about it vs looking forward to it); `pg-cloze-a2-01#0` „Am Wochenende [sind] wir nach
   Freiburg gefahren.“ — „waren … gefahren“ is a grammatical Plusquamperfekt. Recommend: swap the
   *über* option for another preposition, and the *waren* option for *haben*. *Unchanged.*

<details><summary>All 29 items below a 3-nat lead (E2B, `gap_key_check.py`)</summary>

| Item | Sentence (key in brackets) | English | Key lead | Best other |
|---|---|---|---|---|
| `rx-s-person-kaemmen-2pl` | Ihr kämmt [euch]. | You comb your hair. | -4.51 | sich |
| `praep-wechsel-011` | Ich fahre das Auto vor [die] Garage. | I'm driving the car in front of the garage. | -4.02 | der |
| `rx-s-case-kaemmen-1sg` | Ich kämme [mich]. | I comb my hair. | -2.21 | mir |
| `pg-b2-modal-01` | Er ist nicht am Platz, er [dürfte] schon im Feierabend sein. | He is not at his desk; he has probably left for the day. | -1.83 | musste |
| `rx-s-person-anziehen-2pl` | Ihr zieht [euch] an. | You get dressed. | -1.13 | sich |
| `praep-wechsel-006` | Wir sitzen schon in [dem] Kino. | We're already sitting in the cinema. | -0.43 | der |
| `rx-s-case-kaemmen-2sg` | Du kämmst [dich]. | You comb your hair. | -0.31 | dir |
| `rx-s-case-ausziehen-2sg-mantel` | Du ziehst [dir] den Mantel aus. | You take off your coat. | -0.16 | dich |
| `rx-s-case-ausziehen-2sg-jacke` | Du ziehst [dir] die Jacke aus. | You take off your jacket. | +0.20 | dich |
| `rx-s-person-umziehen-2pl-t-schnell` | Ihr zieht [euch] schnell um. | You get changed quickly. | +0.54 | sich |
| `rx-s-person-waschen-2pl-gesicht` | Ihr wascht [euch] das Gesicht. | You wash your face. | +0.63 | sich |
| `rx-s-case-abtrocknen-2sg-hand` | Du trocknest [dir] die Hände ab. | You dry your hands. | +0.94 | dich |
| `rx-s-case-anziehen-2sg-jacke` | Du ziehst [dir] die Jacke an. | You put on your jacket. | +0.96 | dich |
| `pg-a1-seinhaben-01` | [Seid] ihr heute Abend zu Hause? | Are you (all) at home tonight? | +1.05 | Sind |
| `rx-s-case-verletzen-2sg-arm` | Du verletzt [dir] den Arm. | You hurt your arm. | +1.20 | dich |
| `rx-s-case-rasieren-2sg-bein` | Du rasierst [dir] die Beine. | You shave your legs. | +1.29 | dich |
| `rx-s-case-ausziehen-2sg-schuh` | Du ziehst [dir] die Schuhe aus. | You take off your shoes. | +1.32 | dich |
| `praep-kontr-012` | Der Ball rollt [unters] Auto. | The ball rolls under the car. | +1.68 | unterm |
| `rx-s-case-anziehen-2sg-schuh` | Du ziehst [dir] die Schuhe an. | You put on your shoes. | +1.83 | dich |
| `pg-cloze-b2-01#1` | Die kürzlich veröffentlichte Studie zeigt, dass sich das Problem nicht kurzfristig lösen [lässt]. Die Stadt hätte deutlich früher reagieren sollen. | — | +1.84 | wird |
| `rx-s-case-anziehen-2sg-mantel` | Du ziehst [dir] den Mantel an. | You put on your coat. | +1.95 | dich |
| `rx-s-person-duschen-2pl-t-nach-dem-sport` | Ihr duscht [euch] nach dem Sport. | You shower after sport. | +2.06 | dich |
| `rx-s-person-ansehen-1pl-bild` | Wir sehen [uns] das Bild an. | We look at the picture. | +2.08 | sich |
| `rx-s-person-rasieren-2pl-gesicht` | Ihr rasiert [euch] das Gesicht. | You shave your face. | +2.36 | dir |
| `rx-s-case-abtrocknen-2sg-haar` | Du trocknest [dir] die Haare ab. | You dry your hair. | +2.38 | dich |
| `rx-s-case-verletzen-2sg-knie` | Du verletzt [dir] das Knie. | You hurt your knee. | +2.66 | dich |
| `pg-cloze-a2-01#0` | Am Wochenende [sind] wir nach Freiburg gefahren. Zuerst haben wir die Altstadt besucht, weil wir dort viele Fotos machen wollten. Danach haben wir Geschenke gekauft. | — | +2.69 | waren |
| `pg-cloze-b1-01#2` | Sehr geehrter Herr Weber, ich schreibe Ihnen, weil die Heizung seit Montag nicht funktioniert. Ich wäre Ihnen sehr dankbar, wenn Sie bald einen Techniker schicken könnten. Die Wohnung, deren Fenster auch schlecht schließen, wird abends sehr kalt. Ich freue mich [auf] Ihre Antwort. | — | +2.74 | über |
| `rx-s-case-waschen-2sg-hand` | Du wäschst [dir] die Hände. | You wash your hands. | +2.97 | dich |
</details>
