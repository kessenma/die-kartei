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

## 5. Nacherzählen

After a story, the text hides and its pictures stay as cues. Retell in 3–5 German sentences
(typed, Pencil, or spoken with the transcript confirmed first). `WritingCheckRunner` checks the
sentences as in Aufsatz; the key points are self-ticked (Ja · Teilweise · Nein); corrections go to
the coach like Aufsatz.

Docs when it ships: `docs/SHORT_STORIES.md`, `docs/SCHREIBEN.md` (the check's callers), docs site
`features/lesen.mdx` (tag: tutor).

**Build notes (branch `ai-nacherzaehlen`, iOS; open questions in
`docs/on-device-ai/questions-nacherzaehlen.md`).**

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
