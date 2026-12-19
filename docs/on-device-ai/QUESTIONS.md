# On-device AI build: questions for Kyle

Answer on your phone: https://questions.diekartei.app/b/on-device-ai (the ids match).

All four features are on branch `on-device-ai`. Answer in one go, like `S1 keep, V3 …, L2 put back Kirche/Kirsche`.
Where you say nothing, what the app does now stays. Each question says what was assumed.

## Answered before the build

- Exam: none / not sure → Bild beschreiben waits.
- Scorer: an option on the deck's start screen that loads a tutor.
- First reach: visible, each with an off switch, Verstanden? off by default.
- One branch, one TestFlight build. iOS first.

## 1. The tutor as a scorer

S1. **The load at Start.** With „Passt auch prüfen · Tutor checks“ on (default on, your
   "visible with an off switch"), a deck with the Schreiben face or phrase-gap cards loads a German
   tutor in the background when you tap Start: E2B is about 2.7 GB in memory and takes a few seconds
   (5–17 s on the Mac mini, cold). Until it's in, every card works as before. Other decks load
   nothing. Recommend: keep it on. Alternative: off by default, or on only when a tutor is already
   in memory. *Assumed meanwhile: on, loads at Start.*
S2. **Which tutor loads.** One already in memory if it's a German tutor; else your chat tutor if it's
   a German tutor and downloaded; else E2B, then E4B, then Granite 2B, then Granite 3B.
   Recommend: keep (E2B measured 97.6%, smallest Gemma). *Assumed: as above.*
S3. **The tutor stays in memory after the deck.** It isn't unloaded when you close the deck (the
   next screen that needs a tutor reuses it; on an iPad with little room the app already drops it
   in the background). Recommend: keep. Alternative: unload when the deck closes if the deck
   loaded it. *Assumed: stays.*
S4. **How close counts as „Passt auch“.** Write „anfangen“ where the card's sentence wants
   „beginnen“: if the tutor scores your sentence at most 1 nat below the card's (and the word is in
   the bundled dictionary), the face says „Passt auch · Also fits“ and chooses no rating. This is
   **unmeasured**: the probe only had closed choices (mir/mich, der/die/das). 1 nat is strict on
   purpose; one constant (`TutorScorer.alsoFitsMargin`). Recommend: keep 1 until a small probe of
   typed alternatives (say 100 card sentences, each with one synonym and one wrong word, marked by
   a native speaker) says how far to go. *Assumed: 1.*
S5. **The English the tutor sees on the Schreiben face** is the card's English (the word's
   meaning, e.g. „to begin, to start“), not a translation of the sentence; cards don't have one. The
   probe used whole-sentence English. Recommend: keep, and measure it in the probe from S4.
   *Assumed: the card's English.*
S6. **A phrase gap with too few clearly wrong choices.** The scorer swaps a choice that scores
   within 3 nats of the key for the next one from the list (up to 12 tried). If it still can't find
   three, the card shows as a flip card, as it does today when a deck has too few words. Recommend:
   keep. Alternative: deal today's choices anyway. *Assumed: flip card.*
S7. **Full screen.** The player's full-screen view shows the same Schreiben face but doesn't ask
   the tutor (it shows today's „Not the card's word“ there). Recommend: add it there too in a
   follow-up. *Assumed: not there yet.*
S8. **Words on screen.** Switch: „Passt auch prüfen · Tutor checks“, with a caption naming the
   tutor it loads. Verdict: „Passt auch · Also fits — The tutor thinks „anfangen“ fits this
   sentence too. The card wanted beginnen. Rate it yourself.“ While it scores: „Prüfe … ·
   Checking“. Change any of them?

### Content check (training/scripts/gap_key_check.py, E2B, nothing changed)

331 bundled keyed gaps. The key loses on 8 and leads by less than 3 nats on 21 more. My read of the
8 (the full list of 29 is below):

S9. `praep-wechsel-011` „Ich fahre das Auto vor [die] Garage.“ — English „I'm driving the car in
   front of the garage.“ doesn't say the car ends up there; the tutor prefers *der* (by 4 nats).
   Recommend: English „I'm driving the car up to the front of the garage.“ (or „…into position in
   front of…“). *Unchanged.*
S10. `praep-wechsel-006` „Wir sitzen schon in [dem] Kino.“ — German says „im Kino“; the uncontracted
   form reads odd, and the tutor slightly prefers the wrong *der*. Recommend: another noun that
   doesn't contract naturally here, or accept that the exercise practises the long form. *Unchanged.*
S11. `rx-s-case-kaemmen-1sg` „Ich kämme [mich].“ with „I comb my hair.“ — the English invites „Ich
   kämme mir die Haare“; the tutor picks *mir*. Same pattern in `rx-s-case-kaemmen-2sg`. Recommend:
   English „I comb myself.“ is odd too; maybe add „die Haare“ items with *mir* and keep these.
   *Unchanged.*
S12. `pg-b2-modal-01` „Er ist nicht am Platz, er [dürfte] schon im Feierabend sein.“ — the tutor
   prefers *musste* by 1.8 nats; the key looks right to me. FYI.
S13. Second person plural reflexives (`rx-s-person-kaemmen-2pl`, `-anziehen-2pl`, and *euch* items
   with small leads): the tutor prefers *sich* — a known weak spot of the model (IDEAS.md), the keys
   are right. FYI: these are exactly the gaps the 3-nat lead keeps the scorer quiet on.
S14. `rx-s-case-ausziehen-2sg-mantel` „Du ziehst [dir] den Mantel aus.“ — tutor prefers *dich* by
   0.2; key right. FYI.
S15. Two answers that may both be right, from the near list (key still wins, by under 3 nats):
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

### Android (questions from the port)

S16. **Passt auch's dictionary on Android.** iOS asks the scorer only about a word that's in the
   bundled Wiktionary. Android doesn't ship that 42 MB database, so it checks the Goethe A1–B1 lists
   the app ships instead (their words and every word of their example sentences). That list is
   smaller (*starten* isn't in it), so Android says Passt auch less often than iOS, never more.
   Recommend: keep until Android gets the Wiktionary database. Alternative: accept any word of
   letters on Android and rely on the 1-nat margin. *Assumed: the Goethe lists.*
S17. **Phrase gaps came to Android with the scorer.** Android's player had no phrase-gap face, so
   vetting had nothing to vet: it now shows iOS's gap face (the same view, the same deal per deck,
   the same rating rules), on by default with „Gaps on phrase cards“ on the deck's start screen, as
   on iOS. Your decks with phrase cards look different on the Pixel from this build on.
   Recommend: keep (parity). Alternative: off by default on Android. *Assumed: on, as iOS.*
S18. **Which tutor loads on Android.** Same order as S2, but Android keeps one tutor and loads the
   one chosen in Model & Downloads; when the chosen tutor isn't on the phone and the scorer loads
   another (say E2B), that one becomes the chosen tutor (chat uses it too). Your Pixel has E2B
   chosen, so nothing changes there. Recommend: keep. *Assumed: as described.*

## 3. Verstanden?

V1. **Where the switch lives.** Now: „Verstanden? · Read it aloud“ under Diktat's setup (below
   Strenge Rechtschreibung), in the drill's options sheet (slider button), and in Settings ▸ Voice
   ▸ „Hören ▸ Diktat“ (the app has no Hören settings screen; Voice is where speaking lives). Off by
   default, as you decided. Keep Settings ▸ Voice, or move it?

V2. **Sentences only.** Now: the step shows after a sentence in a normal Diktat round (bank or
   course sentences). Not in Diktat ▸ Wörter (single words: a recognizer is poor at one word with
   no sentence around it), not in Diktat als Tabelle (iPad, words, Pencil-first), not in the
   Hör-Check (a test, kept as it is). Keep, or also offer it for Wörter?

V3. **The buttons before reading.** The wireframe shows „Überspringen | Weiter“ under the mic. Now:
   „Überspringen · Skip“ and „Aufnehmen · Record“ (which turns into „Stopp · Stop“ while
   recording); after the result: „Nochmal · Again“ (records again at once) and „Weiter · Next“.
   I didn't want a Weiter that does the same as Überspringen. Keep?

V4. **Which reading is kept.** Now: the last reading of a sentence (when you press Weiter) is what
   the stats count, plus how many times you read it. Recommended: keep (Nochmal is practice, the
   last try is the one you chose to move on with). Or: count the first reading, like Diktat's
   first try?

V5. **The stats.** Now: the finish screen gets a tile „Laut gelesen · Read aloud · N% of words
   understood“ (only after a round with readings), and Hören ▸ Statistik ▸ Diktat a line „Laut
   gelesen · Read aloud: N · X% understood“. Stored on the Diktat item as a small blob field
   (`readAloud`: words, understood, tries), so no sync schema change and older apps ignore it.
   A percentage is still a number: keep it, or show only „N sentences read“?

V6. **Nothing of the recording is kept.** Now: the recording is one temp file, overwritten by the
   next reading and never synced; the recognized text isn't stored either (only the counts).
   Keep? (Storing the text would let a later Lautpaare suggestion use it.)

V7. **„Beide“ order.** Now: your recording first, then the voice (a short pause between). Or voice
   first, then you?

V8. **The Mac.** Now: hidden on the Mac (`DiktatDevice.readAloudAvailable` is iOS only): the Mac's
   microphone path wasn't tried. Turn it on there once you've tried it on the phone?

V9. **The heard line.** Now: „Heard: „…zu meiner **Grußmutter** nach **Wirzburg**“ (two words of
   context, the words it didn't line up in bold) and, for a word it left out, „Nothing heard for
   „X““. The wireframe's „— the ü and the long o“ (which sound went missing) isn't built: it needs
   the Lautpaare contrasts (idea 4) to name a sound safely. Later, with Lautpaare?

V10. **Microphone purpose text.** iOS shows the app's microphone and speech-recognition purpose
    strings in the permission prompt. They still say „…speak German out loud in AI voice
    conversations“ / „…so the AI can reply and correct you“. I didn't touch the project file
    (other builds are editing it). Suggested wording: „Die Kartei uses the microphone when you
    speak German: in conversations and when you read a Diktat sentence aloud.“ and „Speech
    recognition turns your spoken German into text, on this device where it can.“ OK to change?

V11. **Numbers and compounds.** The check counts 50 ↔ fünfzig, 1980 ↔ neunzehnhundertachtzig,
    V3. ↔ dritten, Wochen Ende ↔ Wochenende, zuhause ↔ zu Hause, Fussball ↔ Fußball, Email ↔ E-Mail as
    understood. Umlauts are not folded: „schon“ for „schön“ is „nicht verstanden“ (that's the
    point of reading aloud). Clock times written as „8:30“ for „halb neun“ are not matched yet.
    Keep the umlaut rule?

V12. **The probe (Settings ▸ Developer ▸ Vorlese-Probe).** 30 bank sentences + 10 planted slips
    (4 endings, 3 articles, 3 verb forms; authored on bank sentences, one word each), a slip after
    every three ordinary sentences, the slipped word in orange. It reports: correctly read words
    missed (on the 30), slips repaired / caught / other, per kind. About 10 minutes. Run it in a
    quiet room once, and once with your normal pace; send the shared text. The numbers decide
    whether the step stays „Verstanden?“ or should say less.

### Android (questions from the port)

V13. **Recorded, then recognised.** Android's recognizer owns the microphone while it listens live,
    so Android records the reading to a WAV and hands that file to the on-device recognizer after
    Stopp (Android 13+). The result comes ~1 s after Stopp (Pixel 9a: 0.8–1.6 s). The recording is
    levelled before both (the loudest sample to 70 %, at most 16×: the raw microphone was too quiet
    for the recognizer), so „Du“ plays louder than you spoke. Recommend: keep. *Assumed: keep.*
V14. **No German on the phone's device recognizer.** Android then shows the system's „Download
    Deutsch (Deutschland)“ dialog (57.76 MB on the emulator) and, meanwhile, uses the phone's
    default recognizer, which may send the audio to Google (as iOS uses Apple's server where
    on-device isn't supported). The switch's footer doesn't say so. Recommend: keep, and add „may
    use Google's online recognizer until German is downloaded“ to the Android footer if you want
    it said. *Assumed: no copy change.*
V15. **„ein“ and „einen“ count as the same word.** The shared check (V11's number rule: every
    form of „ein“) treated „möchtest du *einen* Ei“ and „ich suche *einen* günstiges Sofa“ (the
    emulator's recognizer, for Anna's „ein Ei“, „ein günstiges Sofa“) as every word understood, so
    a misheard ending on an ein-word never shows. Recommend: in the core, let ein-forms stand in for
    each other only when one side is the digit „1“ (both apps). *Assumed: unchanged (iOS's rule).*
V16. **Android 12 and older.** No file recognition there: the reading is recognised live and
    nothing is recorded, so Du and Beide are off. Not tried (no such phone here). Recommend: keep.
    *Assumed: keep.*

FYI (Android): on the Pixel's microphone, with the Mac's speaker reading, 11 of 12 sentences were
heard; „Hier ist der Pizza besonders gut.“ came back empty three times (its clean WAV is heard),
so a learner will sometimes see „Nothing was heard“ and read again. Planted slips over the
speaker: 4 caught, 2 repaired (*kleine → kleinen*, *wichtige → wichtigen*).

## 4. Lautpaare

L1. **A native speaker's listen-through is still owed.** The pairs were checked on the Mac only:
   every word in all 10 German macOS voices, played to the German tutor (Gemma E2B) as a listener
   (`training/lautpaare/VOICE_CHECK.md`). That listener is weak: it barely tells long from short
   vowels in any voice, and the iOS voices are not the macOS `say` voices (same names, other
   builds; your iPhone's Premium/Enhanced voices weren't in the check at all). Assumed: ship to
   your TestFlight with the 39 pairs the check kept. Recommended: you (or your teacher) play
   through Hören ▸ Lautpaare once in each of your installed voices and tell me any word that
   sounds wrong or like its partner; I drop those (about 15 minutes).

L2. **26 of the 65 authored pairs were dropped by the Mac check**, among them some classics:
   Kirche / Kirsche, Beet / Bett, den / denn, ihn / in, wen / wenn, Hüte / Hütte, Bruder /
   Brüder, Apfel / Äpfel, Tier / Tür, vier / für, Liebe / lieber. Most of these are likely the
   listener failing, not the voices (it drops long/short vowels across the board). Assumed: leave
   them out until a human has heard them. Recommended: same; after your listen-through (1), I put
   back the ones you hear clearly in your voices.

L3. **Which voices.** Every installed German voice takes its turn (shuffled, never the same twice
   running), including the Eloquence voices (Grandma, Grandpa, Rocko, Eddy…) if your iPhone has
   them, as Diktat's Zufällig does with none ticked. On the Mac those robotic voices rendered
   the contrasts worst (27–41 of 65 pairs passed vs 55 for Anna). Assumed: all voices.
   Recommended: keep all for now (more talkers is what the research credits), and tell me if
   any voice sounds wrong; an option „Nur natürliche Stimmen · Natural voices only“ is a small
   addition.

L4. **Day credit.** As every Hören drill: each item counts as one Hören item (1 XP), right or
   wrong. A 20-item round takes about two minutes and gives 20 XP; a Diktat sentence gives 1.
   Assumed: the Hören rule as it is. Recommended: keep for now; if Lautpaare starts to dominate
   your day's XP, count two items as one.

L5. **The off switch.** The row is shown by default (`hoeren.lautpaareShown`, on). It hides from
   the row's swipe („Ausblenden“), or from the Lautpaare screen („Aus Hören ausblenden“); it comes
   back from Hören's ⋯ menu („Lautpaare zeigen“). Assumed: that. Recommended: keep.

L6. **Round size and order.** 20 items, fixed. Every contrast at least once, the rest mostly to
   the weaker ones; the two weakest contrasts (with history) come first; never the same pair
   twice running. Assumed: no setting for the size. Recommended: keep 20 fixed.

L7. **Stats sync as Hören rounds.** A round is a `HoerenRound` of the new kind `lautpaare`, so it
   reaches your other devices with iCloud Sync. A build from before this one (1.7 on your iPad,
   Android) shows it in Zuletzt / Verlauf as a plain „Hören“ row („17/20 right“) and counts it
   nowhere else. Assumed: fine. Recommended: fine (nothing to do).

L8. **Contrasts beyond the plan.** Besides lang / kurz, ü / u, ö / o, Umlaut-Plural and ch / sch
   I added i / ü (Kiste / Küste, liegen / lügen), e / ö (kennen / können, lesen / lösen) and
   -e / -er (bitte / bitter, Wette / Wetter, eine / einer: the endings Diktat says are hard to
   hear). Assumed: keep all eight. Recommended: keep.

L9. **Word stress is left out** (umfahren / umfahren, übersetzen / übersetzen): synthetic voices
   are unreliable at stress, and the Mac check can't judge it. Assumed: not in v1. Recommended:
   only with a carrier sentence and your listen-through.

L10. **After a wrong pick** the drill shows the contrast's one-line tip („For ü, say i and round
    your lips.“) and both words as play buttons in the same voice. Misses don't go to the coach
    or any card schedule. Assumed: that. Recommended: keep.

### Android (questions from the port)

L11. **Which voices on Android.** The drill takes turns over the phone's installed German voices
    that work offline (`DiktatDevice.voices()`, as Diktat's Zufällig): on your Pixel Google's Man 1,
    Man 2, Woman 1, Woman 2. Their online twins (same speakers, Google's server) are left out, so a
    round never stops on a lost connection; the eight `star…` voices your phone lists aren't
    downloaded and aren't offered. In the Pixel check the online twins did about as well (57–61 of
    65 pairs vs 55–63). Assumed: offline voices only. Recommended: keep; if you want more talkers,
    download more German voices in Settings ▸ Voice (they join by themselves).

L12. **Google's voices pass most of the pairs the Mac dropped.** On the Pixel, 19 of the 26 dropped
    pairs pass in 3 or 4 of the 4 offline voices (all four: wen / wenn, fühlen / füllen, Hasen /
    hassen, fuhren / führen, fuhr / für, fordern / fördern, Bruder / Brüder, Vogel / Vögel, vier /
    für, Ziege / Züge, Hefe / Höfe, Besen / bösen, Kirche / Kirsche, Liebe / lieber; three: Hüte /
    Hütte, Höhle / Hölle, Tochter / Töchter, Tier / Tür, Biene / Bühne). Still failing: Beet / Bett,
    ihn / in, den / denn, kam / Kamm, Saat / satt, Apfel / Äpfel, Mantel / Mäntel. Every bundled
    pair passes in at least 3 of the 4. But the list is shared with iOS, whose voices dropped those
    26 on the Mac. Assumed: the 39 stay as they are on both. Recommended: after your listen-through
    (L1), consider a per-platform list or a per-voice filter; the per-pair, per-voice results are in
    `training/lautpaare/pixel/VOICE_CHECK.md`.

L13. **The ⋯ menu on Android** has one item that says what it does („Lautpaare ausblenden · Hide
    Lautpaare“ / „Lautpaare zeigen · Show Lautpaare“) instead of iOS's switch: the switch drawn in
    Android's menu didn't switch. Assumed: that. Recommended: keep.

L14. **Short words on the phone's speaker.** Each word is spoken alone with no lead-in. Rendered on
    the Pixel, every word had 10–140 ms of silence before it and 270–760 ms of voice, none empty or
    cut, but whether the speaker (or Bluetooth headphones) swallows the start of „in“ or „Bett“ only
    an ear can tell. Assumed: no lead-in. Recommended: listen to a round (manual tests); if a word's
    start is lost, I add ~150 ms of silence before each word on Android.

## 5. Nacherzählen

N1. **Pictures or words as cues.** A story with pictures shows them in order (header first, then by
   paragraph, at most 6). A story without pictures shows up to 6 of its glossary words in the order
   the story uses them („1 · der Zug, 2 · besuchen …“). I didn't use the key points as cues: they're
   English, and they're what you tick afterwards. *Recommend: keep.*
N2. **How many sentences.** 3–5 is shown as the aim („Noch 2 für eine ganze Nacherzählung“), but
   Prüfen works from one sentence, and only the first 8 go to the tutor. *Recommend: keep; or block
   Prüfen under 3?*
N3. **The check's strictness about content.** The tutor never sees the story. If its "correction"
   brings in a noun you didn't write (it adds „Sofa“ to your sentence), that sentence shows
   „prüfen“, not a fix, because it's adding content, not fixing German. *Recommend: keep.*
N4. **Which tutor checks.** The story's own tutor if it's downloaded (no model swap from the
   reader), otherwise the Schreiben room's pick. Apple Intelligence is never used, as in Aufsatz.
   With no tutor at all you get „Ohne Prüfung weiter · Key points only“. *Recommend: keep.*
N5. **Coach.** On Fertig, one-word fixes (sein → seinen) go to the coach when Settings ▸ Stories ▸
   „Share story words with the coach“ is on (default on), with no extra tap, like the story quiz's
   written answers. Aufsatz asks first (its Share button). *Recommend: keep it automatic; the footer
   says it will happen. Or add a toggle on the result?*
N6. **Nothing is saved with the story.** Fertig credits the day (the words as Schreiben counts them,
   plus the time on the screen, at most 30 minutes) and the coach's slips; the retelling, the check
   and your ticks are gone afterwards. Keeping them would mean a new synced field. The unfinished
   draft is kept on this device until Fertig. *Recommend: keep for v1; or show a "last retold" date
   on the story row?*
N7. **Score.** No number is shown, only „3 von 4 Sätzen sauber · 1 prüfen“ and the key points
   „2½ of 4“. *Recommend: keep (no grade); or show the Aufsatz points too?*
N8. **„kurz zeigen“.** Hold to see the whole text; it hides when you let go. How often you peeked is
   counted but not shown anywhere. *Recommend: keep; show "2× gezeigt" on the result if you want it.*
N9. **Pencil.** On the iPad, „Stift“ opens a ruled page; „Lesen · Read my handwriting“ reads it the
   way the Schreiben page does and you confirm line by line before it becomes your text. Writing
   with the Pencil straight into the text field (Scribble) also works. *Needs your iPad: does the
   page size (two thirds of a page) suit five sentences in your hand?*
N10. **Where it's offered.** The last row of every story screen (both Lesen and Hören), and a „Weiter:
    Nacherzählen“ button in Hören after Fertig. Not on the quiz's results screen (that screen is
    shared with Android). *Recommend: keep; add it to the quiz results later if you miss it.*

FYI, not questions:

- The Android app compiles the Worum geht's? cards (`StoryGistFlow.swift`); the key-point picker
  moved into its own view there (`KeyPointTicks`). The iOS build and tests pass; the Android build
  of that file wasn't run on this branch.
- Untested here (simulator): the real tutor check, the microphone, the Pencil and holding to peek by
  finger. The screens were checked with canned results (`-stories.debugRetell …`).

### Android (questions from the port)

N11. **Which tutor checks on Android.** iOS asks the story's own tutor when it's downloaded (N4).
    Android keeps one tutor in memory and checks with the one chosen in Model & Downloads (else the
    first downloaded), exactly as Android's Aufsatz Prüfen does, so opening a story written by E4B
    never swaps your tutor. Recommend: keep. *Assumed: the chosen tutor.*
N12. **„kurz zeigen“ with TalkBack.** Holding to peek works by finger on Android. iOS also gives
    VoiceOver an action („Show the story for a moment“, 4 s); SkipUI has no custom accessibility
    actions, so TalkBack can't peek, only compare with Text zeigen after the check. Recommend: keep
    for now; if you want it, a small „4 s zeigen“ button on Android only. *Assumed: no TalkBack peek.*
N13. **Where the switch lives on Android.** Android has no Settings ▸ Stories pane yet, so
    „Nacherzählen · Retell“ is only on the New Story screen (its off footer doesn't point to
    Settings). Recommend: add it to Settings when the Stories pane comes to Android.
    *Assumed: New Story screen only.*
N14. **The E2B check reads „richtig“ where it corrected.** On the emulator the E2B GGUF answered
    `3: richtig | Sie nimmt ein Pfund Pflaumen. | (No change needed)` for „Sie nehmt ein Pfund
    Pflaumen.“ (`|` instead of ` ; `, and „richtig“ with a changed sentence): the shared parser shows
    ✓. Another run answered only line 1 (the rest „didn't answer“). Same prompt and parser as iOS,
    so it's the model; it hurts Aufsatz and Tagebuch on Android the same way. Recommend: in the
    shared parser, read a „richtig“ line whose sentence differs from the learner's as „prüfen“
    (both apps; never ✓ when the tutor changed something). Not done here: it changes iOS's check.
    *Assumed: unchanged.*

FYI (Android): the Pixel has no stories, so the retell screen and its check time weren't seen on
the phone (generating a story there would be study data); the emulator ran the whole flow.
