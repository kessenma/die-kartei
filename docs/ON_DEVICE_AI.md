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

### Build notes (branch `ai-verstanden`, iOS; not yet tried on a device)

Open questions: `docs/on-device-ai/questions-verstanden.md`.

**Flow.** With the switch on, a revealed sentence in a normal Diktat round gets „Jetzt du · Your
turn“ under the result (and under the second try, if open) in place of the Weiter button: the red
mic (or „Aufnehmen · Record“) starts, „Stopp“ stops (it also stops by itself after 30 s), and the
recognizer's final result is awaited for up to 1.2 s. The result card: each word green (verstanden)
or grey and struck (nicht verstanden), the two counts, „Heard: „…zu meiner **Grußmutter** nach
**Wirzburg**““ (two words of context, unmatched words bold; „Nothing heard for „X““ for a word left
out), Vergleichen · Compare with **Du** (the recording), **Stimme** (the item's Diktat voice and
music rule), **Beide** (you, a 0.35 s pause, the voice), the note „A recognizer is not a teacher…“,
then Nochmal (records again at once) / Weiter. Before a result: Überspringen / Aufnehmen. The
drill scrolls the card into view when a recording starts or a result comes in.

**Invariants.**
- The expected sentence is never given to the recognizer (no `contextualStrings`, no custom
  language model); `SpeechRecognitionService` says so in its header.
- Never a score, a grade or „falsch“; a missed word is „nicht verstanden“.
- Nothing reaches the SRS schedule, `LearnerProfile.grammar`, `noteSlips`/`DiktatCoachNotes`, the
  Diktat score (`correct`, `diktat`) or the Hören deck. Only `HoerenItem.readAloud` (words,
  understood, tries; the last reading of the sentence) is stored: a blob field, nil left out of the
  JSON, so no codec, record or golden change, and older apps ignore it (tested).
- The recording is one temp file (`tmp/verstanden-du.caf`), overwritten by the next; the recognized
  text isn't stored.
- Sentences only: not Diktat ▸ Wörter, not the iPad table, not the Hör-Check (`check:` rounds).
- iOS only (`DiktatDevice.readAloudAvailable`): Android's `DiktatView+Platform.swift` has `false` and
  an empty `readAloudStep`; the Mac returns false too (microphone path untried).

**The comparison** (`ReadAloudCheck`, core, Foundation only). Words split as `DiktatScorer.words`;
key = lowercase, ß → ss, hyphens and apostrophes dropped, € / % / & as words; umlauts not folded
(„schon“ for „schön“ is a miss). Digits match number words both ways through `GermanNumberSpeller`
(0–2100, years 1100–1999, ordinals 1–100 with endings, every form of „ein“; „1.000“ is a thousand).
A word-level edit distance where a 1:1 match or a compound split/joined up to three ways costs 0;
fillers (äh, ähm, hm…) are dropped; extra words never count. Missed words between two matches are
paired with the unmatched heard words there (one heard word for several misses goes to the most
alike). Not handled: clock times written as „8:30“.

**Stats.** `DiktatRoundStats.readAloud/readAloudWords/readAloudUnderstood` → a „Laut gelesen“ tile
on the finish (only after a round with readings); `HoerenStats.readAloudSentences/Words/Understood`
→ a line in Hören ▸ Statistik ▸ Diktat. Never mixed into the Diktat numbers.

**The probe** (Settings ▸ Developer ▸ Vorlese-Probe, DEBUG + TestFlight, iOS). `ReadAloudProbe`
(core): the 30 bank sentences (Goethe A1/A2 examples; a test checks they are in the bank) and 10
bank sentences with one authored slip each (4 endings, 3 articles, 3 verb forms), a slip after
every three ordinary ones, the slipped word in orange. Each reading's recognized text is kept
(`readAloudProbe.run`, earlier runs under `readAloudProbe.earlierRuns`). Results: correctly read
words missed (the 30), slips repaired (heard as the correct form) / caught / other, per kind; a
device header (app, model, OS, recognizer locale, on-device or not); Copy / Share in a pinned bar.

**Files.**

| What | Where |
|---|---|
| Comparison, stored record | `Services/Hoeren/ReadAloudCheck.swift` (core) |
| Probe sentences, slips, summary, report | `Services/Hoeren/ReadAloudProbe.swift` (core) |
| Jetzt du, result, playback | `Features/Hoeren/Diktat/ReadAloudStepView.swift` (iOS) |
| Hook in the shared drill | `DiktatView.swift` (`readAloudOn`, `noteReadAloud`, scroll), `DiktatView+Platform.swift` (iOS `readAloudStep`; Android stub) |
| Setting | `DiktatPrefs.readAloudKey`, `DiktatReadAloudSection` (setup + options sheet), Settings ▸ Voice ▸ „Hören ▸ Diktat“ |
| Recording to a file, wait for the final result | `SpeechRecognitionService.start(recordingTo:onFinal:)`, `stop(waitForFinal:)` |
| Probe screen | `Features/Settings/ReadAloudProbeView.swift`, row in `DeveloperSettingsView` |
| Debug | `Features/Hoeren/Diktat/ReadAloudDebug.swift` |
| Tests | core `ReadAloudCheckTests` (21), iOS `ReadAloudTests` (5) |

**Settings keys.**

| Key | Default | What |
|---|---|---|
| `hoeren.diktatReadAloud` | `false` | Verstanden? after each revealed sentence |
| `readAloudProbe.run`, `readAloudProbe.earlierRuns` | – | the probe's current and earlier runs (this device) |

**Debug launch arguments** (DEBUG; the simulator has no microphone).

| Argument | Does |
|---|---|
| `-hoeren.debugOpen readAloud` | The wireframe's sentence answered with „meine“, revealed, „Jetzt du“ (forces the step on). |
| `-hoeren.debugOpen readAloudRecording` | The same with a fake recording running (moving bars, the timer). |
| `-hoeren.debugOpen readAloudResult` | The result from a canned transcript; `-hoeren.debugHeard "<text>"` sets it (default „Wir fahren am Wochenende zu meiner Grußmutter nach Wirzburg“). Du / Beide look enabled but there is no recording to play. |
| `-hoeren.debugOpen readAloudDenied` | The microphone refused. |
| `-hoeren.debugOpen readAloudFinish` | A three-sentence finish with two sentences read aloud (the „Laut gelesen“ tile). |
| `-hoeren.debugOpen readAloudProbe` / `readAloudProbeResults` | The probe fresh / with a canned 40-sentence run. |
| `-hoeren.diktatReadAloud 1` | The switch on for one launch (any Diktat screen). |

**Needs Kyle's iPhone.** Everything with a microphone: permissions on first use, real recognition
(on-device de-DE), the recording and its playback after the record → play audio-session switch,
Beide, the 30 s stop, the final-result wait, music from another app while recording, and the probe
run itself. Screens from the simulator (iPhone 17e): `~/.hermes/cache/scratch/ai-verstanden/shots/`.

## 4. Lautpaare

A Hören row: hear one word, pick which of two, next voice. About 40 authored pairs from the Goethe
lists (long/short vowels, ü/u, ö/o, umlaut plurals, ch/sch, stress in a carrier sentence), several
system voices, stats per contrast. Pure core session logic, like `HoerenNumberGenerator`.

- First step: every pair in every voice heard once by a native speaker; pairs or voices that fail
  are dropped.

Docs when it ships: `docs/HOEREN.md` (new section), docs site `features/hoeren.mdx` (new section
with a `<Shot>` slot and tags), Settings ▸ Sources (the HVPT meta-analysis).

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
