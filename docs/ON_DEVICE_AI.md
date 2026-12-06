# On-device AI: the planned features

Models the app already has, or gets from the system, used as instruments (to score, to listen)
rather than as writers. The audit behind this plan, with its research and probe numbers, is
`docs/on-device-ai/IDEAS.md`. Wireframes: `docs/on-device-ai/wireframes/` (`wf-N.jpg`, source
`wireframes.html`). Probe scripts: `docs/on-device-ai/probes/`.

Decided with Kyle (2026-12-06):

- Build 1, 3, 4 and 5 now, on one branch (`on-device-ai`), shipped as one TestFlight build. Idea 6
  waits (no DTZ in sight). Idea 2 (importing audio clips) is too much hassle and stays under
  "Thinking about".
- Each feature is visible with an off switch; Verstanden? is off by default.
- The scorer is an option on the deck's start screen that loads a tutor.
- iOS first; Android once they work.
- Build first, docs after: the docs site, its roadmap and What's New are updated only once Kyle
  has tried the features. Until then, build notes (files, invariants, debug args) go in the
  feature's section of this file. Open questions: `docs/on-device-ai/QUESTIONS.md`.

Nothing here is built yet. Each feature keeps the repo's rules: the model never writes grammar
content, the check never guesses (unsure shows as "prüfen"), the app computes scores, measure
before setting a threshold, one heavy resident in memory (`docs/MEMORY.md`), logic in the shared
core so Android behaves the same.

## Status

| # | Feature | Status | Wireframe | Needs |
|---|---|---|---|---|
| 1 | Scorer: "Passt auch" and vetted gap choices | Building | `wf-1.jpg` | German tutor (not Apple Intelligence) |
| 3 | Verstanden? Read a Diktat sentence aloud | Building | `wf-3.jpg` | No AI (system speech recognition) |
| 4 | Lautpaare: ear training on sound pairs | Building | `wf-4.jpg` | No AI |
| 5 | Nacherzählen: retell a story | Building | `wf-5.jpg` | German tutor (as the Aufsatz check) |
| 6 | Bild beschreiben (DTZ Sprechen Teil 2) | Later (no DTZ planned) | `wf-6.jpg` | Tutor for follow-ups; own photo needs a Gemma tutor's image input |
| 2 | Echte Stimmen: import a voice message or clip | Thinking about | `wf-2.jpg` | `SpeechTranscriber` (iOS 26) |

When a status changes, change it here in the same commit.

## 1. The tutor as a scorer

The tutor scores finished sentences (log-probability through its chat template, with the card's
English as the user turn) instead of writing. Probe: 331 keyed gaps, E2B agrees with the key 97.6%,
E4B 99.1% (IDEAS.md ▸ 1).

- **Schreiben face:** a typed word that scores as well as the card's word in the gap gets "Passt
  auch · the card wanted X", nothing pre-selected (today: "different word" + Didn't know).
- **Phrase gap face:** at deal time, a wrong choice that scores close to the key is swapped
  (`PhraseGapPlanner`). No tutor in memory → deal as today.
- **Mac content check** over every bundled gap pack before it ships. First catch:
  `praep-wechsel-011` (its English doesn't say the car ends up there).
- Core: one call beside `TutorGenerating`, candidates in, a number each out (MLX `LMOutput.logits`,
  llama.cpp logits on Android).
- First steps: the Mac content check; then a vocabulary probe (100 phrase-gap boards from Kyle's
  decks, each wrong choice marked "also fits" or not by a native speaker).
- Open: only when a tutor is already in memory, or an option on the deck's start screen that loads one?

Docs when it ships: `docs/PHRASES.md` (gap face), `docs/WRITING_RECALL.md` (`WrittenAnswerCheck`),
docs site `features/karten/schreiben.mdx` and `features/karten/index.mdx` (tag: tutor).

## 3. Verstanden? Read it aloud

After a Diktat sentence is revealed: "Jetzt du", read it aloud, see which words the recognizer
caught (understood / not understood, no score), play yourself and the voice back to back. Optional
step in the Diktat options. Own stats, never the schedule or `LearnerProfile.grammar`. The expected
sentence is never given to the recognizer as a hint. Missed sounds can point to a Lautpaare contrast.

- First step: a probe screen under Settings ▸ Developer (30 bank sentences read normally, 10 with a
  planted slip): how often a correct word is missed, how often a slip is repaired.

Docs when it ships: `docs/HOEREN.md` (Diktat), docs site `features/hoeren.mdx` (Diktat section; tag:
no AI), Settings ▸ Sources if a study is cited in the app (`FSI_DLI_ROADMAP.md` convention).

## 4. Lautpaare

A Hören row: hear one word, pick which of two, next voice. About 40 authored pairs from the Goethe
lists (long/short vowels, ü/u, ö/o, umlaut plurals, ch/sch, stress in a carrier sentence), several
system voices, stats per contrast. Pure core session logic, like `HoerenNumberGenerator`.

- First step: every pair in every voice heard once by a native speaker; pairs or voices that fail
  are dropped.

Docs when it ships: `docs/HOEREN.md` (new section), docs site `features/hoeren.mdx` (new section
with a `<Shot>` slot and tags), Settings ▸ Sources (the HVPT meta-analysis).

### Build notes (branch `ai-lautpaare`, iOS and Mac; 2026-12-06)

Built and pushed, not merged. Open questions: `docs/on-device-ai/questions-lautpaare.md`.

**What it does.** Hören ▸ **Lautpaare · Sound pairs** (a row under Worum geht's?). The start screen
lists the contrasts with percent right, rounds and a bar; a pinned bar under it says which
contrasts lead today's round („Heute: … come first; they're your weakest“), **Runde starten · 20
Paare**, and how many German voices are installed with an **add voices** link (Settings ▸ Voice);
with one voice, a line says every word will sound the same. The drill plays one word in one
voice; two big buttons (word + English) to pick; right/wrong shows on the buttons and in a line
(a wrong pick adds the contrast's tip); both words play side by side in that voice; **Weiter**.
The voice's name and „Stimme 3 von 5“ show under the speaker. The finish: score, this round per
contrast, the mix-ups with their voice, Noch eine Runde.

**Files.**

| What | Where |
|---|---|
| Content types and checks, round planner, voice plan, round state, stats per contrast (pure, core) | `Services/Hoeren/Lautpaare.swift` (in `DieKarteiCore/core_files.txt`) |
| Start screen, contrast row, bar, `LautpaareSetup` | `Features/Hoeren/Lautpaare/LautpaareView.swift` |
| Drill and finish, saving | `Features/Hoeren/Lautpaare/LautpaareDrillView.swift` |
| Debug seeder and screens | `Features/Hoeren/Lautpaare/LautpaareDebug.swift` (+ cases in `HoerenDebug.swift`) |
| Hören row, swipe to hide, ⋯ menu to show again | `Features/Hoeren/HoerenHubView.swift` |
| New kind, item fields | `HoerenRoundKind.lautpaare`, `HoerenItem.soundPair` / `soundContrast` (`Models/Hoeren/HoerenItem.swift`); `HoerenStats.lautpaareAsked/Right` and a „Lautpaare“ line in Statistik |
| Pairs | `Resources/lautpaare.json` (built, don't edit) from `training/lautpaare/lautpaare_candidates.json` (authored) by `training/scripts/lautpaare_build.py` |
| Voice check | `training/scripts/lautpaare_voice_check.py`, results `training/lautpaare/VOICE_CHECK.md` (+ `voice_check_results.jsonl`, `voice_check_summary.json`) |
| Tests | core `LautpaareTests` (15), iOS `LautpaareContentTests` (5); `scripts/check_content.py` runs the build script's rules on the bundle |

**Invariants.**

- Pairs are authored by hand and bundled; nothing is generated at runtime. Every word has an
  English gloss, a part of speech and a source: `goethe-a1|a2|b1` (the word or its lemma is a
  headword), `wiktionary` (the form is in `wiktionary_de.db`), or `closed-class` (wen, den, vier,
  diese, eine…: in neither list). The build stops on a word with none.
- A round: 20 items; each contrast at least once, the rest mostly to the weaker ones (score =
  (right+1)/(asked+2), so an unheard contrast sits at ½); the two weakest contrasts with history
  lead the round; before any history, a plain mix. Within a contrast, the weakest pairs first and a
  repeated pair plays its other word. Never the same pair twice running when a swap allows it.
- Voices: every installed German AVSpeech voice (`DiktatDevice.voices()`, as Diktat's Zufällig with
  none ticked) in shuffled turns, never the same voice twice running with 2+; one voice: always it;
  none: the app's voice. A word is spoken alone, with Diktat's music rule (`hoeren.music`).
- Replays before answering count (`HoerenItem.replays`; first pass = right with none). Playing the
  two words after the answer doesn't.
- Storage: a `HoerenRound` of kind `lautpaare`, items as `HoerenItem` (`expected` = the word
  played, `typed` = the word picked, `voice`, `soundPair`, `soundContrast`). The two new fields are
  optional blob fields, left out of the JSON when nil: no codec, record or golden change. Synced
  like every Hören round. An older build reads the kind as unknown: a plain „Hören“ row with
  „17/20 right“ in Zuletzt/Verlauf, skipped by its stats (tested on a record with an unknown kind).
  Stats per contrast are folded from the items, so a pair dropped later keeps its contrast's history.
- Day credit as every Hören drill: `HoerenScoringService.save` → `StudyDay.hoerenItems` += items
  (1 XP each). Nothing goes to the coach, `applyDrillResult` or a card's schedule.
- A debug screen state is never saved as a round.

**Settings keys.** `hoeren.lautpaareShown` (Bool, default **true**): the row in Hören; hidden by
the row's swipe or the screen's „Aus Hören ausblenden“, shown again from Hören's ⋯ menu.
Round size 20 (`LautpaarePrefs.roundSize`, no setting). The music rule is Diktat's `hoeren.music`.

**Debug launch arguments** (DEBUG): `-hoeren.debugOpen lautpaare` (start screen),
`lautpaareSeeded` (twelve rounds seeded first, ü/u and i/ü weak, e/ö never heard; refuses while
sync runs; rounds tagged `sourceRaw = lautpaare:debug`), `lautpaareDrill` (a fresh round, seed 11),
`lautpaareAnswered` (first item answered wrong), `lautpaareRight` (answered right),
`lautpaareMidway` (9 of 20), `lautpaareFinish` (the finish). Add `-hoeren.debugVoices 1` for five
named voices (the simulator has one German voice); `-hoeren.lautpaareShown 0` hides the row.

**The Mac voice check.** 65 authored pairs (8 contrasts) × 10 German macOS voices (Anna compact and
super-compact, the eight Eloquence voices: Eddy, Flo, Grandma, Grandpa, Reed, Rocko, Sandy,
Shelley; no Premium/Enhanced German voice is installed on this Mac), each word rendered with `say
-v <identifier>`, 16 kHz WAV, played to the Gemma 4 E2B tutor (4-bit, mlx-vlm 0.8.3) asked „Welches
Wort hörst du: "A" oder "B"?“. Per clip: log P(target) − log P(other), both orders averaged. The
listener has strong word priors (it hears „Stadt“ for both Staat and Stadt), so a pair passes in a
voice when its two clips pull apart in the right direction by more than the same word does between
two voices (null 80th percentile = 0.28 nats; 11 700 comparisons). Kept when it passes in at least
half the voices (an indistinguishable pair survives that ~3% of the time). **Kept 39 of 65.**

| Contrast | Authored | Kept |
|---|---|---|
| lang / kurz | 16 | 6 |
| ü / u | 6 | 4 |
| ö / o | 4 | 3 |
| Umlaut-Plural | 9 | 4 |
| i / ü | 9 | 5 |
| e / ö | 6 | 4 |
| ch / sch | 5 | 4 |
| -e / -er | 10 | 9 |

| Voice | Pairs passed (of 65) | Right word for both clips |
|---|---|---|
| Anna (compact) | 55 | 40 |
| Anna (super-compact) | 30 | 13 |
| Flo | 41 | 17 |
| Shelley | 39 | 17 |
| Reed | 37 | 16 |
| Eddy | 36 | 15 |
| Rocko | 32 | 14 |
| Grandpa | 30 | 12 |
| Grandma | 27 | 9 |
| Sandy | 27 | 9 |

Dropped: Hüte/Hütte, wen/wenn, Beet/Bett, fühlen/füllen, ihn/in, den/denn, kam/Kamm, Höhle/Hölle,
Saat/satt, Hasen/hassen, fuhren/führen, fuhr/für, fordern/fördern, Bruder/Brüder, Tochter/Töchter,
Apfel/Äpfel, Vogel/Vögel, Mantel/Mäntel, Tier/Tür, vier/für, Ziege/Züge, Biene/Bühne, Hefe/Höfe,
Besen/bösen, Kirche/Kirsche, Liebe/lieber. Per-voice failures per pair: `VOICE_CHECK.md`.

Read it with care: the listener is a 2B model that barely tells vowel length in any voice (6 of 16
long/short pairs survive), and it does far better on the most natural voice (Anna compact) than on
the formant-synth Eloquence voices, so a drop often means "the listener can't", not "the voice
can't". **iOS voices are not the macOS `say` voices** (other builds; the Premium/Enhanced voices
learners install weren't checked at all), and **a native speaker's listen-through is still owed**
(questions file, 1–2). Word-stress pairs (umfahren / umfahren) are left out of v1: synthetic voices
are unreliable at stress and this check can't judge it.

**Needs Kyle's iPhone.** Every kept pair in his installed voices by ear (and whether a voice
should be left out); the sound of a single isolated word in Premium/Enhanced voices; music ducking
between words; the feel of 20 items (about two minutes?).

Screens (iPhone 18 Pro Max simulator): `~/.hermes/cache/scratch/ai-lautpaare/shots/`.

## 5. Nacherzählen

After a story, the text hides and its pictures stay as cues. Retell in 3–5 German sentences
(typed, Pencil, or spoken with the transcript confirmed first). `WritingCheckRunner` checks the
sentences as in Aufsatz; the key points are self-ticked (Ja · Teilweise · Nein); corrections go to
the coach like Aufsatz.

Docs when it ships: `docs/SHORT_STORIES.md`, `docs/SCHREIBEN.md` (the check's callers), docs site
`features/lesen.mdx` (tag: tutor).

## 6. Bild beschreiben

Only if the exam is the DTZ (telc B1 and Goethe B1 have no picture task). About 30 pictures drawn
once on the Mac and bundled, authored content points per picture, the Redemittel as phrase cards,
follow-up questions from the tutor. Later, a learner's own photo through a Gemma tutor's image
encoder (it is in the published MLX files; the app loads text only; IDEAS.md ▸ "The tutors can
already see and hear").

- First step for the own-photo variant: a Mac probe, 20 everyday photos on E2B and E4B.

Docs when it ships: a new `docs/BILD_BESCHREIBEN.md` (or a section of the doc for wherever it lands),
docs site `features/sprechen.mdx`.

## Thinking about (not planned)

**2. Echte Stimmen · Real voices in.** Share a voice message, memo or podcast clip to the app; it
becomes a time-aligned transcript (`SpeechTranscriber`, iOS 26: per-run time range and
confidence) to read sentence by sentence and take as a self-checked Diktat in the speaker's voice.
On the device only. Parked 2026-12-06: importing clips is a hassle for the learner. Revisit if
listening to real speech becomes the bottleneck. The Gemma tutors' own audio input could be the
Android route.

## When one of these ships

The usual rules in `CLAUDE.md` apply (docs site maintenance, What's New). On top of them:

1. Write or extend the feature's own doc (the "Docs when it ships" line above), with invariants,
   files and debug launch arguments, like the other `docs/*.md`.
2. Update the docs site page named above: section, `<Tags>`, `<Shot>` slot.
3. Set the status in the table here, and move anything the build decided differently into the
   feature's doc (this file keeps the plan, not the details).
4. If it was put on the docs site roadmap (`docs-site/content/docs/roadmap.mdx`), take it off.
5. Add its line to `CLAUDE.md`'s list of instruction files if it got a new doc.
