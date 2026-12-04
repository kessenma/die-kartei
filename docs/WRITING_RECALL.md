# Schreiben · Written recall in the card player

A card can ask for its German written before it turns: from the English, or into its own example
sentence. Writing a word from memory is harder than recognising it, and that is the point
(retrieval beats copying for productive vocabulary: Candry, Decloedt & Eyckmans 2020; three gap
completions beat one: Folse 2006). The app already had copying (Schreibblatt, Schreib es),
recognition (the phrase gap face) and sentence dictation (Diktat); what was missing was a
written answer *inside* the player, so the normal rating row stays the one place the schedule
moves.

Built 2026-12-03 on branch `writing-recall` (Phase 1, then Phase 2: Diktat ▸ Wörter, the second
try, Schreibblatt ▸ Abruf, the ink probe, look–cover–write). Research and options:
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
4. **Diktat:** words from decks plus a second try after the reveal: built in Phase 2 (below,
   and docs/HOEREN.md).
5. **AI sentence maker:** later, behind Settings ▸ Developer, output ungeprüft and never scored:
   Phase 5, planned below.

## Decided with Kyle (2026-12-04, after TestFlight 1.7 (10) on his iPad)

Built on branch `writing-cards` (batch A, the card face).

1. **Options where the deck starts.** With Schreiben on, the start screen
   (`FlashcardPreviewOptionsView`, both layouts) shows a collapsible "Schreiben options"
   (`WriteFaceOptionsSection`, open/closed remembered): Neue Wörter erst zeigen, the small-slip
   rule, which cards, and (iPad) Zeigen, was der Stift gelesen hat, plus "Schreibfeld
   zurücksetzen" once the pad was moved. Settings ▸ Flashcards shows the same, on the same keys.
   Android passes no section (its face has none of these yet; the core rules are shared).
2. **A lowercase noun is right (Q1).** "die berechtigung" pre-selects Good / ✓ like a right
   answer; the line reads "Richtig · Right" with "Nomen schreibt man groß · Nouns start with a
   capital letter." (another capital slip: "Mind the capital letters: gehen.").
   `WrittenVerdict.capitalOnly.suggestion` is `.knew`, `WriteFaceRules.capitalNote`.
3. **A small slip (Q3)** (`.spelling`: a letter or two off in a long word) follows the learner's
   rule (`WriteSlipRule`, `cards.writeFaceSlip`): **Mild · Hard** by default (Anki pre-selects
   Hard; Leitner and the quiz have no Hard, so nothing is chosen), Streng · Didn't know (as before),
   or Nichts vorwählen. Umlauts/ß, endings and articles are not small slips (invariant 9). My call:
   Mild means nothing chosen in the two-button modes, since Leitner's Right would move the card up
   a box for a misspelling.
4. **The letters are marked (Q3).** Under a close typed answer (capital, umlaut/ß, ending,
   spelling, or only the article wrong) "You wrote: …" marks wrong letters red, bold and
   underlined, extra ones red and struck through, missing ones green with a dotted underline, and
   names them in words under it ("n, not m · missing l"), so colour is never the only sign; the
   article is its own run. `WrittenAnswerDiff` (core): an edit-distance alignment merged into runs,
   tested for long words and phrases. Not shown for another word (too noisy) or an ungeprüft
   sentence (invariant 5).
5. **What the Pencil read, for testing (Q16's probe, on the face).** After Aufdecken on ink, with
   "Zeigen, was der Stift gelesen hat" on (default on for now): "Gelesen · Read: „…“ (PencilKit)"
   from `PKStrokeRecognizer` on iOS 27 (German, always tried, 10 s), else Vision with language
   correction off (`WorksheetInkReader.recognize`), labelled "(Vision)". A spinner while it reads,
   off the main actor (`WriteInkReader`). Display only: it never grades or pre-selects; ink stays
   self-checked (invariant 4).
6. **No Schreib es after a written card (Q5).** With the face on, a card the face asked never opens
   Schreib es (`askToWrite` and full screen's ✗ check `writePrompts`). Instead, after Aufdecken on a
   miss (a typed answer that wasn't right or capital-only, a hint or nothing written, or any ink
   answer, since ink is self-checked) the face offers **Nochmal schreiben · Write it again**: the
   field or pad clears and the answer stays in view; a typed second try is checked ("Nochmal:
   richtig", or its letters marked) but never scored, and the rating stays as it was. On a phone the
   card shrinks to the English and the answer while rewriting, so the keyboard fits. Schreib es for
   flip cards is unchanged.
7. **-in/-innen and other plurals are an ending (Q10; "Q8" in Kyle's feedback list).**
   `WrittenAnswerCheck.isPluralForm`: Entwicklerin/Entwicklerinnen (both ways), -nis/-nisse,
   -um/-us/-on to -en or -a (Museen, Praktika, Viren), -a to -en (Themen, Firmen), and a noun's umlaut
   plural written for the singular (Mütter, Gärten, Hände). An umlaut dropped (Madchen) stays an
   umlaut slip, and Entwickler for Entwicklerin isn't an ending (another person).
8. **A bigger pad that stays where it's put (Q6).** The pad is 300 points tall by default (was about
   160), up to 680 wide, centred under the card, with lines about 39 points apart. Its grip (top left)
   moves it, its corner handle (bottom right) resizes it, only those: a drag never starts on the
   paper. While resizing a dashed outline shows the new size; the paper follows on release (the ink
   keeps its place). The place is kept for every deck as fractions of the room under the card
   (`WritePadFrame`, `cards.writeFacePadFrame`), so it follows a rotation; Zurücksetzen (the arrow on
   the grip bar, or in the options) puts it back. Clamping is pure and tested.
9. **Which cards.** "Welche Karten · Which cards": Alle, Phrasen (phrase cards only), Neue Wörter
   (never reviewed: the ones look–cover–write shows first). Applied when Start deals the session
   (classic order or the due cards), with the face on only; the screen says how many it asks, and a
   filter that leaves nothing says so plainly ("This deck has no phrase cards. Choose All to
   start.") and Start waits. Try Again replays the filtered cards; a paused classic session resumes
   over them. `WriteCardFilter` (core).

## Liste · Schreiben as a list (iPad, approved by Kyle 2026-12-04)

Built on branch `writing-cards` from the design's flow A (`~/.hermes/cache/scratch/kartei-design/
DESIGN.md`, frames A-1…A-4). "Ansicht · Layout: Eine Karte · One card | Liste · List"
(`WriteFaceLayout`, `cards.writeFaceLayout`, default one card) in the start screen's Schreiben
options and Settings ▸ Flashcards, **iPad only**: the iPhone, the Mac and Android keep the one-card
face (the picker doesn't show there).

**The flow.** The round opens as one scrolling list, one row per card: the cue on the left (English
+ word type, or the gap sentence with its tag: Geprüft / Aus dem Kurs / ungeprüft), a ruled writing
strip (three bands, 124 points; four bands, 164, for phrase cards and gap sentences), and at the
row's end Tipp and the eye. The eye turns blue once the row has ink. Tapping it shows the German
**in the band under the ink, left-aligned with the ink's first letter** (under the strip when the
ink fills the last band, or for typed rows), Listen takes the eye's place, and the mode's own chips
sit across the row: Anki Didn't know / Hard / Good / Easy with intervals, Leitner Wrong → Box 1 /
Correct → Box n, Default ✗ Didn't know / ✓ Knew it. A chip tapped is a choice; once it counts the
row folds to one line (cue, the ink shrunk to fit, the German, the chip). There is no Next. A card
rated Didn't know (Anki) or Wrong (Leitner) comes back at the end under "Kommt wieder · Again"
(the one-card player's rule: at most twice, only with "Repeat missed cards" on; Default has no
returns, as before). Once every row is shown and rated, "Runde abschließen · Finish the round"
counts the last choices; if a missed card came back the list scrolls to it, else the round's
summary appears at the end of the list ("Runde fertig · Round done", cards / gewusst / nicht
gewusst, an Anki next-review line, Fertig, Noch eine Runde, Nur die verpassten). Taps per card: 2
(eye, chip), plus one Finish per round.

**How SRS stays one rating per card (row).** `WriteListRound` (pure, app-only, tested):
- A chip **counts on move-on**: when the learner works in another row (a pen stroke, typing, the
  hint or the eye there), at Finish, at a pause, or when the player is closed. Until then it can be
  changed; afterwards it can't.
- **The learner always taps.** A reveal's suggestion (empty or hinted → Didn't know; a typed
  answer → the checker's rating, Anki's Hard for a mild slip) is shown on the chip ("Vorgewählt ·
  Suggested") but never counts. Rows shown and not rated are listed at the end ("2 Zeilen nicht
  bewertet · 2 not rated yet", with their chips) and Finish waits for them.
- Each commit goes through the same calls as the one-card Next: `applyAnkiRating` /
  `applyLeitnerResult` (taken out of `ankiAdvance` / `leitnerAdvance`, so both paths share them)
  and `cardResults` for Default, then the mode's own finish (`finishAnkiSession`,
  `finishLeitnerSession`, `finishQuiz`) records the session. `sessionLapses` / `requeueCounts` use
  `AnkiSessionRules.requeue` with the return put at the end of the list.
- **Pause/resume can't double-apply.** After every commit the player's queue is rewritten applied
  rows first (`savedOrder`; `ankiDueIndices`/`ankiDuePosition`, or `cardOrder`/`cardPosition`), so
  the saved progress resumes at the first row not applied. A row shown but not rated before a pause
  is asked again from the start after a resume (its ink isn't kept).
- Nothing names a row's answer before its eye is tapped (invariant 6): an unrevealed row's cue is
  one VoiceOver element read as `WriteFaceRules.questionLabel`, and a row's German is only built
  once it is revealed.

**Writing.** One `PencilSurface` per row (`WriteListRowCanvas`, the pad's paper at 1.4×, scrolling
and pinch off so a finger drag scrolls the list with the wrist guard on) rather than one surface
for the whole list: rows change height when they open and fold, and a canvas per row keeps each
row's ink in its row without moving strokes. Each row has its own `PencilBoard` (undo arrow in the
strip's corner, a two-finger tap undoes; locked after the eye). Ink is kept per row while rows scroll
out of the lazy stack (`WriteListInk`). With the keyboard chosen (`cards.writeFaceInput`), each row
is a text field; Return is the eye; the checker's verdict, the marked letters and the suggestion
show in the opened row as on the face. With "Zeigen, was der Stift gelesen hat" on, the opened
row shows the "Gelesen · Read" line (display only, invariant 4).

**Decisions I made (Kyle wasn't asked).**
1. A canvas per row instead of one surface for the list (above). "Row hit-testing" is then the
   row's own canvas; the geometry helper (`WriteListLayout`) places the German by the ruled band
   holding the ink's middle.
2. A suggestion (a typed verdict too) never counts on move-on: only a tapped chip does. Kyle's "the
   learner always taps" read strictly; on the one-card face Next is that tap.
3. "Runde abschließen" is an explicit button at the end: the last row has no next row to move on to,
   and counting it on a timer would be silent.
4. The layout is read when a session starts (or resumes, or Try Again): changing it mid-session
   waits for the next one, and the Aa menu doesn't offer it. Switching Schreiben off in the Aa menu
   mid-list counts the tapped choices and goes on with the one-card player at the first row not
   rated.
5. The list runs only in sessions that rate (a saved deck in Default, Anki, Leitner); a loose set of
   cards with no ratings keeps the one card. Look–cover–write is **later**: in the list a new card
   is asked like any other (no word shown first; the caption under the picker says so). Nochmal
   schreiben isn't offered in rows (the one-card face keeps it). No dock: the pen and wrist guard
   are the learner's stored ones; undo is the row's arrow or a two-finger tap.
6. The full-screen button is hidden while the list runs. The header counts cards rated at least
   once ("3 von 10 bewertet"), so a card that came back counts as rated.

Checked on the simulator (iPad Air 11" M4, iOS 27.2) with the debug opens below, in Anki, Leitner
and Default, Pencil and keyboard; the iPhone 17 keeps the one-card face with the same launch.
Shots: `~/.hermes/cache/scratch/kartei-writing/shots/list-*.png`. The Pencil itself (writing,
scrolling over the strips, the eye with the Pencil) still needs Kyle's iPad.

## Invariants

1. **The rating row is the only SRS write.** The face only turns the card (`isFlipped`) and
   pre-selects a rating (`CardDeckView.answerWrite`); the mode's own Next (or a rating tap with
   auto-advance) applies it through `SpacedRepetitionService` / `LeitnerService` exactly as for a
   flip card. `QuizResult`, Leitner's session count, pause/resume, deck mix and re-queueing are
   untouched. Nothing new is stored or synced.
2. **The learner always taps.** A pre-selected rating is a suggestion: it can be changed, and
   auto-advance never fires from a pre-selection.
3. **Assisted is Didn't know.** The first-letter hint, or Aufdecken with an empty field or a blank
   pad, pre-selects Didn't know (Anki *Again*, Leitner *Wrong*, quiz ✗). So does an answer written
   after look–cover–write showed the word (`WriteFaceRules.afterLook`; the checker's verdict is
   still shown, "Richtig" stays right, only the rating is the first look's).
4. **Ink is never graded.** Nothing decides from the strokes except "is there any"
   (`strokeCount`). Since 2026-12-04 the face may *show* what the device read ("Gelesen · Read",
   behind its option, after Aufdecken): display only, never a verdict or a rating. The pad is
   locked after Aufdecken so the writing stays as it was to compare (until Nochmal schreiben).
5. **An ungeprüft sentence never says wrong.** It can say "right" (the card's own word); anything
   else reads "The card's word is X … rate it yourself", with no rating chosen.
6. **Nothing names the answer before Aufdecken**, on screen or to VoiceOver/TalkBack: the face's
   labels are built from the English, the word type and the blanked sentence only
   (`WriteFaceRules.questionLabel`, tested over 800 Goethe words). The example row under the card,
   the conjugation table, the word-type pill and the validation badge ("Should be die", which also
   opens the correction sheet with the word) wait for the reveal on this face
   (`WriteFaceRules.answerMayShow`).
   **Every view of the card asks too.** The player's full screen shows the same face for a card
   it asks, never the flip card; a swipe up, the picture viewer's Answer button and a tap can't
   turn such a card (`WriteFaceRules.canTurnByHand`), and the picture viewer closes on it (its
   caption is the German). An answer revealed in one view shows revealed in the other
   (`WriteFaceAnswer`, kept per card and per return of the card), so the rating chosen there
   isn't asked twice. With the face on every card gets a question, so nothing falls back to the
   flip card (`WriteRecallSessionTests`).
7. **A phrase never gets an article** (`CardKind`, docs/PHRASES.md): it is compared whole, and a
   leading "der" in "der Meinung sein" is the phrase's own word.
8. **No new schema.** Trust comes from the deck's kind plus the bundled lists, the gap is
   computed when the session is dealt, alternatives are parsed from the German side. No
   `SavedCard` field, no codec, no golden change.
9. **Ä is not A, ß is not ss** (the Spiele and Diktat rule): an umlaut/ß slip is a miss.
10. **Only the card player moves the schedule** (Phase 2). Diktat ▸ Wörter reads a deck's SRS fields
    to pick due and weak cards and never writes them (nor `applyDrillResult`); Schreibblatt ▸ Abruf
    keeps its ✓/✗ on the sheet and feeds Braucht Übung only; the cards move when practised at the
    checkpoint, through the player's rating row.
11. **The second try is never the score.** `HoerenItem.corrected` sits beside the first attempt;
    stats, coach slips and the day's count read the first.
12. **Nothing grades ink yet.** The ink probe (Settings ▸ Developer, DEBUG and TestFlight only)
    measures the readers; the face's "Gelesen" line only shows a reading (invariant 4).
13. **Nochmal schreiben is never scored** (2026-12-04): the second writing on the face changes no
    rating, and with the face on Schreib es doesn't open for a card the face asked.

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
  | capital only | die berechtigung | Good / Correct / ✓, with "Nomen schreibt man groß" (2026-12-04) |
  | umlaut / ß | Strasse for Straße, Madchen/Maedchen | Didn't know |
  | ending | die Berechtigungen; Entwicklerinnen, Museen, Mütter (`isPluralForm`) | Didn't know |
  | spelling | Bereitstelung (1 letter off in ≥ 6, 2 in ≥ 10 letters) | the slip rule: Mild = Anki Hard, nothing in Leitner/quiz (default); Streng = Didn't know; Nichts vorwählen |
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
- Reuses `DiktatScorer`'s folding (`foldKey`, `umlautKey`, now internal) and `isEndingOnly`;
  the longer plural endings are the checker's own (`isPluralForm`), so Diktat is unchanged.
- **The marked letters** (`WrittenAnswerDiff`, core): `letters(typed:expected:)` aligns by edit
  distance (case and umlauts count) and merges runs of same / wrong / missing / extra;
  `forResult` gives the reveal's runs (article as its own run) or nil for right, another word,
  unsure or empty; `summary` names them ("n, not m · missing l", at most four, then "and more").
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
  choice): exercise-book paper drawn at 1.4× (lines about 39 points apart), 300 points tall and up
  to 680 wide by default, under a grip bar (move grip, Undo, Clear, Zurücksetzen once moved) with a
  resize handle in its corner (`WritePadFrame`, decision 8 of 2026-12-04). The face takes the
  player's free room (`layoutPriority`) and the pad sits in the part under the card. The full dock
  (`pencilRail`) isn't used here. A segmented "Stift · Pencil /
  Tastatur · Keyboard" under the buttons (`cards.writeFaceInput`, default Pencil); the keyboard
  field takes Scribble too.
- **iPhone, Mac and Android:** a text field with autocorrect and capitalisation off and an
  ä ö ü ß Ä Ö Ü strip; Return is Aufdecken. While the field has the keyboard, the rating row and
  the arrows step aside (`writeFieldFocused`; nothing there to tap before Aufdecken), so the card
  sits above the keyboard. `ignoresSafeArea(.keyboard)` doesn't work here: the player's cover
  still shrinks and the card slides up under the status bar.
- **Tipp · Hint** shows the first letter ("B…"); **Aufdecken · Show** reveals.

## Settings

| Key | Default | Where |
|---|---|---|
| `cards.writeFace` (`CardStudyPrefs.writeFaceKey`) | off | deck start screen (`FlashcardPreviewOptionsView`, both layouts), the player's Aa menu, Settings ▸ Flashcards; the same three on Android (one key, so a future prefs sync lines up) |
| `cards.writeFaceInput` | `pencil` | the face itself, iPad only |
| `cards.writeFaceLookFirst` (`CardStudyPrefs.writeFaceLookFirstKey`) | off | the start screen's Schreiben options, Settings ▸ Flashcards (both under the Schreiben switch when it is on; iOS, Mac) |
| `cards.writeFaceSlip` (`WriteSlipRule.key`) | `mild` | Schreiben options, Settings ▸ Flashcards. Read by the shared `revealTyped` on Android too (no switch there; default mild) |
| `cards.writeFaceCards` (`WriteCardFilter.key`) | `all` | Schreiben options, Settings ▸ Flashcards (iOS, Mac) |
| `cards.writeFaceShowReading` | on (for testing) | Schreiben options, Settings ▸ Flashcards; iPad only |
| `cards.writeFacePadFrame` (`WritePadFrame.key`) | empty = default place | the pad's grip and corner handle; Zurücksetzen on the pad, in the options and in Settings; iPad only |
| `cards.writeFaceOptionsOpen` | closed | the options section's own open/closed |
| `cards.writeFaceLayout` (`WriteFaceLayout.key`) | `oneCard` | Schreiben options and Settings ▸ Flashcards ("Ansicht · Layout"), iPad only; `list` runs the list (read when a session starts) |

`FlashcardPreviewOptionsView` is compiled by Android; both apps pass the `writeFace` binding.

## Files

| What | Where |
|---|---|
| Checker | `Services/Writing/WrittenAnswerCheck.swift` (core) |
| Face rules and words | `Services/Writing/WriteFaceRules.swift` (core: what Aufdecken pre-selects, cue line, screen-reader question, verdict line, `answerMayShow` / `canTurnByHand`) |
| Gap planner | `Services/Writing/LueckenPlanner.swift` (core) |
| Example trust | `Services/Writing/ExampleTrust.swift` (core; `bundledSource` reads the Goethe, past-tense and verb + preposition lists) |
| What a card asks | `Services/Writing/WriteRecallPlan.swift` (core: `WriteRecallPrompt`, `WriteRecallCard`, `WriteRecallPlanner`, `prompts(for:)` = a whole session, both apps) |
| The face | `Features/Cards/WriteAnswerFace.swift` (iOS, Mac); `DieKarteiAndroid/Sources/DieKartei/WriteAnswerFace.swift` (Android, keyboard only) |
| Player glue | `Features/Cards/CardDeck/CardDeckView+WriteFace.swift`; the face in `CardDeckView+CardContent.swift`; full screen in `Features/Cards/FullscreenCardView.swift` (`writeFaceLayout`); Android `CardPlayerView.swift` (`prepareWritePrompts`, `answerWrite`) and `DeckLibrary.deckKind(of:)` |
| Settings | `Models/CardStudyPrefs.swift` (keys), `CardStudyPrefs+Device.swift` (`writeFacePencilAvailable`), `Features/Settings/CardSettingsView.swift`, `Features/Cards/FlashcardPreviewOptionsView.swift` |
| Debug | `Features/Cards/WriteFaceDebug.swift`, hooked in `App/ContentView.swift` |
| Tests | `DieKarteiCore/Tests/DieKarteiCoreTests/WrittenRecallCoreTests.swift` (checker, planner, trust, prompts, `WriteFaceRulesTests`); `german-ai-flashcardsTests/WritingRecallTests.swift` (bundled lists, labels, a whole session asked, render) |
| Phase 2: Diktat | `Services/Hoeren/DiktatWordSource.swift` (core: `DiktatWordSource`, `DiktatHighlight`), `DiktatScorer.score(firstWordCaseFree:strictSpelling:)`, `HoerenItem.corrected` / `secondInk`, `DiktatSentence.target`; `Features/Hoeren/Diktat/DiktatSetupView(+Platform).swift`, `DiktatView.swift` and `DiktatOptionsSections.swift` (shared with Android), `DiktatView+Pencil.swift` (iPad writing panel), Android `SharedViews/DiktatSetupView+Platform.swift`; tests core `DiktatWordsTests`, `DiktatTypoTests`, iOS `DiktatUndoTests`. Kyle's 1.7 (10) feedback (typos, own undo per pad, the second try's card, ink that stays, the input toggle, the movable panel, music, voices, the finish screen): docs/HOEREN.md ▸ Diktat |
| Phase 2: Abruf | Redone after Kyle's 1.7 (10) feedback as the Lösung table: `SchreibblattLayout.hideGerman` + `recallSeed` (`Paper.recall`, `Row.solutionCell`/`marksCell`/`word`), `Services/SchreibblattRecall.swift` (core: pass orders, marks with uncovered tables/rows and peeks, the status line, the checkpoint summary, miss stats), `SchreibblattPrint.drawRecall*` (the columns, Lösung behind the fold, tick boxes; iPad, iOS/Mac PDF and Android PDF), `SchreibblattPractice.Reason.recallMisses`, `SchreibblattSheet.hideGerman`/`recallSeed`/`recallMarksData` (+ Android's record), `Features/Schreibblatt/SchreibblattRecallTable.swift` (iPad overlay), `PencilBoard.viewport`, `SchreibblattCheckpointSheet` (shared: pass grid, Braucht Übung, "nur diese N"), `SchreibblattSheetDetails` (shared); older sheets: `SchreibblattRecallDock.swift` and the crib sheet's recall mode; tests core `SchreibblattRecallTests`, `SchreibblattLayoutTests` (Abruf section), `SchreibblattPDFTests.anAbrufSheetPrintsTheLoesungBehindTheFold` |
| Phase 2: look–cover–write | `WriteFaceRules.looksFirst` / `afterLook`, `WriteFaceOutcome.shownFirst` (core), `CardStudyPrefs.writeFaceLookFirstKey`, the look step in `WriteAnswerFace`, `WriteCoverWord` / `WriteCoverButton` (in `WriteItSheet.swift`), `CardDeckView+WriteFace.currentWriteLooksFirst`, `FullscreenCardView.writeLooksFirst`, `CardSettingsView`; tests core `WriteLookFirstTests` |
| Feedback 2026-12-04 (core) | `Services/Writing/WriteFaceOptions.swift` (`WriteSlipRule`, `WriteCardFilter`, `PadRect`, `WritePadFrame`), `Services/Writing/WrittenAnswerDiff.swift`, `WrittenAnswerCheck.isPluralForm`, `WriteFaceRules.preselect` / `offersRewrite` / `rewriteIsRight` / `capitalNote` / `slipDetail`, `WriteFaceOutcome.hard`; tests core `WriteFaceFeedbackTests`, app `WriteFaceFeedbackAppTests` |
| Feedback 2026-12-04 (app) | `Features/Cards/WriteFaceOptionsSection.swift` (start screen), `FlashcardPreviewOptionsView.writeOptions`, `Features/Cards/WriteInkReader.swift` (`WriteInkReading`), the pad, diff, reading and Nochmal schreiben in `WriteAnswerFace`, the filter in `CardDeckView+WriteFace` (`applyWriteCardFilter`, `writeFilteredCount`) with `playOrder` / `resetQuiz` / resume, `answerWrite` (Hard), `askToWrite` and full screen's ✗ (no Schreib es), `CardSettingsView` |
| Liste (iPad) | `Services/Writing/WriteListRound.swift` (app-only, pure: `WriteFaceLayout`, `WriteListRound`, `WriteListChip`, `WriteListLayout`), `Features/Cards/WriteListView.swift` (rows, `WriteListInk`, `WriteListRowCanvas`, footer, debug script), `Features/Cards/CardDeck/CardDeckView+WriteList.swift` (arm, commits, queue mirror, finish, summary), `applyAnkiRating` / `applyLeitnerResult` in `CardDeckView+Anki/+Leitner`, the picker in `WriteFaceOptionsSection` and `CardSettingsView`; tests `german-ai-flashcardsTests/WriteListTests.swift` (`WriteListRoundTests`, `WriteListLayoutTests`, `WriteFaceLayoutTests`) |
| Phase 2: ink probe | `Services/Writing/InkProbe.swift` (words, decoys, hits, runs, report), `Features/Settings/InkProbeView.swift` (screen, `InkProbeReader`, share anchor), `WorksheetInkReader.recognize(_:languageCorrection:)`, the row in `DeveloperSettingsView`, `PencilBoard.currentDrawing`; tests `InkProbeTests` |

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
| `-cards.debugOpen writeFullscreen` | The cue, then the player's full-screen button (after 1.5 s): full screen shows the face, not the flip card. |
| `-cards.debugOpen writeFullscreenRevealed` | The same, then "der Berechtigung" typed and revealed inside full screen (closing it shows the same verdict in the player, Didn't know chosen). |
| `-cards.writeFaceInput keyboard` | (any `@AppStorage` key works as a launch argument) the keyboard on an iPad for one launch. |
| `-cards.debugOpen writeOptions` | The seeded deck's start screen (not started) with Schreiben options open. Add `-cards.debugSetupScroll bottom` to open it scrolled to the end. |
| `-cards.debugOpen writeOptionsEmpty` | The AI deck's start screen, options open, Phrasen chosen (stays chosen until the next debug open): "This deck has no phrase cards", Start disabled. |
| `-cards.debugOpen writeLowercase` | The cue answered "die berechtigung": Richtig with the capital reminder, the b marked, Good chosen. |
| `-cards.debugOpen writeSpelling` | The cue answered "die Berechtigumg": the m marked ("n, not m"), Hard chosen (mild rule). |
| `-cards.debugOpen writeRetry` | "der Berechtigung" revealed, then Nochmal schreiben with "die Berechtigung" typed and checked. |
| `-cards.debugOpen writeInk` | iPad on the Pencil: "die Berechtigung" drawn as glyph-outline strokes, revealed after 2 s: the Gelesen line (on the simulator PencilKit reads outlines as noise, e.g. „@gergene“). |
| `-cards.debugOpen writeList` | iPad: "[debug] Schreiben Liste" (10 cards: nouns, a verb, two phrases, a gap sentence) in Anki as the list (sets `cards.writeFaceLayout` to `list`; every other debug open sets it back to one card). |
| `-cards.debugOpen writeListWriting` | After 2 s: three rows written (glyph-outline ink), shown and rated (Good, Didn't know, Good), the fourth written: the three fold as the pen starts in the fourth. |
| `-cards.debugOpen writeListRevealed` | The same with the fourth row shown: the German under the ink, the Gelesen line, the four chips. |
| `-cards.debugOpen writeListEnd` | Every row rated (two Didn't know), Runde abschließen, the two returns written and rated, Finish again: the summary at the end. |
| `-cards.debugOpen writeListUnrated` | Every row shown, two without a rating (one an empty reveal, Didn't know suggested): "2 Zeilen nicht bewertet" at the end, no Finish. |
| `-cards.debugStyle leitner\|default` | Any `-cards.debugOpen write…` screen in Leitner or Default instead of Anki. |
| `-cards.writeFacePadFrame 0.35,0.1,0.6,0.85` | The pad moved and resized (x, y, width, height as fractions of the room under the card). |
| `-cards.writeFaceCards phrases\|newWords`, `-cards.writeFaceSlip strict\|mild\|none` | The card filter and the slip rule for one launch. |
| `-hoeren.debugOpen diktatWords\|diktatWordsPlay\|diktatRevealed\|diktatSecond` | Phase 2 Diktat: the setup with a seeded deck chosen, a word answered and revealed, a sentence revealed (bold headword, second-try card), the second try compared (docs/HOEREN.md). Kyle's feedback round adds `diktatTypo`, `diktatPlay`, `diktatInk`, `diktatOptions`, `diktatFinish`; the iPad table adds `diktatTable`, `diktatTableAuto`, `diktatTableRevealed`, `diktatTableFinish` (docs/HOEREN.md ▸ Debug). |
| `-schreibblatt.debugSeed 1 -schreibblatt.debugAbruf 1 -schreibblatt.debugOpen blatt` | An Abruf sheet (Lösung table, 3 passes, pass 1 written in a handwriting font; `-schreibblatt.debugInkRows 4` writes 4 rows, 0 none): covered on the iPad; on a phone the details with the German covered. Add `-schreibblatt.debugRecall uncover\|marked\|peek\|checkpoint` (iPad after 3 s: table 1 uncovered, + marked ✓ ✓ ✗ ✓, a peek at its last row, or all passes marked then Fertig and the checkpoint; phone: uncovered), `-schreibblatt.debugAbrufOld 1` (a sheet from before the Lösung table) and `-schreibblatt.debugExportPDF 1` (the PDF into Documents) (docs/SCHREIBBLATT.md). |
| `-cards.debugOpen writeFace -cards.writeFaceLookFirst 1` | Look–cover–write: the seeded (never reviewed) card shows its word first. With `writeRight` instead of `writeFace`: covered, typed right and revealed, "Richtig" with Didn't know chosen. |
| `-inkProbe.debugOpen probe\|results` | The ink probe in a sheet (iPad); `results` is a canned run of 12 words. With `probe`: `-inkProbe.debugInk N` reads the next N words drawn as glyph-outline strokes (the simulator can't be written on; `-inkProbe.debugFont <PostScript name>` changes the font), `-inkProbe.debugNewRun 1` starts a new run first, `-inkProbe.debugScroll table\|earlier` scrolls there after 2 s, `-inkProbe.debugShare 1` opens the share sheet from the Share button after 3 s (results showing). |

The revealed states type into the field even on an iPad set to the Pencil.

## Phase 2 (built 2026-12-03)

| Part | What | Where it's described |
|---|---|---|
| Diktat ▸ Wörter | A deck as Diktat's source: the card's German (article for a noun, a phrase whole) read and written, due and weak cards first, scored by `DiktatScorer` with the first capital counting | docs/HOEREN.md ▸ Wörter aus einem Deck |
| Second try | "Nochmal schreiben" under a result that wasn't perfect, in a card of its own with the answer at its top and a field as big as the first (on an iPad with the Pencil: the writing panel, its own undo), kept as `HoerenItem.corrected` (a blob field: nil is omitted, so no codec or golden change; tested); the sentence's headword / participle / Kasus target in bold | docs/HOEREN.md ▸ Diktat |
| Schreibblatt ▸ Abruf | "Deutsch verdecken" on the setup screen (off, frozen). Rebuilt 2026-12-04 to Kyle's approved flow C: no Vorlage; each pass one table "Englisch \| Deutsch · aus dem Kopf \| Lösung \| ✓ ✗", every pass after the first in its own frozen order; uncover a table (under it, or the dock's eye) or peek a row (a peek before writing is a ✗); Rest richtig; the checkpoint's pass grid, Braucht Übung named, "Neues Abrufblatt: nur diese N"; on paper the Lösung behind a fold line with tick boxes. Older Abruf sheets keep the blank Vorlage | docs/SCHREIBBLATT.md ▸ Abruf |
| Ink probe | Settings ▸ Developer ▸ Schrift-Probe (iPad only): 40 card words on the shared Pencil pad, read by Vision (correction off and on) and on iOS 27 by `PKStrokeRecognizer` (text, and search for the word and near-miss decoys); a debug header, rates, a per-word table, copy/share as text; runs kept apart | below |
| Look–cover–write | "Neue Wörter erst zeigen · Show new words first" (Settings ▸ Flashcards, under the Schreiben switch; `cards.writeFaceLookFirst`, off): a card never reviewed (`totalReviews == 0`) shows its word and English first, with Listen and Schreib es's Verdecken; then the normal face. Its answer is assisted (Didn't know pre-selected, invariant 3) | below |

### Look–cover–write

- **Which cards** (`WriteFaceRules.looksFirst`): the setting on, the card never reviewed, its first
  showing this session (a card rated Again comes back without the look), and not yet covered in the
  other view of it (`CardDeckView.writeCoveredToken`, so full screen and the player agree).
- **The look**: the English, the German as the answer would show it (with its article on the cue),
  "A new word: look at it, then cover it and write it from memory.", Listen, and Verdecken
  (`WriteCoverWord` / `WriteCoverButton`, taken out of `WriteItSheet` so both use one cover step).
  No pad, field or hint until it is covered. This is a deliberate exception to invariant 6, which
  the learner switches on; VoiceOver reads "New word: …".
- **The answer counts as assisted** (`afterLook`): Didn't know is pre-selected whatever was
  written, typed or ink, and the verdict line adds "Shown first, so it counts as Didn't know this
  time. Change the rating if you like." The learner still taps (invariant 2). Q4 stays open: this
  is the conservative reading (a word seen seconds ago isn't recalled yet), easy to change in one
  function.
- iOS and the Mac only so far: Android's face has no look step (the rule is in the core for it).

### The ink probe

- **Reach it on the iPad:** Settings ▸ Developer ▸ Schreiben · Handwriting ▸ Schrift-Probe. The
  Developer section exists in DEBUG and TestFlight builds only (`ScreenshotSeeding.isAvailable`),
  so Kyle's TestFlight build has it and App Store users never see it; the row shows on an iPad only.
- **The words:** a fixed list of 40 (`InkProbe.words`): umlauts (also Ä Ö Ü as capitals), ß, nouns
  with their article, long compounds, short words, six phrases. Fixed, so two runs (or two iPadOS
  versions) compare.
- **A run:** the word is shown, write it once on the pad, tap *Lesen*; the pad clears for the next.
  The current run is kept (`inkProbe.run`), so it can be left and resumed; "…" ▸ Ergebnisse shows
  the table early. Von vorn files the run under *Earlier runs* (`inkProbe.earlierRuns`, last 10,
  tap one to copy its report) and starts a new one: runs never mix. The first screen's run
  (`inkProbe.results`, 1.7 (10)) is moved there once, as "Erste Probe".
- **Four readings per word:**
  1. Vision, language correction **off**: `WorksheetInkReader.inkOnWhite` + `recognize` (de-DE,
     `.accurate`; the worksheet check's path).
  2. Vision, correction **on**: the same request with `recognize(_:languageCorrection: true)`.
  3. `PKStrokeRecognizer` text: on iOS 27 it **always** runs (no `supportedLanguages` gate any more):
     `PKStrokeRecognizer(preferredLanguages:)` with German as `supportedLanguages` lists it
     (`de-Latn-DE`, region DE first), else `Locale.Language(identifier: "de")`; `updateDrawing` +
     `recognizedText()`, a new recognizer per word. Recorded as the text, `nil` (it returned nil),
     `needs iOS 27` (not run) or `error: …` (no answer in 20 s; the API doesn't throw).
  4. `PKStrokeRecognizer.search(word, fullWordsOnly: true, caseMatchingOnly: true)`: "is the card's
     word written here?" (found / not found), and the same search for near-miss decoys
     (`InkProbe.decoys(for:)`, tested): umlauts dropped (schön → schon), ß → ss, the wrong article
     for a noun (die ↔ der, das → der), and for a word with none of those its first letter's case
     flipped (fahren → Fahren). A decoy found is a **false accept**. `indexableContent` is read too
     (does it hold the word?).
- **The results:** a debug header (app build, device model, OS, `#available(iOS 27)`,
  `supportedLanguages` raw list or `empty`, `recognitionVersion`, the languages passed and the
  ones the recognizer says it uses, `Locale.preferredLanguages`, average ms per word per reader),
  the rates (exact and ignoring case; found; false accepts by kind), then a table: # · Word ·
  V off · V on · PK · Find · Decoy (footer explains). Exact = equal after
  `WrittenAnswerCheck.normalize` (case, umlauts, ß as written).
- **Copy / Share** sit in a bar pinned at the bottom (never under the nav bar). Copy puts the full
  report on the pasteboard ("Kopiert" for 2 s). Share opens `UIActivityViewController` from the
  button itself (popover arrow on the button; `ShareLink` in a list row had anchored it to the nav
  bar), with the text and a `.txt` file. The report: the header and rates, then a pipe-separated
  header row (`InkProbe.columns`) and one line per word: readings, ✓/✗, found, decoys, index,
  strokes, ms per reader.
- **Kyle's first run (TestFlight 1.7 (10), iPad, OS version not recorded):** Vision 11/40 exact.
  Umlauts often dropped (schön → schon, Übung → Ubing, Ärger → Arger, Tür → Tur, ungefähr →
  ungefahr), "die" → dre / dr / dee. PencilKit **not run** on every word: the old screen ran it
  only when `supportedLanguages` listed German and said "German is not listed: Vision only"
  (either iPadOS < 27 or an empty / German-less list; the new header tells which).
- **On the simulator (iOS 27.2, iPad Air 11" M4):** `supportedLanguages` lists 20 (de-Latn-DE
  among them), `recognitionVersion` 9, languages in use de-Latn-DE. With `-inkProbe.debugInk 40`
  (glyph outlines, not handwriting) Vision off 33/40 and on 36/40 in Noteworthy, where it dropped
  the dots of capital Ö Ü Ä (Osterreich, Ubung, Arger, as on Kyle's iPad); 38/40 off in a hairline
  font. PencilKit ran on every word but read outline strokes as noise ("dasädenen"; nil on 7 to 20
  of 40 words, by font): 0/40 text, search found 0/40 words and 0 decoys. Its search does work: it
  finds the text it read itself (`[inkProbe] self-search` in the DEBUG console). Real numbers need
  Kyle's hand.



**Phase 1 — written recall in the player (this branch).** The four core helpers, the face on
iOS and the Mac, the setting, the debug arguments. No AI, no schema. Works offline; Today's
"review due cards" gets it for free (it runs the same player).

**Phase 2 — listening and the sheet.** Built (above), look–cover–write included (iOS/Mac).
- *Diktat ▸ Wörter*: a "Wörter aus einem Deck" source in `DiktatSetupView` (a `deck` case in
  `DiktatConfig`/`DiktatSentenceBank`, core); the card's German, article included, is both the audio
  and the transcript; scored by `DiktatScorer`; still never `applyDrillResult` (Hören invariant),
  misses to the coach and the Hören deck as today. `DiktatView`/`DiktatSetupView` are compiled by
  Android: keep them Android-safe.
- *Second try after the reveal*: an optional "Nochmal schreiben" field under the result, stored as
  a new optional `HoerenItem.corrected` (a blob field, no codec change), so the first attempt stays
  the score; bold the headword in the revealed sentence.
- *Schreibblatt ▸ Abruf*: a "Deutsch verdecken" knob in `SchreibblattSetupView` (off by default,
  frozen on the sheet like the other knobs); self-check per row, misses into Braucht Übung, so SRS
  moves only in the checkpoint's card practice. First built with the Vorlage's German blank and the
  answer in the Spickzettel; Kyle found it read as "two blank tables per page" and couldn't find
  the answer or Braucht Übung, so it became the Lösung table (docs/SCHREIBBLATT.md ▸ Abruf).
- *The 40-word ink probe* (decision 2): a DEBUG screen on Kyle's iPad, ~40 card words incl.
  umlauts, ß and capitals, read by Vision (`WorksheetInkReader`'s path) and by iOS 27's
  `PKStrokeRecognizer` if German is in `supportedLanguages` (gate with `if #available(iOS 27, *)`;
  the target is 26.2). Hit rate per reader; this decides whether Phase 4's "Prüfen" ships.
- *Look–cover–write for a new card*: show the word first, Verdecken, then write (Schreib es's cover
  step). Built behind its own setting; counts as assisted for now (Q4 below).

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

Built (keyboard only; no stylus pad): `DieKarteiAndroid/Sources/DieKartei/WriteAnswerFace.swift` in
`CardPlayerView` (Default, Anki, Leitner). The same core calls as iOS: `WriteRecallPlanner.prompts`
deals the session, `ExampleTrust.of` with each card's own deck (`DeckLibrary.deckKind(of:)`;
Wortschatz cards are Goethe's), `WriteFaceRules.revealTyped` grades and pre-selects, and the verdict
words are `WriteFaceRules.verdictLine`, so a typed answer gets the same verdict and rating on both.
Aufdecken turns the card (`answerWrite`: `DeckSession.pick` / `mark`, never `advance`, so
auto-advance doesn't fire); the learner's tap on the rating and Next are the one SRS write, as for
any card. The ä ö ü ß Ä Ö Ü strip types into the field; the rating row and arrows step aside while
the field has the keyboard. Before Aufdecken the flip card isn't drawn, the revealed part isn't
built, and the card is one TalkBack node read as `questionLabel` (no "_____", no lone hint letter).
The switch is on the start screen (both layouts), the Aa menu and Settings ▸ Flashcards.

Differences from iOS: no Wiktionary lookup on Android (`KasusWiktionary.partsOfSpeech` is nil), so
a phrase's gap word uses the planner's fallback (its last word counts as the verb); Android has no
full screen and no past-tense participle cards in this player. Gboard ignores "autocorrect off"
(skill swift-android-skip): it may "fix" a misspelling while typing; a person check.

Emulator states (no debug launch args on Android): set `cards.writeFace` to true in
`shared_prefs/defaults.xml` (or use the switch), open a deck. Shots of the run that built it:
`~/.hermes/cache/scratch/kartei-writing/shots/android-*.png`.

## Still needs Kyle's iPad and Pencil

- The pad's feel: line height, the default size on an 11" and a 13" iPad (and iPad mini), moving it
  by the grip and resizing by the corner with the Pencil and with a finger (no stray drags while
  writing), the wrist guard with a palm on the glass, Undo/Clear within reach.
- The "Gelesen" line on his hand: what PencilKit (iOS 27) or Vision reads, and how long it takes.
- Scribble into the keyboard field: German letters, and whether autocorrect-off stops it "fixing"
  a misspelling.
- The face on a small iPhone with the keyboard up (iPhone 17 and iPad Air were checked on the
  simulator).
- A real session in Anki and Leitner: the pre-selected rating, Next, a missed card coming back.
- **The ink probe** (Phase 2): 40 words on his iPad with the Pencil, then Copy the report. First run
  (1.7 (10)): Vision 11/40, PencilKit not run. The second run (this build) adds Vision with
  correction on, PencilKit on iOS 27 whatever it lists, and search with decoys; the header shows
  his iPadOS version and what the recognizer lists. That run decides Phase 4's "Prüfen" (decision 2).
- Abruf (the Lösung table) on a written sheet: "Tabelle N aufdecken" under the table and the dock's
  eye with the wrist guard on; the row eye, ✓/✗ and Rest richtig with a finger and with the Pencil
  (a Pencil tap on them must leave no dot); whether the buttons keep up with a fast scroll; and a
  printed Abruf sheet folded on its dashed line.
- Diktat ▸ Wörter with the device voice: whether a lone article ("die") is read clearly enough.
- **The list (Liste):** writing in 124-point rows with the Pencil, a finger drag scrolling the list
  over the strips (wrist guard on; with it off a finger writes, so scroll by the cue column), the
  eye and chips tapped with the Pencil, a row's ink kept when it scrolls away and back, a long
  session (30+ cards) scrolling smoothly with a canvas per row, and a pause/resume in the middle of
  a list (applied rows not asked again).
- Diktat on the iPad (Kyle's 1.7 (10) feedback, built 2026-12-04): Scribble in the movable panel,
  Undo in the second try (must leave the first answer alone), ink that stays, the music rules with
  real music, his Premium/Enhanced voices (docs/HOEREN.md ▸ Still open).
- Diktat als Tabelle (design B, built 2026-12-04 on writing-hoeren): Diktat ▸ Wörter on an iPad as
  a listen-and-write table, Auto by default; on his iPad with the Pencil: the pause and the ring,
  writing on into the next row, the wrist guard, a squeeze set to Weiter (docs/HOEREN.md ▸ Diktat
  als Tabelle).

## Open questions

1. ~~Should a capital-only slip ("berechtigung") pre-select anything?~~ **Answered 2026-12-04:** it
   counts as right (Good / ✓ pre-selected) with the reminder "Nomen schreibt man groß".
2. With the Schreiben face on, phrase cards are written (the gap word) instead of the four-choice
   gap. Keep, or let phrase cards stay four-choice? Kyle couldn't try it (no phrase card came up);
   "Welche Karten ▸ Phrasen" on the start screen now lets him practise only those. Still open.
3. ~~Should a *spelling* slip pre-select Didn't know, as now, or nothing?~~ **Answered 2026-12-04:**
   his choice (`WriteSlipRule`), default Mild (Hard in Anki), and the letters are marked.
4. Look–cover–write for new cards (Phase 2): does a word shown first and then written from memory
   count as assisted (Didn't know) or as a normal answer? Built as assisted (Didn't know
   pre-selected, the verdict still shown); `WriteFaceRules.afterLook` is the one place to change.
   Kyle likes the feature (2026-12-04, now on the start screen); the rating question is still open.
5. ~~Should "Schreib es" still open after a written answer?~~ **Decided 2026-12-04 (my call, Kyle
   found it confusing):** no Schreib es for a card the face asked; an optional, unscored
   "Nochmal schreiben" on the same field or pad after a miss instead. Flip cards keep Schreib es.
6. ~~The Pencil pad is five lines tall: enough?~~ **Answered 2026-12-04:** taller by default (300
   points) and movable/resizable, kept for every deck. Whether 300 is right on a 13" iPad is a
   device check.
7. What's New: version 1.7 isn't on the App Store yet and is at 3983 of 4000 characters with this
   bullet. Anything else that lands before 1.7 ships needs a trim. (Batch A adds no bullet; the
   parent decides whether the existing writing bullet's detail changes.)
8. Full screen with the face on: it now asks too (my call, rather than hiding the button). Its
   buttons are older than the face, though: it steps through the deck in deck order and has
   ✓ / ✗ only, which Anki and Leitner don't read. So in Anki/Leitner the face there says "Your
   rating is chosen on the card: close full screen to check it and go on", and the player
   behind shows the same verdict with the rating chosen. Give full screen the mode's own rating
   row, or hide its button while the face is on? (Still open; with a mild slip the player chooses
   Hard there in Anki, full screen's ✓ / ✗ in Default chooses nothing.)
9. Android has no Wiktionary yet, so a phrase card's gap word falls back to its last word as the
   verb; for a phrase whose verb isn't last, Android may blank a different word than iOS. Ship a
   small verb list for the planner, or wait for the dictionary?
10. ~~Seen on the emulator: "Entwicklerinnen" for the card's "Entwicklerin" reads "Not the card's
    word". Widen the ending rule for -in/-innen?~~ **Answered 2026-12-04:** yes, with the other
    plural endings (`isPluralForm`), in the shared checker, so Android gets it too.
11. Diktat ▸ Wörter: "Save to the Hören deck" still shows for a missed card word, which is already
    a card in the chosen deck (a second copy in the Hören deck). Keep it (the Hören deck collects
    listening misses), or hide it for deck rounds? Kept for now, as the plan said "as today".
    **Unanswered by Kyle (2026-12-04): kept as is.**
12. Diktat ▸ Wörter counts in the Diktat totals but not in the Hörprofil per level (a deck has no
    level). Right, or give deck rounds their own line in the stats? **Answered (Kyle, 2026-12-04):
    their own line.** Built: "Aus deinen Decks" in the Hörprofil (`HoerenStats.deckWords`).
13. The second try shows only under a result that wasn't perfect, and only once per item. Offer it
    on a perfect answer too, or let it be retried? **Unanswered by Kyle (2026-12-04): kept as is**
    (a perfect answer, a typo counted as heard included, gets none).
14. Abruf on the iPad: answered by the redesign. The Lösung sits in its own column beside the ink, so
    there is no Spickzettel on an Abruf sheet any more (older Abruf sheets keep theirs).
15. Abruf's weight in Braucht Übung: 10 per miss (up to 5), between "last answer was wrong" (25)
    and a game miss (8). Tune once Kyle has used it. A peek before writing counts as a miss (✗
    pre-marked, changeable); unmarked rows count for nothing.
16. Ink probe: a fixed list of 40 words, so runs compare. Kyle's own deck words instead (or as a
    second list)? And which hit rate makes "Prüfen" ship (Phase 4): 95% exact on his hand?
17. What's New: 1.7 is still at 3982 of 4000 characters. The existing writing bullet was reworded
    to cover Phase 2 ("Schreiben · Write from memory — Cards, Diktat and Schreibblatt can ask for the
    German."), no new bullet; the ink probe is developer-only and has none.
18. Look–cover–write on Android: the core rule is there, the Android face has no look step yet.
    Build it the same way, or wait until Q4 is settled? The 2026-12-04 options (start-screen
    section, card filter, Nochmal schreiben, the letter marks) are iOS/Mac too; on Android only the
    shared rules changed: a lowercase noun pre-selects Knew, a small slip chooses nothing (Mild has
    no Hard there yet: Android's `answerWrite` doesn't read `WriteFaceOutcome.hard`), plurals are
    endings. Port the rest with the look step?
19. The list (2026-12-04): a typed row's checker suggestion doesn't count by itself; only a tapped
    chip does (my strict reading of "the learner always taps"). Let a typed suggestion count on
    move-on, as Next does on the one-card face?
20. The list ends with an explicit "Runde abschließen" (one tap per round). Keep, or count the last
    row's chip after a short pause?
21. The list header counts cards rated at least once ("3 von 10 bewertet"), so a card that came
    back counts before its return is written. Count only finished cards instead?
