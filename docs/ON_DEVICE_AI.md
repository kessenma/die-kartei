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
| 1 | Scorer: "Passt auch" and vetted gap choices | Built on iOS and Android, not tried yet | `wf-1.jpg` | German tutor (not Apple Intelligence) |
| 3 | Verstanden? Read a Diktat sentence aloud | Built on iOS and Android, not tried yet | `wf-3.jpg` | No AI (system speech recognition) |
| 4 | Lautpaare: ear training on sound pairs | Built on iOS and Android, not tried yet | `wf-4.jpg` | No AI |
| 5 | Nacherzählen: retell a story | Built on iOS and Android, not tried yet | `wf-5.jpg` | German tutor (as the Aufsatz check) |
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
`docs/on-device-ai/QUESTIONS.md`.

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
in `docs/on-device-ai/QUESTIONS.md` (praep-wechsel-011 as expected; also praep-wechsel-006 „in dem Kino“, the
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

### Android (branch `on-device-ai`, 2026-12-06)

Built: llama.cpp scoring behind the same `TutorScoring`, the Developer probe, the start-screen
switch and Settings ▸ Flashcards, Passt auch on the Android Schreiben face, and vetted phrase-gap
choices; the phrase-gap face itself came to Android with it (it wasn't there). Same constants
(1 nat margin, 3 nat lead), same keys (`cards.scorer`, `scorer.showScores`, `cards.phraseGaps`).

**How it scores** (`TutorEngine.score`, `TutorStore: TutorScoring`). Same method as MLX: the
candidate tokenized on its own (no BOS, specials not parsed) after the user turn rendered by the
core's `ChatPromptFormat` (Gemma's byte-identical template, the model turn opened, thinking off;
BOS from the tokenizer); score = the sum of its tokens' log-probabilities (`llama_get_logits_ith`,
log-softmax in double in C, `CLlama.c` `kartei_log_probs`, built `-O2` even in the debug APK).
What differs is the batching: the engine's context has two separate KV streams (chat and check,
`kv_unified = false`), and llama.cpp copies a whole stream to give a sequence a prefix there, so
the candidates don't run side by side as sequences in one `llama_decode`. Instead, in the check
slot, the prompt plus the candidates' common first tokens (the sentence up to the gap) are read
once, each candidate reads only its own rest from there, and `llama_memory_seq_rm` cuts the slot
back before the next. The prompt stays cached for the next call (a vetting deal's second batch).
On the CPU a token costs about the same alone or in a batch, so this loses little; per call it is
~25 shared tokens (~11 of them cached), ~4 own tokens a candidate, ~4 decodes and ~18 logit rows.
A scoring call counts in `TutorStore.activeGenerations`, refuses (`busy`) while a reply, check or
story runs, while a load runs, or when the phone reports low memory; the load at Start goes
through `TutorStore.loadTutor`/`ensureLoaded` (the RAM gate; Android holds one tutor).

**Measured: the 331-gap probe** (Settings ▸ Developer ▸ Scorer probe, E2B Q4_K_M GGUF; rows in
`files/scorer-probe-<model>.json` with the iOS probe's fields; copies beside the MLX rows:
`~/ws/kartei-ai-audit/probes/results/e2b-en-llama-emu.json`, `e2b-en-llama-pixel.json`).

| | Right | Lead ≥ 3 answers (wrong) | ms a gap |
|---|---|---|---|
| iOS/MLX 4-bit (Mac mini, `e2b-en-swift.json`) | 323/331 | 305 (2) | 107 |
| Android emulator (arm64 AVD, CPU) | 321/331 | 303 (2) | 296 |
| Pixel 9a (Tensor G4, CPU, 4 threads) | 321/331 | 305 (2) | 1114 (832 the first 40) |

Same two wrong above the lead as MLX (`rx-s-person-kaemmen-2pl`, `praep-wechsel-011`). Four items
flip against MLX, all near-ties there: `rx-s-case-ausziehen-2sg-mantel` (MLX wrong *dich* by 0.47,
llama.cpp right *dir*), and three *euch* items now wrong (`rx-s-person-waschen-2pl-gesicht` *sich*
by 1.9, MLX right by 0.38; `rx-s-person-umziehen-2pl-t-schnell` *sich* by 0.09, MLX 0.35;
`rx-s-person-rasieren-2pl-gesicht` *dir* by 0.74, MLX 2.57) — the model's known 2nd-plural
weak spot (S13), below the 3-nat lead either way. Scores differ from MLX by 0.8 nats on average
(per option; the long cloze texts drift by up to 9 nats in absolute terms, equally across their
options, so their picks all stay right): Q4_K_M against MLX 4-bit, no sign of a template, BOS or
off-by-one bug (those move every score by tens of nats). The Pixel picks
as the emulator on all 331 (scores within 0.4 nats on average: other CPU kernels), so the same four
flips. Pixel speed: 332 ms a candidate in the engine; the first 40 gaps took 832 ms each, then the
phone warmed up and slowed to 1.1–1.6 s (six minutes of steady load). In the app a Passt auch call
scores two candidates and a gap's first vetting call four, inside their 4 s and 6 s limits. Where
the time goes: ~4 `llama_decode`s a call, each streaming the weights once (the Pixel generates 13.6
tokens/s, ~74 ms a decode), plus the prompt. A faster route, not built: a second small llama
context with a unified KV cache for the scorer, where `llama_memory_seq_cp` shares the prompt with
every candidate for free and all the candidates' rests go in one decode (~2 decodes a call); it
costs its own compute buffer next to the tutor, to be measured first.

**Device checks.** Emulator, seeded deck (Settings ▸ Developer ▸ Seed „[debug] Bewerbung“, iOS's
`ScorerDebugSeeder` rows plus *anfangen* and *sich freuen auf*), Anki, real tutor: the start
screen shows „Passt auch prüfen“ with the tutor named (`android-shots/scorer/emu-start-option.png`);
Start loaded E2B in 3–7 s; „beginnen“ written for *anfangen* („Der Film soll um acht Uhr _____.“)
scored Δ +2.5 → „Passt auch · Also fits“, nothing pre-selected (`emu-passt-auch.png`); „anfangen“
for *beginnen* (Δ −3.4) and „starten“ (not in the word list) kept „Not the card's word“, Didn't
know chosen; „sich bewerben _____“ swapped *auf* (−4.2) and *für* (−3.0, key −1.9) for *seit*, *von*,
*an* (`emu-gap-vetted.png`); a gap card already on screen before the tutor was ready kept its deal
and showed no readout. No FATAL. Pixel 9a (the
debug APK installed with `install -r`; Kyle's data untouched; E2B already chosen): the probe (load
2.6 s; app memory PSS 0.38 GB before, 3.1–3.2 GB with E2B in memory while scoring, mostly the
GGUF's mapped pages; no FATAL), and the switch in Settings ▸ Flashcards
(`pixel-settings-flashcards.png`). Not seen on the Pixel: the deck start screen and opening a deck
with the switch on. The Pixel has no Library decks (Wortschatz starts without a start screen, and
leaving it mid-session keeps a paused session), and adding a deck there would be data; the emulator
covered both, and the probe covers the load and memory. The probe's rows file was copied off the
phone and deleted there.

**What differs from iOS, and why.**
- *Passt auch's word check.* iOS requires the word in the bundled Wiktionary; Android doesn't ship
  that database (42 MB; `KasusWiktionary` answers nil), so `ScorerWords` uses the Goethe A1–B1
  lists the app ships: their words and every word of their example sentences (inflected forms
  included). Narrower than Wiktionary (*starten* isn't in it), so Android says Passt auch less
  often, never more. Question S16.
- *Phrase gaps are new on Android* (`PhraseGapCardView` linked, `answerGap` as iOS's), on by
  default with the switch on the start screen, as on iOS. Question S17.
- *The tutor that loads* becomes the chosen tutor when it isn't already (Android keeps one tutor
  and loads the chosen one); only when the chosen tutor isn't on the phone. Question S18.
- No `-scorer.debug…` launch arguments (Android has none): the probe and a seeder under
  Settings ▸ Developer (debug builds) instead. No „Prüfe die Auswahl …“ shot (it lasts a moment).
- Android's player has no full-screen card, so S7 doesn't arise there.

**Files.** Core (shared with iOS): `Services/Tutor/DeckScorer.swift` (new: `DeckScorerState`,
`DeckScorer.alsoFits`, `DeckScorer.vet`, `vetOrder`, `withTimeout`, moved out of iOS's
`CardDeckView+Scorer`, which now calls them), `PhraseGapPlanner.seed(topic:)` and
`taughtVerbPrepositions()` (moved out of iOS's `prepareGapQuestions`). Linked iOS views:
`Features/Cards/PhraseGapCardView.swift` (`private` dropped on its state for Skip, the option row
`readableWidth`), `Features/Cards/TutorScoreReadout.swift` (moved out of `CardDeckView+Scorer`).
Android: `TutorEngine.swift` (`score`, `ScoreStats`), `TutorStore.swift` (`TutorScoring`,
`activeGenerations`, `scoreTotals`), `CLlama.c` + `include/kartei_scoring.h`, `Package.swift`
(`-O2` for CLlama), `CardPlayerView.swift` + `CardPlayerView+Scorer.swift` (load at Start, Passt
auch, gaps, vetting, `ScorerWords`), `WriteAnswerFace.swift` (`alsoFits`, „Prüfe … · Checking“, the
readout), `ScorerProbeScreen.swift`, `SettingsView.swift` (Flashcards switch; Developer: numbers,
probe, seeder), `DeckLibrary.seedScorerDebugDeck`.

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

Open questions: `docs/on-device-ai/QUESTIONS.md`.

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
- The recording is one file (`tmp/verstanden-du.caf`; Android `files/verstanden-du.wav`),
  overwritten by the next; the recognized text isn't stored.
- Sentences only: not Diktat ▸ Wörter, not the iPad table, not the Hör-Check (`check:` rounds).
- iPhone, iPad and Android (`DiktatDevice.readAloudAvailable`; Android: where the phone has a
  speech recognizer, see Android below); the Mac returns false (microphone path untried).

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

### Android (branch `on-device-ai`, 2026-12-06)

Built: the same step, result and probe on Android. iOS's `ReadAloudStepView` and
`ReadAloudProbeView` are linked into the Android module (no Android copies); the switch shows in
Diktat's setup and options sheet (both linked) and in Android's Settings ▸ Voice ▸ „Hören ▸
Diktat“; the finish tile and the Statistik line come with the linked `DiktatView` and
`HoerenStatsList`. Same key (`hoeren.diktatReadAloud`, off), same comparison and stored counts.

**How Android hears the reading.** Android's `SpeechRecognizer` owns the microphone while it listens
live, so the learner's own recording („Du“) and the recognition can't both come from one live
session. Android records first, then recognises the file:
- `GermanMic` (GermanVoice, transpiled): `AudioRecord` (`VOICE_RECOGNITION`) into a 16 kHz mono
  16-bit WAV, the level for the meter ten times a second. When it stops, the loudest sample is
  brought up to 70 % of full scale (at most 16×): that source has no automatic gain, and the
  Pixel's microphone a metre from the Mac's speaker came in at −35 to −42 dBFS, which the on-device
  recognizer heard as nothing; the same file ×6 was heard right.
- `GermanEar.recognizeFile`: the WAV handed to the recognizer as its audio
  (`EXTRA_AUDIO_SOURCE` + channel count / encoding / sample rate, Android 13+), de-DE, from where the
  voice starts (`GermanMic.speechStart`: 0.3 s before the first 100 ms within 20 dB of the loudest).
  The file session heard nothing at all when the file opened with 2–3 s of silence (as when Record
  is tapped well before reading); the same files with the silence cut were heard. One segmented
  session over the file (`EXTRA_SEGMENTED_SESSION` = audio source), so a pause doesn't end it.
  `createOnDeviceSpeechRecognizer` first; no hint, no biasing strings.
- `ReadAloudRecognizer` (Android's `ReadAloudStepView+Platform.swift`, under iOS's name; iOS's is a
  typealias for `SpeechRecognitionService`): Record → `GermanMic`, Stopp → recognise →
  `onFinal`, with a watchdog (12 s + twice the audio). If the on-device session ends with an error
  it tries the phone's default recognizer (which may send the audio to Google), then both
  unsegmented. A fresh recognizer per file; the service's error 11 (it was still unbinding the last
  session; a reused recognizer failed every second time) is retried twice after 0.4 s. Error 12/13
  (no German on the device) asks the system for the pack (a system „Download Deutsch (Deutschland)“
  dialog, 57.76 MB on the emulator) and uses the default recognizer for the rest of the app run.
  Every other reading starts on the device again.
- `ReadAloudPlayback` (same file, iOS's API): „Du“ through `GermanMic`'s `MediaPlayer`, „Stimme“
  through the Hören player, „Beide“ you → 0.35 s → voice, as iOS.
- The recording is `files/verstanden-du.wav` (probe: `files/verstanden-probe.wav`), not the cache:
  on the nearly full emulator, `installd` purged the cache copy a second after a reading
  (`Purging …/cache/verstanden-du.wav`), so „Du“ found nothing.
- Android 12 and older can't hand a file to the recognizer: there the reading is recognised live
  (`AndroidSpeechInput`) and nothing is recorded, so Du and Beide stay off with iOS's line „Your
  recording couldn't be kept this time.“ (not tried: no such device here).
- The microphone permission is asked at the first Aufnehmen (iOS: same moment).

**Testing without a person.** Settings ▸ Developer (debug builds) ▸ „Vorlese-Probe · Read-aloud
probe“ is iOS's probe, linked (its device lines, Copy and Share in `ReadAloudProbeView+Platform`
per app). „Vorlese-Probe aus Dateien · WAV probe“ (Android only, `ReadAloudWavProbeScreen`)
recognises every WAV in `files/readaloud-wav/` the same way as a reading; `07-….wav` is scored as
probe item 7 with the probe's own summary; lines go to logcat („ReadAloud WAV probe: …“). The
40 probe sentences were rendered with `say -v Anna` (the 10 slipped ones as read, slip included),
`afconvert -f WAVE -d LEI16@16000 -c 1`, pushed with `adb exec-in "run-as … cat > files/readaloud-wav/NN.wav"`.
In debug builds a WAV at `files/readaloud-debug.wav` stands in for the microphone recording (the
emulator runs `-no-audio`): it is what „Du“ plays and what is recognised.

| WAV probe, 40 Anna files | Correct words missed | Slips repaired / caught / other | Time |
|---|---|---|---|
| Emulator (arm64 AVD, on-device pack after the download) | 3 of 191 | 3 / 6 / 1 | 0.1–0.5 s a file after hand-over |
| Pixel 9a (Android 16, on device) | 1 of 191 („Tee“) | 3 / 7 / 0 | 0.4–0.6 s typical (91.8 s of audio in 27 s, retries included) |

Repaired on both: *kleine → kleinen* Balkon, *wichtige → wichtigen* Termin; on the Pixel also
*andere → anderen* Firma, on the emulator *gelest → gelesen* (and *warmer Pullover* →
„wärmepullover“). Misses on the emulator: *Nehmen* („entnehmen“), *morgens*, *Tee*.

**Pixel 9a, real microphone** (the Developer probe, the Mac mini's speaker beside the phone playing
`say -v Anna`; nothing saved: Weiter never tapped). Final build, 12 sentences: 11 heard, the result
0.8–1.6 s after Stopp.

| Said (slip in *italics*) | Heard |
|---|---|
| Wollen wir heute Abend mal fernsehen? | wollen wir heute abend mal Fernsehen |
| Wir haben leider keinen Garten. | wir haben leider keinen Garten |
| Das Auto steht vor der Tür. | das Auto steht vor der Tür |
| Ich trinke morgens immer Tee. | ich trinke nirgends MRT |
| Zu dieser Hochzeit kommen mehr als fünfzig Gäste. | zu dieser Hochzeit kommen mehr als 50 Gäste |
| Die Wohnung hat auch einen *kleine* Balkon. | … einen kleinen Balkon (repaired) |
| *Die* Hund ist noch jung. | die Hund ist noch jung (caught) |
| Meine Schwester *kommen* am Dienstag. | meine Schwester kommen am Dienstag (caught) |
| Mein Kind *sind* noch ein Baby. | mein Kind sind noch ein Baby (caught) |
| Ich habe dir auf *der* Mailbox gesprochen. | … auf der Mailbox gesprochen (caught) |
| Morgen habe ich einen *wichtige* Termin. | … einen wichtigen Termin (repaired) |
| Hier ist *der* Pizza besonders gut. | nothing (3 tries; the clean WAV of it is heard) |

Earlier builds, same set-up: as recorded (no levelling), 0 of 2 heard; levelled but with the
leading silence, 1 of 4.

**Emulator, a Diktat round** (3 sentences, study data on the emulator only, stand-in WAVs): the
switch in the setup (`emu-setup-switch-on.png`), the revealed sentence with „Jetzt du“
(`emu-jetzt-du.png`), the microphone prompt at the first Aufnehmen (`emu-permission.png`), the
recording state (`emu-recording.png`). „Er hat ein *reicher* Mädchen geheiratet.“ was heard
„mich Michael hat ein reicher Mädchen geheiratet“: *Er* and *reiches* not understood, „Heard:
„**mich Michael** hat ein **reicher** Mädchen …““ (`emu-result.png`); Nochmal read it again (tries
2). „Bringen Sie mir bitte noch *ein* Kaffee!“ came back „…einen Kaffee“: every word understood
(the recognizer repaired it; `emu-result-2.png`). The third was skipped. Du played (⏹ while
playing, `emu-du-playing.png`), Beide and Stimme ran (the emulator has no sound out). The finish:
„Laut gelesen 2 · Read aloud · 85 % of words understood“ (`emu-finish.png`); Hören ▸ Statistik ▸
Diktat „Laut gelesen · Read aloud 2 · 85% understood“, the same after an app restart
(`emu-stats.png`); stored `readAloud` {words 6, understood 4, tries 2} and {7, 7, 1}. Settings ▸
Voice's switch is the same key (`emu-settings-voice.png`). The probe screen (`emu-probe-heard.png`).
No FATAL. Pixel: the probe (`pixel-probe-mic-heard.png`), the WAV probe (`pixel-wav-probe.png`),
Settings ▸ Voice with the switch off (`pixel-settings-voice.png`); the microphone permission was
granted for the test and revoked after, the test files deleted, no probe run saved.

**What differs from iOS, and why.**
- *Recorded, then recognised:* no words appear while reading (iOS doesn't show them either), and the
  result comes about a second after Stopp (iOS: up to 1.2 s for the last word).
- *„Du“ is levelled:* the learner hears the recording brought up to a fixed loudness (iOS plays it
  as recorded).
- *The fallback recognizer:* where the phone has no German on the device, the default recognizer
  (Google's, may be online) hears it until the pack is there (iOS: Apple's server where on-device
  isn't supported). Question V14.
- *Android 12 and older:* live recognition, no recording (not tried).
- *No launch arguments:* the WAV probe and the stand-in WAV instead.

**Seen, not from this change.** The linked Diktat second-try card's letter row (ä ö ü ß Ä Ö Ü) is
wider than the card on a phone, so the row and the field sit shifted left (`emu-jetzt-du.png`,
top). Settings' footer on Android lists „iCloud Sync“ among the panes still to come (an Apple word
the copy lint can't see: it's built from pane titles).

**Files.** Android: `GermanVoice/GermanMic.swift` (new), `GermanVoice/GermanEar.swift`
(`recognizeFile`, `releaseFile`), `SharedViews/ReadAloudStepView+Platform.swift`
and `ReadAloudProbeView+Platform.swift` (new), `ReadAloudWavProbeScreen.swift` (new),
`SharedViews/DiktatView+Platform.swift` (`readAloudAvailable`, `readAloudStep`),
`VoiceSettingsView.swift`, `SettingsView.swift` (Developer rows), `IOSViewShims.swift`
(`buttonBorderShape`), `shared_views.txt`, colorset `ld-1E7B34-5FD27A`. iOS (moves, behaviour
unchanged): `ReadAloudStepView+Platform.swift` (new: `ReadAloudRecognizer` typealias,
`readAloudURL`, `ReadAloudPlayback` moved out of the view file), `ReadAloudProbeView+Platform.swift`
(new: device lines, Copy, Share moved out), `private` dropped on the two views' `@State`, TalkBack
words on three icons (`.spokenAs`, `decorativeSystemImage:`).

## 4. Lautpaare

A Hören row: hear one word, pick which of two, next voice. About 40 authored pairs from the Goethe
lists (long/short vowels, ü/u, ö/o, umlaut plurals, ch/sch, stress in a carrier sentence), several
system voices, stats per contrast. Pure core session logic, like `HoerenNumberGenerator`.

- First step: every pair in every voice heard once by a native speaker; pairs or voices that fail
  are dropped.

Docs when it ships: `docs/HOEREN.md` (new section), docs site `features/hoeren.mdx` (new section
with a `<Shot>` slot and tags), Settings ▸ Sources (the HVPT meta-analysis).

### Build notes (branch `ai-lautpaare`, iOS and Mac; 2026-12-06)

Built and pushed, not merged. Open questions: `docs/on-device-ai/QUESTIONS.md`.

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

### Android (branch `on-device-ai`, 2026-12-06)

Built: the same Hören row, start screen, drill and finish on Android. iOS's `LautpaareView.swift`
and `LautpaareDrillView.swift` are linked into the Android module (no Android copies); same key
(`hoeren.lautpaareShown`, on), same pairs (`lautpaare.json`), same planner, voice plan, round and
stats (core `Lautpaare.swift`), same Statistik line and Zuletzt rows (linked `HoerenStatsList`).

**How it's split.** The start screen is now `LautpaareStartView` (shared): it takes the saved
rounds and the Voice screen. `LautpaareView` is per platform in `LautpaareView+Platform.swift`:
iOS's holds the `@Query` and `VoiceSettingsView(modelManager:)` (as before), Android's reads
`HoerenHistory.lautpaare` and Android's Settings ▸ Voice. The drill's saving and „Noch eine Runde“'s
history are `saveRound()` / `lautpaareHistory()` in the same files: iOS a `HoerenRound` through
`HoerenScoringService.save`, Android a `HoerenRoundRecord` of kind lautpaare with iOS's fields
through `HoerenHistory.save` (the day's Hören items and seconds: `StudyDay.hoerenItems` += items).
iOS's look and behaviour are unchanged (`LautpaareContentTests` 5/5, `SyncGoldenTests`); for Skip
the views lost `private` on their state, the speaker's shadow sits on its circle, `[]` became
`.noTraits`, and two icons got TalkBack words. A round saves when it ends or when the drill is left
with at least one answer (as iOS): leaving before the first answer saves nothing.

**Voices.** `DiktatDevice.voices()`, as Diktat's Zufällig: the speech engine's German voices that
are installed and work offline. On the Pixel 9a and the emulator that is Google's Man 1, Man 2,
Woman 1, Woman 2 (`de-de-x-deb/deg/dea/nfh-local`, shown „(Enhanced)“: quality 400); their online
twins are left out (question L11), and the eight `star…` voices the Pixel lists aren't downloaded.
Each item plays in the planner's voice, shuffled turns, never the same twice running (emulator
round: 20 items, the four voices in turn, no repeat). The caption under the speaker names it
(„Stimme 3 von 4 · Woman 1 (Enhanced)“); with fewer than two voices the footer and „add voices“
lead to Android's Settings ▸ Voice. The start screen waits for the engine to list its voices (as
Diktat's setup does). One word per item, spoken alone, no lead-in: rendered on the Pixel, every
word was voiced 270–760 ms after 10–140 ms of silence, none empty or cut (question L14 for the
speaker itself). No music rule on Android (`DiktatDevice.musicAvailable` is false).

**Device checks.** Emulator (study data there only): the row (`emu-hoeren.png`), the start screen
(`emu-start.png`: „Erste Runde“, „4 German voices installed · add voices“), a full round (`emu-drill`,
`emu-answered`, `emu-finish`): 4/20, every contrast listed, the mix-ups with their voice; Fertig ·
Done showed the percentages per contrast at once and „Heute: ü / u and Umlaut-Plural come first“; a
round left after 3 answers saved „2/3 right“; Zuletzt and Statistik „Lautpaare · Words told apart 26%
of 23“ (`emu-stats.png`), the same after an app restart; stored items carry `soundPair`,
`soundContrast`, `voice` (`de-de-x-deb-local`); the day's `hoerenItems` was 27 after them (23 Lautpaare
items plus the day's Diktat and gist). Noch eine Runde saved the round (13/20) and started a fresh
one at 1 / 20 (`emu-start-history.png`). Hide from
the screen, the row's swipe (`emu-row-swipe.png`) and the ⋯ menu (`emu-menu.png`) hide and show the
row. No FATAL. Pixel 9a (`install -r`, Kyle's data kept): the Hören room and the start screen
(`pixel-hoeren.png`, `pixel-start.png`, dark), three drills opened and their first word played and
replayed in Woman 1, Woman 1 and Man 2 (`pixel-drill.png`), each left with Fertig before answering:
nothing saved (the contrasts still „neu“, no Zuletzt). The answered and finished states on the Pixel
came from Developer ▸ Lautpaare screens, which never save (`pixel-answered.png`,
`pixel-finish.png`). No FATAL.

**The Pixel's voice check** (Developer ▸ Lautpaare-Stimmencheck: `GermanVoice.synthesize`, i.e.
`TextToSpeech.synthesizeToFile` at the drill's rate, into `files/lautpaare-voicecheck/<voice>/
<word>.wav`; `words.txt` there adds words; 1032 files in 284 s on the Pixel, the offline voices in
~59 s; pulled with `adb exec-out run-as … tar`, then `lautpaare_voice_check.py android|listen|summary`
with `LAUTPAARE_CLIPS` / `LAUTPAARE_OUT`; the renders were deleted from the phone after).
All 65 authored pairs, threshold 0.28 (the Mac's), the same E2B listener:

| Pixel voice | Pairs passed (of 65) | Right word for both clips | Bundled 39 passed |
|---|---|---|---|
| Man 1 (offline) | 58 | 42 | 38 |
| Man 2 (offline) | 58 | 40 | 38 |
| Woman 1 (offline) | 55 | 36 | 37 |
| Woman 2 (offline) | 63 | 35 | 38 |
| the four online twins | 57–61 | 38 | 37–39 |

Every bundled pair passes in at least 3 of the 4 offline voices; 19 of the 26 pairs the Mac dropped
pass in 3 or 4 of them (Beet / Bett, ihn / in, den / denn, kam / Kamm, Saat / satt, Apfel / Äpfel,
Mantel / Mäntel still fail). The list is unchanged (question L12). Per pair and voice:
`training/lautpaare/VOICE_CHECK.md` ▸ Android, `training/lautpaare/pixel/`, `pixel-online/`.

**What differs from iOS, and why.**
- *The ⋯ menu* has a button that says what it does („Lautpaare ausblenden / zeigen“), not a Toggle:
  SkipUI's menu drew the Toggle but it didn't switch (question L13).
- *The row's swipe* works because the row sits in a one-item `ForEach`: SkipUI's List only swipes a
  ForEach's rows.
- *Bold inside a line* („**Heute:**“, „**Richtig**“, „**Nicht ganz**“) is drawn plain: SkipUI drops
  the bold of a `Text` interpolated into a `Text`.
- *Voices:* Google's offline voices, no music rule; iOS: every installed AVSpeech voice.
- *No launch arguments:* Developer ▸ Lautpaare screens opens the drill answered, right, midway or
  finished (iOS's `lautpaareAnswered|Right|Midway|Finish`, never saved). A drill opened there right
  after the app starts can come up in the app voice (the engine hasn't listed its voices yet).

**Files.** Shared (linked): `Features/Hoeren/Lautpaare/LautpaareView.swift` (`LautpaareStartView`),
`LautpaareDrillView.swift`. iOS: `LautpaareView+Platform.swift` (new). Android:
`SharedViews/LautpaareView+Platform.swift` (new), `HoerenView.swift` (row, swipe, ⋯),
`HoerenHistory.swift` (`lautpaare`), `LautpaareVoiceCheckScreen.swift` (new: the voice check and
`LautpaareDebugStagesScreen`), `SettingsView.swift` (Developer rows), `GermanVoice.swift`
(`synthesize`), `shared_views.txt`, symbolsets `person.wave.2`, `speaker.wave.3.fill`. Scripts:
`core_sync.py` (copies `lautpaare.json` to Android's resources), `lautpaare_voice_check.py`
(`android`, `listen --pairs kept`, `LAUTPAARE_OUT`, `--title`; a summary keeps VOICE_CHECK.md's
hand-written tail), `docs/android-parity/icon-map.csv`.

## 5. Nacherzählen

After a story, the text hides and its pictures stay as cues. Retell in 3–5 German sentences
(typed, Pencil, or spoken with the transcript confirmed first). `WritingCheckRunner` checks the
sentences as in Aufsatz; the key points are self-ticked (Ja · Teilweise · Nein); corrections go to
the coach like Aufsatz.

Docs when it ships: `docs/SHORT_STORIES.md`, `docs/SCHREIBEN.md` (the check's callers), docs site
`features/lesen.mdx` (tag: tutor).

**Build notes (branch `ai-nacherzaehlen`, iOS; open questions in
`docs/on-device-ai/QUESTIONS.md`).**

- **Where.** The story screen's last row, „Nacherzählen · Retell“ (both modes), and in Hören a
  „Weiter: Nacherzählen“ button under the compare card once Fertig is pressed. Pushed like the quiz.
- **Setting.** `stories.retell` (Bool, default `true`): the story setup screen's „Nach der
  Geschichte · After the story“ section and Settings ▸ Stories, the same `@AppStorage` key. Off
  hides both entries. The key and default live in the core (`StoryRetell.settingKey`).
- **Screen.** Title, level, „Text verborgen“ with a press-and-hold „kurz zeigen“ (the text shows
  while held, counted in `Step.peeks`). Cues: the story's pictures, header first then by paragraph
  (`StoryImageRecord`, at most 6). A story without pictures shows its glossary words in the order
  the story first uses them (at most 6; words the story never uses are left out). Not the key
  points: those are English and are what the learner ticks afterwards. A text field (autocorrect
  off, as in Schreiben); „Sprechen“ (`SpeechRecognitionService`, de-DE, no hints: the transcript
  waits in a „Gehört · Heard“ card to fix, add or drop; Prüfen waits until it's decided); on an iPad
  „Stift“: a ruled page (`PencilPad`, 768 × 704) read with `JournalInkReader` and confirmed line by
  line in `JournalHandwritingSheet` (now built on a `Source`: ink, typed text, take, cancel). The ink
  is never written to disk. iPadOS Scribble also works in the text field.
- **Check.** `WritingCheckRunner` on `StoryRetell.checkEntry`: an essay-kind `JournalEntryRecord`
  (the Aufsatz rules, score computed but not shown) at the story's level, no focus, no target. Its
  prompt is the story's title only, so the stray-noun gate reads a correction that adds other story
  nouns as „prüfen“ (adding content is not a language fix). The tutor never sees the story. At most
  8 sentences go to the tutor (`maxCheckedSentences`); 3–5 is the target, shown as a hint, nothing
  blocks. Tutor: the story's own tutor when the Schreiben rules allow it (downloaded, not Apple
  Intelligence: `WritingTutorPick.options`), else the Schreiben pick (`preferredTutor`). With no
  tutor, „Ohne Prüfung weiter · Key points only“.
- **After the check.** Each sentence ✓, ✎ with the word diff (`DiffText`) and the short why, or ?
  with a „prüfen“ pill; the counts line and the tutor's comment under them. „Ändern · Edit“ goes back
  to the text and drops the check (ticks stay). Key points through `KeyPointTicks` (extracted from
  Worum geht's?'s compare card; the same 0/1/2 format). „Text zeigen“ shows the story and scrolls to it.
- **Fertig** (`StoryRetellRecorder.finish`, once per attempt): `StudyLogService.record(.writing(words),
  seconds:)`, words of the checked text, time on the screen capped at 30 minutes; one-word fixes
  (`StoryRetell.coachCorrections`, the Aufsatz hand-off's filter) to `noteWrittenCorrections` when
  `storyFeedsCoach` is on, as the quiz's written answers do. Never `LearnerProfile.grammar`.
- **Storage.** Nothing kept with the story (`StudyStory` is synced; no schema change). The draft is
  kept on this device only (`stories.retellDraft.storyID` / `.text`, one at a time) until Fertig.
- **Files.** Core: `Services/StoryRetell.swift` (in `core_files.txt`), tests
  `DieKarteiCore/Tests/DieKarteiCoreTests/StoryRetellTests.swift` (18). iOS:
  `Features/Stories/Retell/` (`StoryRetellView`, `StoryRetellParts`, `StoryRetellPencilSheet`,
  `StoryRetellDebug`), `Services/StoryRetellRecorder.swift`, tests
  `german-ai-flashcardsTests/StoryRetellTests.swift` (4). Touched: `StoryDetailView`,
  `StorySetupView`, `StorySettingsView`, `StoryGistFlow` (`KeyPointTicks`, shared with Android:
  not built for Android here), `JournalHandwritingSheet`, `ContentView` (the debug presenter).
- **Debug (DEBUG only).** `-stories.debugRetell write|peek|spoken|checking|checked|ticked|text|nopictures|notutor|pencil`
  seeds the debug story (adds key points) and opens the screen full screen; add
  `-stories.debugRetellSheet 1` for a 393 × 820 sheet (the iPhone's compact layout on an iPad).
  `-stories.debugOpen 1 -stories.debugRetell entry` scrolls the story screen to its row;
  `-stories.debugRetell settings` opens Settings ▸ Stories. The canned tutor answers in the check's
  line format, so its reply goes through the real parser and gates.
- **Needs Kyle's device / the Mac app.** The tutor check itself (MLX doesn't run in the simulator),
  the spoken path (microphone, recognizer), the Pencil page and reading real handwriting, the
  press-and-hold peek by finger.

### Android (branch `on-device-ai`, 2026-12-06)

Built: the same screen on Android, from the story screen's last row (Lesen and Hören) and from
„Weiter: Nacherzählen“ under Hören's compare card after Fertig; the switch on the New Story screen.
Same key (`stories.retell`, default on), same rules (`StoryRetell`, core), same draft keys.

**One screen, two hosts.** iOS's `StoryRetellView` is linked into the Android module instead of an
Android copy. It now takes a `StoryRetellHost` (core, `Services/StoryRetellHost.swift`): the story
(`StudyStoryFacts`), the theme's tutor, the picture cues, the tutor (`WritingTutor`), the coach's
correction hint, a microphone (`SpeechInput`), appear/disappear, and Fertig. iOS's host
`StoryRetellBox` (StoryRetellView+Platform.swift) does what the view did itself before (SwiftData,
MLX, `SpeechRecognitionService`, `SyncInUse`, `StoryRetellRecorder`, the DEBUG states, which it reads
from `StoryRetellDebug.state`); iOS opens it through `StoryRetellScreen` (story screen, DEBUG
presenter). Android's host is `AndroidStoryRetellHost` (StoryRetell+Android.swift). Pieces only one
platform has keep the same names on both sides: `pencilButton`, `retellPencilSheet`,
`retellPeekGesture`, `retellPeekAction`, `retellPlatformAppear`, `StoryRetellPictureStrip`. Also
shared now: `StoryRetellParts.swift` (word cues, sentence row; the picture strip moved to its own iOS
file), `RecordingControls.swift` (moved out of ConversationView), and `StoryRetellEntrySection`,
`StoryRetellContinueButton` (StoryReaderSections) and `StoryRetellSetupSection` (StorySetupSections),
which iOS's story screen and setup screen now use too. iOS's look and behaviour are unchanged
(`StoryRetellFlowTests` 4/4, `SyncGoldenTests`; core tests through check_android).

**The check** runs exactly as Android's Aufsatz check: `WritingCheckRunner` on
`StoryRetell.checkEntry` with `TutorStore` as the `WritingTutor` (llama.cpp, the 90-second
watchdog), the coach's hint from `CoachMemory`. Fertig: `StudyLog.record(.writing(words), seconds:)`
and `CoachMemory.noteWrittenCorrections` when „Share story words with the coach“ is on.

**What differs from iOS, and why.**
- *Which tutor checks:* the phone's chosen tutor, else the first downloaded one (as Android's Prüfen
  picks). iOS prefers the story's own tutor; Android holds one tutor, so using the story's would
  swap the learner's tutor. Question N11.
- *Cues are words:* Android stories have no pictures (no picture engine, no sync), so the host gives
  none and the screen shows the glossary words, as iOS does for a story without pictures. The entry
  row and the switch say „with words from the story as cues“ there.
- *No Pencil:* no stylus path on Android yet (docs/android-parity/stylus.md); `ThisDevice.kind` is
  never `.iPad`, and Android's `pencilButton`/`retellPencilSheet` are empty.
- *The peek:* SkipUI's long press reports the press but never the release, so Android holds the
  peek with a drag that starts at the touch (`DragGesture(minimumDistance: 0)`): down shows, up
  hides. SkipUI has no custom accessibility actions, so TalkBack has no „Show the story for a
  moment“ (iOS VoiceOver does); after the check, Text zeigen. Question N12.
- *The switch* is only on the New Story screen: Android has no Settings ▸ Stories pane yet. Its off
  footer leaves out „Settings ▸ Stories has the same switch“. Question N13.
- No `-stories.debugRetell` (Android has no launch arguments). `schreiben.debugCanned` in
  defaults.xml gives the canned Schreiben tutor here too.

**Fixed on the way.** Android's List keys all its rows together: the checked sentences (ids 0, 1, 2…)
and the key points (offsets 0, 1, 2…) crashed it on scroll („Key "Optional(0)" was already used“);
the sentences now have string keys (`retellRowKey`). `android_symbols.py --check` didn't read the
linked views or `decorativeSystemImage:`; it does now, which found *mic*, *text.append*, *minus*
(this screen) and three older gaps on Android (*crown.fill*, *radio.fill*: story styles;
*square.stack*: Schreibblatt). The Schreiben check's raw reply is logged (`logger.info`).

**Device checks.** Emulator (arm64 AVD, E2B Q4_K_M GGUF, real tutor), story „Samstag auf dem
Markt“ (A2, 3 key points, no pictures): the entry row, word cues (die Birne, probieren, die
Pflaume, das Pfund), four typed sentences, the press-and-hold peek (shown while held, hidden after),
Sprechen (the microphone permission, the listening card with , . ? Restart, Stopp; the emulator has
no audio, so no transcript), Prüfen, the result, key points ticked (2½ of 3), Text zeigen (scrolls
to the story), Fertig: today's `wordsWritten` 0 → 27 and `writingSeconds` 0 → 137, the draft gone.
The draft survived an app kill and a reinstall. Hören: Fertig · Save, then „Weiter: Nacherzählen“
opened the screen. The switch off hid the row; on again. A second check, left with Back: nothing
credited. No FATAL after the key fix. Shots in `on-device-ai/android-shots/nacherzaehlen/`.

| Check (emulator, E2B) | Time from Prüfen |
|---|---|
| 4 sentences, tutor not loaded (load ~5 s) | 15–16 s |
| 3 sentences, tutor loaded | 8 s |

**The E2B check's answers** were weak, and that's the model, not the port: same prompt and parser
as iOS, and Android's earlier Tagebuch check shows the same. Its raw reply on the emulator used `|`
for the separators and said „richtig“ while writing a corrected sentence: `3: richtig | Sie nimmt
ein Pfund Pflaumen. | (No change needed)` for „Sie nehmt …“, read as ✓. One run answered only the
first line (the rest „didn't answer“); another gave ✓ ✓ ✎ ? with *ihre → ihr, Pflaumen → Pflaume*
as the fix. The tutor's comment named things the learner didn't write („the imperative form“).
Question N14.

**Pixel 9a: not run.** The Pixel has no stories (checked read-only), and generating one there would
be study data, so the retell screen, the check time and the result weren't looked at on the phone.
The APK is installed (`install -r`, data kept) and the New Story screen's switch shows
(`pixel-setup-switch.png`); no FATAL. Person checks in `android-parity/manual-tests.md`.

**Files.** Core: `Services/StoryRetellHost.swift` (new). Shared views (linked): `Features/Stories/
Retell/StoryRetellView.swift`, `StoryRetellParts.swift`, `Features/Conversation/RecordingControls.swift`;
`StoryReaderSections.swift`, `StorySetupSections.swift` (sections added). iOS: `StoryRetellView+
Platform.swift`, `StoryRetellPictureStrip.swift` (new), `StoryRetellDebug.swift`, `StoryDetailView`,
`StorySetupView`, `ConversationView` (touched). Android: `StoryRetell+Android.swift` (new),
`StoryViews.swift`, `StorySetup.swift`, `SchreibenViews.swift` (reply log), symbolsets; scripts:
`android_symbols.py`, `docs/android-parity/icon-map.csv`.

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
