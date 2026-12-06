# On-device AI in Die Kartei: where it could do more

> The audit behind `docs/ON_DEVICE_AI.md` (the plan and status live there). Kept as written on
> 6 Dec 2026; numbers here are the probe's, not re-run.

Ideas only; nothing is built. Written 6 Dec 2026 from a read of `main` (a6fd9c5) and its feature
docs, a look at what other apps do, and a few small probes run on the Mac mini. The probe scripts
and their text results are in `probes/` next to this file (the per-item JSON stayed on the Mac
mini, `~/ws/kartei-ai-audit/probes/results/`).

## Short version

The app already uses its tutors for most things a language model can write or correct: chat,
corrections, stories, the essay check, worksheets, job prep. More of that would be more of the
same. The gaps I found are of another kind: models the app already has, or gets from the system,
used as **instruments** (to score, to listen, to transcribe) instead of as writers.

Five ideas, in the order I would look at them:

1. **The tutor as a scorer.** Ask the tutor which of several answers is most probable, instead of
   asking it to write. Measured here on 331 hand-keyed gaps from the app: E2B agrees with the key
   97.6% of the time, E4B 99.1%. It attacks one specific problem: a right answer marked wrong.
2. **Real voices in.** A voice message, voice memo or podcast clip becomes a time-aligned text to
   read, replay sentence by sentence, and write as a Diktat. Everything in Hören today is a
   synthetic voice.
3. **Verstanden? A listener for reading aloud.** The recognizer the chat already uses, pointed at
   a sentence the app knows: which words did it not catch. Sits at the end of a Diktat sentence.
4. **Lautpaare.** Ear training on sound contrasts (Staat / Stadt, Mutter / Mütter) across several
   voices. The best-evidenced item here, and it needs no tutor at all.
5. **Nacherzählen.** After a story, retell it in German with the story's own pictures as cues.
   Every part exists already: the pictures, the key points, the sentence check.

One finding on the way, which touches ideas 2, 3 and 5: **the tutor files on the phone still
contain Gemma's image and audio encoders, and they work.** On the Mac the shipped E2B tutor
described a photo in German and wrote down a spoken sentence word for word. The app loads the text
part only. Details after idea 5.

After that: two bits of plumbing, what I looked at and would leave out, the probe numbers, and
four questions for you.

## How I filtered

"Not gimmicky" is already written down in this repo. An idea had to pass these:

- The model never writes grammar content. Retrieve, don't generate (`docs/VOCAB_EXAMPLES.md`).
- The check never guesses. Unsure shows as "prüfen", never as wrong (`docs/SCHREIBEN.md`).
- The app computes scores. The tutor judges sentences and never grades.
- Measure first, thresholds later (the gist, ink and Lebenslauf probes).
- One heavy resident in memory (`docs/MEMORY.md`).
- Logic lives in the shared core, so Android behaves the same.

And one more of mine: the learner can say what it did for them in one sentence, without the word
"AI".

## What the app uses today, and what sits unused

In use:

- **Tutors** (Gemma 4 E4B and E2B, Granite 3B and 2B; Apple Intelligence where it is allowed):
  chat with corrections, nudges and hints, stories with questions and key points, free-response
  grading, the essay and journal check, the worksheet check, job prep, word and handout
  translation, self-report notes, the article cross-check.
- **Picture models**: Core ML on the device, MLX on the Mac, OpenRouter.
- **Vision and PencilKit**: scans, handwriting.
- **Speech**: text to speech everywhere. Speech recognition only in chat and Say it
  (`SpeechRecognitionService`, called from `ConversationSession` and `SayItView`).

Not in use (checked in the code, and on this Mac under macOS 27.2):

| Instrument | State today | Idea |
|---|---|---|
| The tutor's token probabilities | Never read. Every call generates text (`container.generate`). | 1 |
| `SpeechTranscriber` (iOS 26) | Not used. Lists de-DE, de-AT and de-CH here. Gives a time range and a confidence for each run of text, and reads audio files. | 2 |
| Speech recognition outside chat | Not in Hören, cards or stories. | 3 |
| Several voices as training material | Diktat can rotate voices (Zufällig, Abwechselnd). No contrast drill. | 4 |
| Apple's Translation framework | Not imported. A tapped word outside the glossary is a tutor call (`SingleWordTranslator`). | Plumbing |
| Embeddings | None. Apple's word and sentence embeddings do not exist for German on this Mac. The contextual one does, and did poorly in a small check. | Left out |
| Guided generation (`@Generable`) | A TODO file in `Services/`. | Plumbing |
| Gemma's image and audio input | Gemma 4 E2B and E4B accept both.[22] The encoders are in the shipped tutor files and worked in a test on the Mac. The app loads the text part only. | See "The tutors can already see and hear" |

## What other apps do

- The big cloud apps centre on conversation. Duolingo has Video Call, Roleplay and Explain My
  Answer.[7] Babbel Speak runs scenario tasks and gives feedback on the tasks and vocabulary after
  the conversation, without interrupting during it.[6]
- Seedlang has you record yourself and compare with native speakers.[24] One review has a section
  on its lack of automated feedback.[8]
- The on-device language apps I found are all voice chat: Sayelle (a fine-tuned Qwen 2B, Whisper
  and Kokoro),[3] BetterSpeak (Gemma 4 E2B),[4] and Google's XR Language Teacher in AI Edge
  Gallery (Gemma 4 E2B, Parakeet, PocketTTS).[5]
- Die Kartei already has that, with tutors trained for it and gates around their answers. So I
  did not look for another kind of chat.
- From Private Mind: answers that link back to the passage they came from, and benchmarks on the
  user's own hardware.[1] The app has the second (Messungen, the probes). The first is under
  "Looked at and left out", with the reason.

---

## 1. The tutor as a scorer

**What it is.** Today every tutor call asks for text, and the app then parses and gates that
text. A language model can also be asked a narrower question: here are four finished sentences,
how probable is each? No generation, no parsing, nothing to make up. This is how research tests a
model's grammar: BLiMP checks whether a model gives the acceptable sentence of a minimal pair the
higher probability.[20]

**Measured.** The probe takes 331 gaps the app ships with hand-written keys (229 reflexive, 54
from the placement check, 48 preposition exercises), fills in each option, and scores the
sentence as the tutor's own turn through its real chat template. One run per tutor, on the Mac.

| Tutor | Sentence alone | With the card's English | English, and a lead of 3 or more |
|---|---|---|---|
| Gemma 4 E4B (v4) | 302 right (91.2%) | 328 right (99.1%) | answers 316 of 331, 0 wrong |
| Gemma 4 E2B | 300 (90.6%) | 323 (97.6%) | answers 304, 2 wrong |
| Granite 3.3 2B | 295 (89.1%) | 318 (96.1%) | answers 266, 2 wrong |
| Granite 4.1 3B | 293 (88.5%) | 298 (90.0%) | answers 256, 6 wrong |

"Lead" is how far the best option is ahead of the second, in log-probability. Time per gap: 67 ms
for E2B and 121 ms for E4B on the Mac mini. Phone speed is not measured.

What I read in it:

- **The small tutors can do this.** As gist judges the two Granites agreed with the gold labels on
  52–54% of points (`training/GIST_PROBE.md`). It is a different task, so the numbers don't compare
  directly, but scoring finished sentences is clearly easier for them than judging in words.
- **The lead works as "unsure".** Below it the app says nothing, which fits "the check never
  guesses".
- **The misses are the useful part.** With the sentence alone, many "wrong" picks were correct
  German that only the English side rules out: "Ich kaufe dir ein Buch." (key: mir), "Du putzt mir
  die Zähne." (key: dir), "Die Katze läuft unter dem Bett." (key: das). The scorer was seeing a
  second valid answer, and that is exactly the signal wanted.
- **One bundled item to look at.** With the English side, all four tutors still missed
  `praep-wechsel-011`: "Ich fahre das Auto vor ___ Garage.", keyed *die*, English "I'm driving the
  car in front of the garage." The English doesn't say that the car ends up there.

**Where the learner would notice.**

- **Choice boards with exactly one right answer.** The phrase gap face takes its three wrong
  choices from a list of prepositions or from the deck (`PhraseGapPlanner`). It takes the first
  three that are the right kind of word. Nothing checks that a wrong choice is really wrong. A made-up example: "Erfahrung ___ Git" with *mit* as the key and
  *in* among the choices. At deal time, a choice that scores close to the key gets swapped out.
- **A typed answer that also fits.** `WrittenAnswerCheck` calls any other word "different word"
  and pre-selects Didn't know. If the learner's word scores about as well in the gap sentence as
  the card's word, the app could say "passt auch · the card wanted X" and pre-select nothing.
- **A gate for ungeprüft sentences.** Examples from AI decks, stories and chats are self-check
  only today, and the planned sentence maker (`docs/WRITING_RECALL.md`, Phase 5) is "never scored".
  A sentence could earn a scored gap when the card's word clearly beats the deck's other words in
  it. That checks the gap, not the sentence's German.
- **A content check on the Mac, before anything ships.** Run the scorer over every bundled gap and
  each new pack, and read the items it disagrees with. No app change, and it found one today.

**How it fits.** One new call beside `TutorGenerating` in the core: candidates in, one number per
candidate out. MLX returns logits from the model call (`LMOutput.logits` in mlx-swift-lm), and
llama.cpp has them too (the vendored `llama.h` on Android). Apple Intelligence gives no
probabilities, so this is tutor-only, like the essay check. Loading a 2–4 GB tutor for a
flashcard is a real cost: use it when a tutor is already in memory, or behind an option on the
deck's start screen.

**What the probe did not measure.**

- Only closed choices: pronouns, articles, prepositions, verb forms. "Does this other noun also
  fit?" is open vocabulary, the first three uses above lean on it, and it is unmeasured.
- Probability favours common words. A rare right word can lose to a common wrong one.
- It needs the English side: with the sentence alone, about one gap in ten goes wrong.
- Second person plural is a weak spot. E2B picked "Ihr zieht sich an." over *euch*, with and
  without the English.
- One run, on the Mac, against keys nobody re-checked for this.
- The tutors must be scored through their chat template. As raw text E2B dropped to 73%.

**First step.** The Mac content check (small). Then a vocabulary probe: 100 phrase-gap boards
dealt from your own decks, each wrong choice marked "also fits" or "doesn't" by a native speaker,
to see whether the lead separates the two.

**Size.** Content check S. The core call plus vetting the phrase gap board M.

---

## 2. Real voices in

**What the learner gets.** Share a voice message, a voice memo or a podcast clip to Die Kartei.
It becomes a text with its audio: tap a sentence to hear it again or slower, tap a word to look it
up and save it, then take the clip as a Diktat in the speaker's real voice.

**Why it is worth it.** Every sound in the Hören room is a synthetic voice reading clean text.
Real speech is faster, slurred, regional and noisy, and `docs/FSI_DLI_ROADMAP.md` already quotes
FSI on "coping with the speed of the turn-taking" and "coping with background noise". People
living in a German-speaking country also receive audio they have to understand. And this is a case where on-device
matters to the learner: someone else's voice message never leaves the phone.

**How it fits.**

- `SpeechTranscriber` is iOS 26 and later,[16] and the app's target is 26.2. On this Mac it lists
  de-DE, de-AT and de-CH. No German model is installed here, so I could not run a transcription.
- It can attach an audio time range and a confidence to each run of text,[18] and `SpeechAnalyzer`
  reads audio files.[17]
- Storage like a handout: a row plus the audio file, on the device only at first (as the résumé is).
- The reader is the existing one (`SelectableGermanText`, the word inspector, the read-along
  highlight).
- Diktat gets a sentence source whose audio is a slice of the clip instead of a spoken text.
  `DiktatScorer` stays as it is.

**The catch.** The transcript is a machine's, and a learner cannot proofread it. A wrong
transcript would mark a right answer wrong. So it starts as *ungeprüft*, in `ExampleTrust`'s
sense: the Diktat is self-checked, with the text shown beside what you wrote and never called
wrong. Whether high-confidence sentences can be scored is a question for the probe.

**Measure first.** Ten real clips of yours, some from Austrian speakers if you have them. You or
your teacher correct each transcript once. That gives the word error rate, and whether the
confidence value picks out the wrong words.

**Not this.** Recording a class: `docs/CLASS_NOTES.md` and the roadmap already rule it out (it
needs the teacher's consent). Android has no `SpeechTranscriber` and would need its own model, so later.

**Size.** Import and reader M. The Diktat source S–M.

---

## 3. Verstanden? A listener for reading aloud

**What the learner gets.** After a Diktat sentence is revealed: "Jetzt du." Read it aloud. The
app shows which words the recognizer caught, then plays your recording and the voice back to
back. No score and no number: a word was understood or it wasn't. The same step works on a story
sentence and on a phrase card.

**Why.** Listen, write, say, all on one sentence, with parts that already exist. The evidence is
real but modest. A meta-analysis of speech recognition for pronunciation (15 studies) found a
medium effect overall (g = 0.69). Explicit corrective feedback did well and indirect feedback such
as plain dictation less so. The effect was large for single sounds and small for rhythm and
melody. Short treatments were no better than practice without it, and practising alone gave a
small effect.[9] What I take from that:

- Show which word, not just a transcript.
- Small regular doses from Today, not a one-off.
- Promise nothing about melody.
- Expect a small gain, since this is solo practice.

**How it fits.** `SpeechRecognitionService` (already on-device where the phone supports it) gives
the text. `DiktatScorer` compares it with the sentence, with the roles swapped. The expected
sentence is never handed to the recognizer as a hint, or it would hear what it expects. Results
keep their own stats, like Zahlen-Diktat, and never touch the schedule or
`LearnerProfile.grammar`.

**The catch.** A recognizer is not a pronunciation judge. Its language model repairs what it
hears, so a wrong ending can come back right, and it is harder on accents than a person is. So it
is never used for grammar, a miss reads "nicht verstanden" and not "falsch", and the two
recordings side by side let you disagree with it.

**Measure first.** A probe screen under Settings ▸ Developer, about 15 minutes of your voice: 30
bank sentences read normally and 10 read with a planted slip. Two numbers come out: how often a
correctly read word is missed, and how often a planted slip is repaired.

**Size.** S–M. Android already has the `SpeechInput` side.

---

## 4. Lautpaare: ear training on sound contrasts

**What the learner gets.** A row in the Hören room. Hear one word, pick which of two it was,
next voice. Two minutes. Stats per contrast, like the confusion pairs in Zahlen-Diktat.

**The content is authored, not generated.** About 40 pairs from Goethe-list words, where the
contrast carries meaning or grammar:

- long and short vowels: Staat / Stadt, Miete / Mitte
- ü / u and ö / o: drucken / drücken, schon / schön
- umlaut plurals: Mutter / Mütter, Bruder / Brüder
- ch and sch: Kirche / Kirsche
- stress, inside a carrier sentence: *über*setzen / über*setzen*, which is the separable-verb
  topic by ear

**Why.** This has the strongest evidence of anything here. A meta-analysis of 79 studies of
high-variability phonetic training found medium-to-large effects on perception (g = 0.92 before
to after, g = 0.67 against a control group), with gains that lasted and partly carried over to
new items. The number of talkers is one of the variables that changes the effect.[10] The "high
variability" is the several voices, and the app has several. Two smaller studies, both on
English, used synthetic voices:

- 74 learners over 8 weeks: the AI-voice group gained at least as much as the human-voice
  group.[11]
- 30 learners: several TTS voices gave better rated pronunciation than one TTS voice.[12]

**How it fits.** No tutor, so it runs on every device. iOS has the installed German voices that
Diktat's voice modes already choose from. Android has four German Google voices, and
`docs/android-parity/voices.md` covers ten more. The session logic is a pure core file, like
`HoerenNumberGenerator`.

**The catch.** Nobody has checked that the system voices render each German contrast cleanly, or
read stress correctly. So a voice check comes first: every pair in every voice, heard once by a
native speaker (about 15 minutes for a teacher or tutor). Pairs or voices that fail are dropped.
A cheap first pass is to play each clip to the recognizer and see what it hears.

**Size.** S–M, plus the pair list and its review.

---

## 5. Nacherzählen: retell the story

**What the learner gets.** After a story, read or heard, the text hides and the story's pictures
stay, in order. Retell it in three to five German sentences: typed, by Pencil, or spoken. Then
your sentences are checked one by one, the key points are there to tick, and the text comes back
to compare.

**Why.** Worum geht's? asks for the gist in English. German output from a story is only the
single free-response answers. A retelling is production with the content already given, so the
effort goes into the language.

**How it fits.** All existing parts:

- the story pictures (their prompts are stored on `StoryImageRecord`)
- the key points and their Ja · Teilweise · Nein ticks from the gist flow
- `WritingCheckRunner` with its gates, as in Aufsatz
- `noteWrittenCorrections` for the hand-off to the coach
- spoken: the recognized text is shown to confirm or edit before the check, as handwriting is

**A second step, if your exam has it: Bild beschreiben.** In the Deutsch-Test für Zuwanderer,
Sprechen Teil 2 hands you a photo: "Was sehen Sie auf dem Foto? Was für eine Situation zeigt
dieses Bild?"[13] Then you talk about your own experience, the examiner asks more, and there is
no preparation time.[14] An exam-prep site says telc B1 and Goethe B1 have no picture task,[15]
so this is for the DTZ only. The build:

- about 30 pictures drawn once on the Mac and bundled
- authored German content points for each picture
- the usual phrases ("Auf dem Foto sehe ich …") as phrase cards
- follow-up questions from the tutor, which knows the picture through its content points and
  needs no vision model

If the tutor's own image input holds up (next section), the picture could instead be one of your
own photos, which gives you something real to talk about. That is a later step: the content
points are the safer build.

**The catch.** Pictures drawn on the phone can be muddled. A memory cue tolerates that and an
exam picture does not, hence bundled ones. The check judges language, not whether the retelling
is true, so the key points stay self-ticked (a tutor's second opinion on E4B is the open option
from the gist probe).

**Size.** Retell S–M. Bild beschreiben M plus the content.

---

## The tutors can already see and hear

Not an idea yet. A fact that changes what is cheap.

**What I found.** `training/PLAN.md` says the MLX conversion strips Gemma's vision and audio
parts. The published tutor files have them:

| In `gemma4-e2b-german-tutor-4bit` (3.55 GB) | Size |
|---|---|
| Language model | 2.60 GB |
| Audio encoder | 0.61 GB |
| Image encoder | 0.33 GB |

The E4B v4 file lists the same two encoders (I did not re-measure their size there). The app
loads the text model only, so in E2B's case 0.94 GB of the download is never used.

**Do they still work after the fine-tune and the 4-bit conversion?** One sample each, on the Mac,
through Python (mlx-vlm), with the E2B tutor exactly as shipped:

- **A photo** (a white rose), asked for two German sentences: "Das Bild zeigt eine Nahaufnahme
  einer geöffneten, cremefarbenen Rose. Die Blütenblätter sind in einem sanften, warmen Ton
  gehalten und bilden eine weiche, geschichtete Struktur."
- **A spoken sentence** (a system voice saying "Ich fahre morgen mit dem Zug nach Wien und besuche
  meine Schwester."), asked to write down what was said: word for word right.
- **A spoken sentence with two planted slips** ("Gestern habe ich mit mein Bruder ins Kino
  gegangen."), asked not to correct anything: it wrote "mit meinem Bruder" and kept "habe …
  gegangen". It repaired one of the two slips by itself.

**What that could mean.**

- Idea 5: the tutor can look at the learner's own photo, so Bild beschreiben would not need
  bundled pictures.
- Idea 2: a transcript without `SpeechTranscriber`, which is the missing piece on Android.
- Idea 3: the third sample is the warning. A model that hears "meinem" where you said "mein" is a
  kind listener and a poor judge. The same doubt applies to the system recognizer, and the probe
  in idea 3 is how to find out.
- Or the other way round: if the encoders stay unused, leaving them out would make the E2B
  download about 0.9 GB smaller, and E4B's presumably too.

**What I did not check.**

- Three samples are an anecdote. A clean synthetic voice is the easiest audio there is.
- The app's runtime. mlx-swift-lm (3.31.4 in the app's package checkout) has a Gemma 4 model under
  `MLXVLM`, but the app links the text loader, and I did not run the Swift path.
- Memory. The encoders add about 0.9 GB next to the text model. E4B on an 8 GB iPad has no room
  for that (`docs/MEMORY.md`).
- The Granite tutors have neither input (their files hold a text model only).

**Next step.** A Mac probe before anything else: 20 photos of everyday scenes and 20 real spoken
sentences (not a system voice), E2B and E4B, read by you for plain errors.

---

## Plumbing

**Translation framework for plain look-ups.** A tapped word outside a story's glossary is a tutor
call, after loading the tutor, and a handout is translated by the tutor paragraph by paragraph.
Apple's Translation framework (iOS 18 and later) downloads language models to the device and
translates strings in batches.[19] The gain is reading job ads, songs and handouts with look-ups
while no tutor is in memory, or while pictures are being drawn. Check first: 50 words in their
sentences from your job ads, comparing the tutor, Translation and the bundled Wiktionary. A
single word translated without its sentence loses its sense.

**Guided generation on the Apple Intelligence paths.** Typed output instead of parsing JSON
(`Services/AppleIntelligence-CardGeneration-TODO.md`).[23] Fewer failed generations. No new
feature.

## Looked at and left out

- **Ask your course material** (questions answered with a passage from your handouts, Private
  Mind's idea[1]). The appeal: the teacher's slide answers, not the model. In a small check,
  Apple's built-in German embedding put the right passage first for 5 of 16 questions, and so did
  plain word overlap. It would need its own multilingual embedding model (React Native ExecuTorch
  lists a 384-dimension one for 50+ languages[2]): a new download and a second model in memory.
  A spike some day, not a build.
- **Write a sentence of your own for each card.** `docs/WRITING_RECALL.md` already cites the
  study: three gap exercises beat one original sentence for retention.[25] Chat also brings due
  words back by itself (`dueReviewWords`).
- **Keeping similar words apart with embeddings.** The evidence is mixed: one careful study found
  no difference in test scores, only more mix-up errors for related words.[21] Apple has no German
  word embedding on this Mac anyway.
- **A pronunciation score per word.** The recognizer cannot back a number. "Understood or not" is
  what it can honestly say.
- **Model-written explanations for wrong answers.** The app answers with authored feedback
  (`KasusFeedback`, the lessons), and the repo's rule keeps models out of grammar content. I would
  keep it that way.
- **Point the camera at a thing, get the German word.** Words with no reason behind them. Class
  slides and job ads are better sources.
- **More chat modes.** Covered.

## Probes

All in `probes/` next to this file. The scorer's per-item JSON is on the Mac mini in
`~/ws/kartei-ai-audit/probes/results/` (about 100 KB per tutor and mode, not committed).

- **`scorer_probe.py`** (idea 1). Needs mlx-lm
  (`uv venv --python 3.12 venv && uv pip install --python venv/bin/python mlx-lm`) and the tutors
  in the Hugging Face cache. Run `venv/bin/python scorer_probe.py
  kessenma/gemma4-e2b-german-tutor-4bit e2b en`. Modes: `chat` is the sentence alone, `en` adds
  the English side, `bos` is raw text. The E4B weights were not on this Mac: I downloaded them
  (5.1 GB) for the run and removed them again.
- **`capabilities_probe.swift`**. What the system offers for German on this Mac: no word or
  sentence embedding, a contextual embedding with 512 dimensions, `NLTagger` with no lemma or
  word-class scheme, `SpeechTranscriber` for de-DE, de-AT and de-CH with no model installed.
- **`see_hear_probe.txt`**. The three image and audio samples above, with the commands
  (`uv pip install --python venv/bin/python mlx-vlm`).
- **`embed_probe.swift`**. Twelve rule passages and sixteen questions, all written by me. A sanity
  check, not a measurement. All twelve passages sit at 0.89–0.98 cosine to each other, which is
  probably why the search fails.

## Questions for you

Answer like `1 DTZ, 2 yes, …`. Where you say nothing, I assume nothing.

1. Which exam does your course end in: DTZ, telc, Goethe, ÖIF, none? It decides whether Bild
   beschreiben earns a place.
2. Do you get German voice messages, or have clips you would want to study? It decides where
   idea 2 ranks, and those would be the ten probe clips.
3. The scorer in card sessions: only when a tutor is already in memory, or an option that loads
   one?
4. Is there a native speaker for two 15-minute listening jobs (the Lautpaare voices, and the
   wrong choices on phrase gaps)?

## Sources

[1] https://github.com/software-mansion-labs/private-mind — Private Mind (Software Mansion Labs), README
[2] https://docs.swmansion.com/react-native-executorch/docs/fundamentals/supported-models — React Native ExecuTorch: supported models
[3] https://sayelle.app/offline-ai-language-learning — Sayelle: offline AI language learning
[4] https://deepmind.google/models/gemma/gemmaverse/betterspeak — Google DeepMind Gemmaverse: BetterSpeak (Gemma 4 E2B)
[5] https://dev.to/kondasviktor/googles-xr-language-teacher-is-this-killing-duolingo-4eb5 — dev.to: Google AI Edge Gallery, XR Language Teacher
[6] https://support.babbel.com/hc/en-gb/articles/25875402999826-AI-Conversation-Partner — Babbel Help Centre: Babbel Speak
[7] https://duoguides.com/duolingo-ai-features — DuoGuides: Duolingo AI features in 2026 (third-party guide)
[8] https://yourdailygerman.com/seedlang-language-app-review — Your Daily German: Seedlang review
[9] https://www.cambridge.org/core/journals/recall/article/effectiveness-of-automatic-speech-recognition-in-eslefl-pronunciation-a-metaanalysis/A915444CF252B61D14961D2FE733822D — Ngo, Chen & Lai (2023/24), ASR in ESL/EFL pronunciation: a meta-analysis, ReCALL 36(1)
[10] https://www.cambridge.org/core/journals/studies-in-second-language-acquisition/article/high-variability-phonetic-training-hvpt-a-metaanalysis-of-l2-perceptual-training-studies/6ABB8C1F32D88D53EA8D05A4565E76F6 — Uchihara, Karas & Thomson (2025), HVPT: a meta-analysis, SSLA 47(3)
[11] http://journal.kasell.or.kr/_common/do.php?a=full&b=&bidx=4329&aidx=50183 — Korean Journal of English Language and Linguistics: AI-generated speech in HVPT-informed training
[12] https://journals.lib.unb.ca/index.php/CJAL/article/download/35910/1882535798/1882557175 — Al-Shami & Cardoso, TTS as a tool for HVPT, Canadian Journal of Applied Linguistics
[13] https://www.goethe.de/de/m/spr/mig/deu/sp2.html — Goethe-Institut: Deutsch-Test für Zuwanderer, Aufgabe Sprechen 2
[14] https://learngerman.dw.com/de/teil-2-ein-bild-beschreiben-1/l-71571044/e-71572363 — Deutsche Welle: DTZ Sprechen, Teil 2: ein Bild beschreiben
[15] https://www.speakduo.com/de/muendliche-pruefung-b1/bildbeschreibung — SpeakDuo (exam-prep site): Bildbeschreibung B1
[16] https://developer.apple.com/documentation/speech/speechtranscriber — Apple: SpeechTranscriber
[17] https://developer.apple.com/documentation/speech/speechanalyzer — Apple: SpeechAnalyzer
[18] https://developer.apple.com/documentation/speech/speechtranscriber/resultattributeoption — Apple: SpeechTranscriber.ResultAttributeOption
[19] https://developer.apple.com/documentation/translation/translating-text-within-your-app — Apple: Translating text within your app
[20] https://aclanthology.org/2020.tacl-1.25 — Warstadt et al. (2020), BLiMP, TACL
[21] https://www.cambridge.org/core/services/aop-cambridge-core/content/view/S0272263118000219 — Nakata & Suzuki, Effects of massing and spacing on the learning of semantically related and unrelated words, SSLA
[22] https://ai.google.dev/gemma/docs/core/model_card_4 — Google: Gemma 4 model card
[23] https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation — Apple: Generating Swift data structures with guided generation
[24] https://apps.apple.com/us/app/learn-german-with-seedlang/id1521550965 — App Store: Learn German with Seedlang
[25] https://onlinelibrary.wiley.com/doi/abs/10.2307/40264523 — Folse (2006), The effect of type of written exercise on L2 vocabulary retention, TESOL Quarterly
