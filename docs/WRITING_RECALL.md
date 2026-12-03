# Schreiben · Written recall in the card player

A card can ask for its German written before it turns: from the English, or into its own example
sentence. Writing a word from memory is harder than recognising it, and that is the point
(retrieval beats copying for productive vocabulary: Candry, Decloedt & Eyckmans 2020; three gap
completions beat one: Folse 2006). The app already had copying (Schreibblatt, Schreib es),
recognition (the phrase gap face) and sentence dictation (Diktat); what was missing was a
written answer *inside* the player, so the normal rating row stays the one place the schedule
moves.

Built 2026-12-03 on branch `writing-recall` (Phase 1). Research and options:
`~/.hermes/cache/scratch/kartei-writing-exercises/REPORT.md`; the brief: "Die Kartei —
handwriting-first vocabulary exercises" (3 Dec 2026). **Device check open:** see
[Still needs Kyle's iPad](#still-needs-kyles-ipad-and-pencil).

## Decided with Kyle (2026-12-03)

1. **Where it lives:** a face inside the card player (Default, Anki, Leitner), like the phrase gap
   face, behind a setting that is **off by default**. The existing rating row is the one SRS
   write: the schedule moves once per card. A hinted answer, or Aufdecken with nothing written,
   is assisted and counts as Didn't know.
2. **Checking:** ink (Apple Pencil) is self-checked: the answer is shown beside the writing and the
   learner rates it. Typed or Scribbled text is checked by the app with the shared checker.
   Reading ink automatically waits for a 40-word probe on Kyle's iPad (Phase 2/4).
3. **Which sentences:** gap sentences come from trusted sources (Goethe A1/A2, Tatoeba Perfekt,
   verb + preposition, the teacher's document and class decks, job-ad sentences) **and** from
   AI-deck examples, which are shown labelled *ungeprüft* as a self-check, never called wrong.
   Story and chat examples are treated as ungeprüft too (my call: stories are AI-written, chat
   lines are the tutor's; the Phrasen deck mixes both).
4. **Diktat:** words from decks plus a second try after the reveal: Phase 2, planned below.
5. **AI sentence maker:** later, behind Settings ▸ Developer, output ungeprüft and never scored:
   Phase 5, planned below.

## Invariants

1. **The rating row is the only SRS write.** The face only turns the card (`isFlipped`) and
   pre-selects a rating (`CardDeckView.answerWrite`); the mode's own Next (or a rating tap with
   auto-advance) applies it through `SpacedRepetitionService` / `LeitnerService` exactly as for a
   flip card. `QuizResult`, Leitner's session count, pause/resume, deck mix and re-queueing are
   untouched. Nothing new is stored or synced.
2. **The learner always taps.** A pre-selected rating is a suggestion: it can be changed, and
   auto-advance never fires from a pre-selection.
3. **Assisted is Didn't know.** The first-letter hint, or Aufdecken with an empty field or a blank
   pad, pre-selects Didn't know (Anki *Again*, Leitner *Wrong*, quiz ✗).
4. **Ink is never read.** Nothing looks at the strokes except "is there any" (`strokeCount`).
   The pad is locked after Aufdecken so the writing stays as it was to compare.
5. **An ungeprüft sentence never says wrong.** It can say "right" (the card's own word); anything
   else reads "The card's word is X … rate it yourself", with no rating chosen.
6. **Nothing names the answer before Aufdecken**, on screen or to VoiceOver: the face's labels
   are built from the English, the word type and the blanked sentence only
   (`WriteAnswerFace.questionLabel`, tested over 800 Goethe words). The example row under the card,
   the conjugation table and the word-type pill wait for the reveal on this face.
7. **A phrase never gets an article** (`CardKind`, docs/PHRASES.md): it is compared whole, and a
   leading "der" in "der Meinung sein" is the phrase's own word.
8. **No new schema.** Trust comes from the deck's kind plus the bundled lists, the gap is
   computed when the session is dealt, alternatives are parsed from the German side. No
   `SavedCard` field, no codec, no golden change.
9. **Ä is not A, ß is not ss** (the Spiele and Diktat rule): an umlaut/ß slip is a miss.

## What the face asks (`WriteRecallPlanner`)

In order, per card, when the session is dealt (`prepareWritePrompts`, also on appear for resumed
sessions and when the switch changes):

1. **A phrase card** with a word worth hiding (`PhraseGapPlanner.gap`: the verb + preposition
   pair's preposition, the infinitive, a preposition, the key noun): the phrase with that word
   blanked, the English as the cue. The card's own words, so always scored. A phrase with no such
   word is written whole from the English.
2. **A past-tense card** whose example holds its participle once: the participle into the sentence.
3. **A one-word card** whose example holds the word once (`LueckenPlanner`): the word into the
   sentence, the English under it as the cue. Scored for trusted and teacher sentences; an
   ungeprüft one carries the label and is a self-check.
4. **Otherwise the English cue** with the word type ("Nomen, mit Artikel · noun, with der / die /
   das" for a noun that has one; "Verb · verb"; "Wortgruppe · phrase").

With the Schreiben face on, it wins over the phrase gap face (writing is the harder task the
learner opted into); the four-choice gap stays for everyone who has it off.

## The gap (`LueckenPlanner`, core)

- The target is the card's own word as printed: a noun without its article (and without sheet
  notation: "Tisch, -e", "(Pluralform)", a "no plural" dash), a verb's infinitive, a Perfekt
  participle.
- **Exactly once, as a whole word.** Letters, digits, hyphens and apostrophes on either side make
  it part of another word: "Haus" never hits "Hausaufgabe", "Rathaus" or "Haus-Tür".
- **Nowhere else either**, not even inside another word: "Ich arbeite bei der Arbeit" would hand
  over the answer, so it gets no gap. 0 or ≥ 2 sightings → nil → the English cue.
- **Case must match**, except the first letter of a sentence's first word ("Gehen ist gesund."
  for "gehen"); the checker then accepts either case for that letter.
- **A printed article stays printed**: only the word is blanked, so a gap never asks for one.
- Both texts are NFC'd first. `LueckenGap` keeps the UTF-16 location/length (the brief's
  `NSRange` contract) and gives the `String.Index` range of the same normalised sentence;
  `stringRange(utf16Location:utf16Length:in:)` refuses a span that cuts a character (a combining
  mark, a surrogate pair).
- Measured on the bundled lists: 422 of 713 Goethe examples get a gap; 398 Tatoeba Perfekt
  sentences get a participle gap (`WritingRecallTests` prints both).

## The checker (`WrittenAnswerCheck`, core)

- **Normalised the same way on both sides:** NFC, typographic quotes folded („“”«»‚‘’ → " '),
  non-breaking spaces and runs of whitespace collapsed, trimmed, sentence-final . ! ? , ; : …
  dropped. Case, umlauts and ß stay as written.
- **Verdicts**, one per answer; the word's own verdict is kept apart (`wordVerdict`) so
  "der Berechtigung" is *article wrong* with the word right:

  | Verdict | Example (card: die Berechtigung) | Pre-selects |
  |---|---|---|
  | right | die Berechtigung | Good / Correct / ✓ |
  | capital only | die berechtigung | nothing (your call) |
  | umlaut / ß | Strasse for Straße, Madchen/Maedchen | Didn't know |
  | ending | die Berechtigungen | Didn't know |
  | spelling | Bereitstelung (1 letter off in ≥ 6, 2 in ≥ 10 letters) | Didn't know |
  | article missing | Berechtigung | Didn't know |
  | article wrong | der / eine Berechtigung | Didn't know |
  | different word | die Erlaubnis | Didn't know, worded "not the card's word" |
  | unsure | the card has jdm. / etw. / brackets | nothing (your call) |
  | empty | (nothing) | Didn't know |

  Short words never get *spelling*: Tisch/Fisch, Haus/Maus are different words.
- **Alternatives** come from the card's German: "Bub / Junge", "Samstag; Sonnabend",
  "(sich) erinnern" (both with and without). A verb's principal parts ("binden / band / hat
  gebunden") and a noun with its plural (`CardKind.listedForms`) are one entry, not alternatives.
- The article is asked only on the English cue, only for a single noun with der / die / das.
  An article written into a gap is set aside, not counted.
- Reuses `DiktatScorer`'s folding (`foldKey`, `umlautKey`, now internal) and `isEndingOnly`.
- Named apart from `ClozeSession` / `ClozeCard` / `Activity.cloze`: that is "Fix your sentences".

## Which examples count (`ExampleTrust`, core)

| Level | Decks (`DeckKind`) | Plus |
|---|---|---|
| trusted | goethe, goetheSRS, verbPrepositionSRS | any card whose sentence is word for word the bundled Goethe example for its word, a Tatoeba past-tense sentence, or a verb + preposition example (`bundledSource`) |
| teacher | document, classNotes, job | |
| ungeprüft | generated (AI), story, conversation, phrase (Phrasen), paper, grammar, past tense outside Tatoeba ("incumbent" examples) | |

A deck mix reads each card's own deck. A session with no saved cards counts as generated (the
bundled match still lifts Goethe sentences to trusted).

## Writing

- **iPad:** the shared Pencil canvas (`PencilPadCanvas` on `PencilBoard`, the Schreibblatt's paper
  choice), a strip of five exercise-book lines fitted to the face, with Undo and Clear under it.
  The full dock (`pencilRail`) doesn't fit a pad this short. A segmented "Stift · Pencil /
  Tastatur · Keyboard" under the buttons (`cards.writeFaceInput`, default Pencil); the keyboard
  field takes Scribble too.
- **iPhone, Mac (and Android later):** a text field with autocorrect and capitalisation off and an
  ä ö ü ß Ä Ö Ü strip; Return is Aufdecken. While the field has the keyboard, the rating row and
  the arrows step aside (`writeFieldFocused`; nothing there to tap before Aufdecken), so the card
  sits above the keyboard. `ignoresSafeArea(.keyboard)` doesn't work here: the player's cover
  still shrinks and the card slides up under the status bar.
- **Tipp · Hint** shows the first letter ("B…"); **Aufdecken · Show** reveals.

## Settings

| Key | Default | Where |
|---|---|---|
| `cards.writeFace` (`CardStudyPrefs.writeFaceKey`) | off | deck start screen (`FlashcardPreviewOptionsView`, both layouts), the player's Aa menu, Settings ▸ Flashcards |
| `cards.writeFaceInput` | `pencil` | the face itself, iPad only |

`FlashcardPreviewOptionsView` is compiled by Android; its new `writeFace` binding defaults to nil,
so Android shows nothing until its player has the face.

## Files

| What | Where |
|---|---|
| Checker | `Services/Writing/WrittenAnswerCheck.swift` (core) |
| Gap planner | `Services/Writing/LueckenPlanner.swift` (core) |
| Example trust | `Services/Writing/ExampleTrust.swift` (core; `bundledSource` reads the Goethe, past-tense and verb + preposition lists) |
| What a card asks | `Services/Writing/WriteRecallPlan.swift` (core: `WriteRecallPrompt`, `WriteRecallCard`, `WriteRecallPlanner`) |
| The face | `Features/Cards/WriteAnswerFace.swift` |
| Player glue | `Features/Cards/CardDeck/CardDeckView+WriteFace.swift`; the face in `CardDeckView+CardContent.swift` |
| Settings | `Models/CardStudyPrefs.swift` (keys), `CardStudyPrefs+Device.swift` (`writeFacePencilAvailable`), `Features/Settings/CardSettingsView.swift`, `Features/Cards/FlashcardPreviewOptionsView.swift` |
| Debug | `Features/Cards/WriteFaceDebug.swift`, hooked in `App/ContentView.swift` |
| Tests | `DieKarteiCore/Tests/DieKarteiCoreTests/WrittenRecallCoreTests.swift` (checker, planner, trust, prompts); `german-ai-flashcardsTests/WritingRecallTests.swift` (bundled lists, labels, render) |

## Debug launch arguments (DEBUG only)

| Argument | Does |
|---|---|
| `-cards.debugOpen writeFace` | Seeds "[debug] Schreiben" (a document deck) and opens it in Anki on the English cue for *die Berechtigung*. Turns `cards.writeFace` on (it stays on). Refuses while sync runs. |
| `-cards.debugOpen writeGap` | The same deck on a scored gap: "Die _____ der Software erfolgt automatisch." |
| `-cards.debugOpen writeUnchecked` | "[debug] Schreiben KI" (an AI deck) on an ungeprüft gap. |
| `-cards.debugOpen writeRevealed` | The cue answered "der Berechtigung" and revealed: article wrong, Didn't know chosen. |
| `-cards.debugOpen writeGapRevealed` | The gap answered "Bereitstelung" and revealed: a letter off. |
| `-cards.debugOpen writeRight` | The cue answered right and revealed: Good chosen. |
| `-cards.debugOpen writeUncheckedRevealed` | The ungeprüft gap answered "Installation": "The card's word is …", nothing chosen. |
| `-cards.debugOpen writeTyping` | The cue half typed with the field focused: the face above the keyboard. |
| `-cards.writeFaceInput keyboard` | (any `@AppStorage` key works as a launch argument) the keyboard on an iPad for one launch. |

The revealed states type into the field even on an iPad set to the Pencil.

## Phases

**Phase 1 — written recall in the player (this branch).** The four core helpers, the face on
iOS and the Mac, the setting, the debug arguments. No AI, no schema. Works offline; Today's
"review due cards" gets it for free (it runs the same player).

**Phase 2 — listening and the sheet.**
- *Diktat ▸ Wörter*: a "Wörter aus einem Deck" source in `DiktatSetupView` (a `deck` case in
  `DiktatConfig`/`DiktatSentenceBank`, core); the card's German, article included, is both the audio
  and the transcript; scored by `DiktatScorer`; still never `applyDrillResult` (Hören invariant),
  misses to the coach and the Hören deck as today. `DiktatView`/`DiktatSetupView` are compiled by
  Android: keep them Android-safe.
- *Second try after the reveal*: an optional "Nochmal schreiben" field under the result, stored as
  a new optional `HoerenItem.corrected` (a blob field, no codec change), so the first attempt stays
  the score; bold the headword in the revealed sentence.
- *Schreibblatt ▸ Abruf*: a "Deutsch verdecken" knob in `SchreibblattSetupView` (off by default,
  frozen on the sheet like the other knobs): the Vorlage's German column prints blank (one
  renderer), the Spickzettel starts hidden, Aufdecken on the dock shows the current table's German;
  self-check per row, misses into Braucht Übung, so SRS moves only in the checkpoint's card
  practice.
- *The 40-word ink probe* (decision 2): a DEBUG screen on Kyle's iPad, ~40 card words incl.
  umlauts, ß and capitals, read by Vision (`WorksheetInkReader`'s path) and by iOS 27's
  `PKStrokeRecognizer` if German is in `supportedLanguages` (gate with `if #available(iOS 27, *)`;
  the target is 26.2). Hit rate per reader; this decides whether Phase 4's "Prüfen" ships.
- *Look–cover–write for a new card*: show the word first, Verdecken, then write (Schreib es's cover
  step). Not built in Phase 1: whether a first exposure should count as assisted is open (below).

**Phase 3 — content (offline pipeline + a person's read).**
- Run the screener designed in docs/VOCAB_EXAMPLES.md (copy `training/scripts/past_tense_review.py`)
  over Tatoeba for Goethe A2/B1, keeping up to three learner-length sentences per headword, gated
  by spaCy/LanguageTool and `scripts/check_content.py`, read per the doc's sampling plan; bundle as
  `Resources/vocab_contexts.json` (headword → sentences with Tatoeba ids); `ExampleTrust` treats them
  as trusted; credit Tatoeba in Settings ▸ Sources. A later review of the same card picks the next
  sentence (one context per card per session: the card is one SRS item).
- An IT pack from Kyle's workbook (the answer key's Wortgruppen, document decks) and his saved job
  ads, read by his teacher: Tatoeba barely has these words (Bereitstellung 0, Schnittstelle 2).

**Phase 4 — Pencil reading and dictogloss.**
- *Prüfen* for ink, only if the probe passed: read → confirm the reading → check (never "wrong" on
  an unconfirmed reading), the journal reader's confirm pattern.
- *Diktat with the Pencil*: a `PencilPad` instead of the field on iPad (`DiktatView+Platform`),
  *Lesen* → confirm → `DiktatScorer`.
- *Partial dictogloss*: two sentences of a Kasus story or a course handout, played twice, then the
  text with one reviewed phrase span blanked; replay counts as assisted; scored on the span only.
- *Collocations* on the nomen-verb lexicon (branch `nomen-verb`, `Resources/nomen_verb.json` once its
  Phase 0 is read): the face on a pair card asks for the verb ("eine Entscheidung ___" → treffen),
  accepting its `alternatives` and naming a `trap` verb as the English pull. One list, not a second.

**Phase 5 — optional AI sentence maker.** Behind Settings ▸ Developer (like `kasus.aiStories`), one
short sentence per card through the existing model lifecycle (docs/MEMORY.md, one heavy resident),
`LueckenPlanner` as the structural gate (exact form once), cached per card; output always labelled
ungeprüft, never scored, never synced as truth. Kept out of Release until it has been measured.

## Android

The four core files compile for Android (`scripts/check_android.sh`). Android's player
(`DieKarteiAndroid/Sources/DieKartei/CardPlayerView.swift`) has no Schreiben face yet: it is owed
(keyboard only; same `WriteRecallPlanner` and `WrittenAnswerCheck`, a text field with the umlaut
strip, the same pre-selection), then the start screen can pass `writeFace` there too.

## Still needs Kyle's iPad and Pencil

- The pad's feel: line height, the strip's size in the card on an 11" and a 13" iPad (and iPad mini),
  the wrist guard with a palm on the glass, Undo/Clear within reach.
- Scribble into the keyboard field: German letters, and whether autocorrect-off stops it "fixing"
  a misspelling.
- The face on a small iPhone with the keyboard up (iPhone 17 and iPad Air were checked on the
  simulator).
- A real session in Anki and Leitner: the pre-selected rating, Next, a missed card coming back.

## Open questions

1. Should a capital-only slip ("berechtigung") pre-select anything? Now it chooses nothing.
2. With the Schreiben face on, phrase cards are written (the gap word) instead of the four-choice
   gap. Keep, or let phrase cards stay four-choice?
3. Should a *spelling* slip (one letter off in a long word) pre-select Didn't know, as now, or
   nothing?
4. Look–cover–write for new cards (Phase 2): does a word shown first and then written from memory
   count as assisted (Didn't know) or as a normal answer?
5. Should "Schreib es" (write it after a miss) still open after a written answer the learner then
   rates Didn't know? Now it opens only when he taps Didn't know himself on an ink or unsure answer
   (a pre-selected Didn't know doesn't open it).
6. The Pencil pad is five lines tall: enough for a word with its article, or should it grow for
   phrases?
7. What's New: version 1.7 isn't on the App Store yet and is at 3983 of 4000 characters with this
   bullet. Anything else that lands before 1.7 ships needs a trim.
