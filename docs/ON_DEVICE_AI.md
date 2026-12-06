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

### Build notes (branch `ai-scorer`, 2026-12-06)

Built: the core call, Passt auch on the Schreiben face, vetted phrase-gap choices, the switch on the
deck's start screen and in Settings, the Mac content check, and the Swift probe. Open questions:
`docs/on-device-ai/questions-scorer.md`.

**Measured on the Mac (Mac mini, Gemma 4 E2B, same 331 gaps, with the English).** The Swift scorer
(`-scorer.debugProbe`) picks the same option as the Python probe on all 331 items: 323/331 right
(97.6%), the same 8 misses; with a lead of 3 nats or more it answers 305 with 2 wrong (Python: 304,
2 wrong; one item sits at 3.06 vs 2.69). Scores differ from Python's by 0.12 nats on average
(max 1.2). Speed: 107 ms a gap, 31 ms a candidate (the candidates of a call go in one batched
forward pass; one pass per candidate was 227 ms a gap), chat template 1 ms a call, load 5–17 s;
measured while three other builds ran (load average 15–150), so the Python 67 ms isn't a fair
comparison. Phone speed: not measured (Settings ▸ Developer ▸ Scorer probe on the iPhone). Rows:
`~/ws/kartei-ai-audit/probes/results/e2b-en-swift.json` (beside the Python `e2b-en.json`) and
`gap-key-check-e2b.json`.

**Invariants.**
- The scorer only ever makes the app kinder: Passt auch replaces only „Not the card's word“ in a
  scored gap sentence (and then pre-selects nothing); a vetted deal only removes choices that may be
  right. No tutor, a busy tutor, a slow one (4 s Passt auch, 6 s a vetting call) or an error →
  exactly today's behaviour.
- German tutors only (Gemma, Granite): Apple Intelligence gives no probabilities
  (`TutorScoringError.unsupported`).
- Through the real chat template, thinking off (`applyChatTemplate(..., additionalContext:
  ["enable_thinking": false])`), the candidate as the model's own turn after
  „Übersetze ins Deutsche: <English>“ (neutral request without English), as the probe.
- One heavy resident: the load at Start goes through `loadModel` (budget, pictures, a second
  model all refused as before); a scoring call counts as a generation (eviction and loads wait) and
  refuses while another generation runs or memory is critical. The simulator never loads.
- A gap card's choices never change once it is on screen; vetting runs ahead in play order. The
  deal stays deterministic per seed: `PhraseGapPlanner.Deal` keeps the seeded pool and generator,
  `questions()` (no tutor) is byte for byte the old deal.
- A card whose pool can't give three clearly wrong choices (12 tried) becomes a flip card, like a
  deck with too few words.
- Nothing new is stored or synced.

**Rules and numbers** (`TutorScorer`, core): `leadThreshold` 3 nats (probe); `alsoFitsMargin` 1 nat
(UNMEASURED: open vocabulary; the learner's word must also be in the bundled Wiktionary). Passt
auch asks only when the face's verdict is `differentWord`, the prompt is a scored `.sentence` gap
with English, and the typed answer is one word of letters.

**Settings.**

| Key | Default | Where |
|---|---|---|
| `cards.scorer` (`TutorScorerPrefs.key`) | on | deck start screen „Passt auch prüfen · Tutor checks“ (both layouts; shown only with a German tutor on the device and Schreiben on or phrase cards with gaps), Settings ▸ Flashcards (always, caption says when a tutor is needed) |
| `scorer.showScores` (`TutorScorerPrefs.showScoresKey`) | off | Settings ▸ Developer ▸ „Scorer: show the numbers“ (DEBUG + TestFlight): the raw scores under the verdict and the gap |

Which tutor loads (`TutorScorerPrefs.tutor`): a German tutor already in memory, else the chat tutor
if it's a downloaded German tutor, else E2B → E4B → Granite 2B → Granite 3B. It stays in memory
after the deck.

**Files.** Core: `Services/Tutor/TutorScoring.swift` (protocol, errors), `TutorScorer.swift`
(rules, vetting, `ScriptedTutorScorer`, `TutorScorerPrefs`), `ScorerProbe.swift` (items, rows,
summary); `PhraseGapPlanner.deals` / `Deal`; `WriteFaceOutcome.alsoFits`, `WriteFaceRules.alsoFits`,
`verdictLine(alsoFits:)`, `WriteVerdictLine.Cause.alsoFits`. App: `MLXGenerationService.scoreCandidates`
(end of `MLXGenerationService.swift`, it reads the private container; `ScorerTiming`),
`Features/Cards/CardDeck/CardDeckView+Scorer.swift` (`DeckScorerState`, load at Start, Passt auch,
vetting, `withTimeout`, `TutorScoreReadout`), `WriteAnswerFace` (`alsoFits`, „Prüfe … ·
Checking“), `FlashcardPreviewOptionsView` (`scorer`, `scorerCaption`; Android passes nil),
`CardSettingsView`, `DeveloperSettingsView`, `Features/Settings/ScorerProbeView.swift`
(`ScorerProbeRunner`), `Features/Cards/ScorerDebug.swift`. Content check:
`training/scripts/gap_key_check.py`. Tests: core `TutorScorerTests` (18), app
`TutorScorerAppTests` (8).

**Debug launch arguments (DEBUG only).** Canned scores stand in for the tutor (MLX doesn't run in
the simulator).

| Argument | Does |
|---|---|
| `-scorer.debugOpen passtAuch` | Seeds „[debug] Bewerbung“ (a document deck) and opens the Schreiben face on „Der Kurs soll um neun Uhr _____.“ (card *beginnen*), types „anfangen“, reveals: Passt auch, nothing chosen. |
| `-scorer.debugOpen passtAuchNo` | The same with „Tisch“: the tutor disagrees, today's „Not the card's word“, Didn't know chosen. |
| `-scorer.debugOpen passtAuchChecking` | „anfangen“ revealed with a slow canned tutor (45 s): „Prüfe … · Checking“. |
| `-scorer.debugOpen gap` | The phrase gap face on „Erfahrung ___ Git“ with its choices vetted (*bei* scores close to *mit* and is swapped for *seit*). |
| `-scorer.debugOpen options` | The deck's start screen with the switch. |
| `-scorer.showScores 1` | With any of them: the numbers readout. |
| `-scorer.debugCanned 1` | The canned scorer alone, on any deck. |
| `-scorer.debugReal 1` | With a `-scorer.debugOpen` case (Mac, device): no canned scores; the deck loads the real tutor at Start. `-scorer.debugRevealDelay 25` makes the typed answer wait for the load. Prints `[scorer] loading … / ready` and each decision. |
| `-scorer.debugProbe <out.json>` | (Mac) Loads the tutor from the Hugging Face cache, scores the 331 gaps, writes the rows (the Python probe's fields + `ms`), prints the summary and the timing. `-scorer.debugProbeModel e2b\|e4b\|granite2b\|granite3b`, `-scorer.debugProbeLimit N`, `-scorer.debugProbeQuit 1`. |

Running the probe on the Mac: the signed Debug build is sandboxed, so it looks for models in its
container (`~/Library/Containers/kyle-essenmacher.german-ai-flashcards/…/huggingface/hub`, which a
shell can't read); an unsigned build crashes on CloudKit at launch. Build signed with the sandbox
off so `HubCacheLocation` reads `~/.cache/huggingface/hub` (E2B and both Granites are there):
`xcodebuild build … -destination 'platform=macOS' ENABLE_APP_SANDBOX=NO`, then
`script -q log "…/Die Kartei.app/Contents/MacOS/Die Kartei" -scorer.debugProbe out.json
-scorer.debugProbeQuit 1` (`script` keeps the output line-buffered).

**Content check** (`training/scripts/gap_key_check.py`, needs mlx-lm; nothing changed): E2B, 331
gaps, 34 s. The key loses on 8 and leads by less than 3 nats on 21 more; the list and my read are
in `questions-scorer.md` (praep-wechsel-011 as expected; also praep-wechsel-006 „in dem Kino“, the
*kämmen* items' English, and two cloze gaps where a second option is German too).

**Checked on the simulator** (iPhone 17, iOS 27.2, canned scores) with the debug opens above:
Passt auch (nothing chosen, no Nochmal schreiben), the tutor disagreeing (Didn't know chosen as
today), „Prüfe … · Checking“, the vetted gap (*bei* swapped for *seit*, readout on and off), the
start-screen switch. The „Prüfe die Auswahl …“ hold on a gap card lasts a moment and wasn't shot.
Tests: core `swift test` 399 passed; iOS `TutorScorerAppTests`, `PhraseGapPlannerTests`,
`PhraseGapCardRenderTests`, `WriteFaceFeedbackAppTests`, `WritingRecallTests`,
`WriteRecallSessionTests`, `WriteAnswerFaceRenderTests`, `CardKindTests`: 51 passed. The last
commit's DEBUG-only changes (`-scorer.debugReal`) were compiled for iOS and the Mac but not re-run
in the simulator: the iPhone 17 simulator was deleted by the same cleanup.

**Not exercised end to end with a real tutor.** The real scoring call ran on the Mac through the
probe (above); Passt auch and the vetted deal inside the player were seen only with canned scores.
The run on the Mac with `-scorer.debugReal 1` was blocked: the Hugging Face cache
(`~/.cache/huggingface/hub`) was emptied by a disk cleanup during the session (not by this branch),
and the tutors weren't downloaded again.

**Still needs Kyle's iPhone/iPad (TestFlight).** The load at Start on a phone (time, memory, the
iPad's slim headroom), Passt auch and vetting with the real tutor, the Developer scorer probe on
the phone for ms a gap, and whether 1 nat feels right on real typed alternatives.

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
