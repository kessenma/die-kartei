# Nomen + Verb · Noun–verb pairs

A plan, not a built thing. Branch `nomen-verb` (worktree `~/ws/die-kartei-nomenverb`).

At B1–B2 the hard part of *eine Entscheidung treffen* is not either word. It is that the verb
does not follow from English: an English speaker *makes* a decision, *asks* a question and
*takes* consideration, and German says *treffen*, *stellen* and *nehmen*. This plan adds a
small set of exercises for that one problem, plus a way to collect pairs from any word in
the app.

**Quality over quantity.** Five pieces, picked for B1–B2 and for what the on-device models
can be trusted with. The ideas that didn't make it, and why, are at the end.

| # | Piece | What the learner does | Level |
|---|---|---|---|
| A | **Passende Verben** (sheet) | From any noun or verb, see the words it goes with and save them | B1–B2 |
| B | **Welches Verb?** (better gap face) | A pair card hides the verb; the wrong choices are the verbs English would pick | B1 |
| C | **Verbinde** (Pencil) | Draw lines from nouns to their verbs, then check: as a block at the end of a Schreibblatt, and as a drill of its own | B1–B2 |
| D | **Im Satz** (drill) | The pair inside a real sentence, the verb conjugated and split off to the end | B1–B2 |
| E | **Umformen** (drill) | Swap a plain verb for its noun + verb form and back: *entscheiden* ↔ *eine Entscheidung treffen* | B2 |

Read before starting: `CLAUDE.md` (Android rules, What's New), `docs/PHRASES.md` (`CardKind`,
the gap face), `docs/GRAMMAR_EXERCISES.md` (modules, topics, packs, content checks),
`docs/VERB_PREPOSITIONS.md` (the closest precedent: a curated list → cards, review deck,
drills, focus), `docs/SPIELE.md` (games filtered on phrases), `docs/SCHREIBBLATT.md` ▸
Pencil surface.

---

## The rule this plan is built on

**No model decides what is correct German.** That is the repo's rule already
(GRAMMAR_EXERCISES.md: "No model writes grammar content for the app; the tutors on the device
never do"), and a spot check while writing this plan shows why it matters here:

- 40 random Goethe B1 nouns, Wiktionary's *Charakteristische Wortkombinationen* section:
  18 had verbs listed, and the lists mix real pairs (*Angebot annehmen / ablehnen*) with
  transparent ones (*Miete zahlen*, *Schnee räumen*) and noise (participles read as verbs,
  *Ampel koalieren*). *Rücksicht* and *Verfügung* have no section at all.
- So even the human-written dictionary is a **candidate source**, not the truth. A 3–4 B
  on-device model is worse.

What follows from it:

1. **One bundled lexicon** (`Resources/nomen_verb.json`) is the source of truth. Every entry
   is attested (a real sentence, Tatoeba) and read by a person before it ships.
2. **A pair is only worth drilling when English would mislead.** Each entry carries its
   *traps*: verbs an English speaker would pick that are wrong with this noun (*eine
   Entscheidung ~~machen~~*). An entry with no honest trap (*Miete zahlen*) stays out of the
   drills; it can still be saved as a card.
3. **The on-device model only suggests** for words the lexicon doesn't know, and what it
   suggests is labelled **ungeprüft** (unchecked) and starts unticked (Phase 1).
4. **Grading never trusts a pair the lexicon doesn't know** to be the *only* right answer
   (Verbinde's grader, Phase 3a).

---

## The lexicon

### Shape (`Models/Grammar/NomenVerb/NomenVerbEntry.swift`, Foundation only)

```jsonc
{
  "id": "entscheidung-treffen",
  "noun": "Entscheidung", "genus": "f",
  "chunk": "eine Entscheidung",        // the noun part as used: "zur Verfügung", "in Frage", "Rücksicht"
  "verb": "treffen",                  // infinitive, no "sich"
  "reflexive": false,                  // "sich Mühe geben"
  "object": null,                      // what else it takes: {"prep": "auf", "case": "akk"} for "Rücksicht nehmen auf",
                                       // {"case": "dat"} for "jemandem Bescheid geben"
  "level": "B1",
  "type": "kollokation",               // or "funktionsverbgefuege" (B2: zur Verfügung stellen)
  "english": "to make a decision",
  "traps": ["machen", "tun"],          // wrong with this noun, and what English pulls toward
  "alternatives": ["fällen"],          // also right; never offered as a wrong choice
  "plainVerb": "entscheiden",          // the verb it can replace (Umformen); null if none
  "forms": { "3sg": "trifft", "prät": "traf", "part": "getroffen", "aux": "haben" },
  "example": { "text": "Wir müssen bald eine Entscheidung treffen.", "source": "tatoeba:123456" }
}
```

- `forms` lets Im Satz, chat review and the Aufsatz check see *traf* and *getroffen* as
  *treffen*. Take them from `wiktionary_de.db` inflection rows or `past_tense_verbs.json`,
  never typed in by hand.
- `alternatives` and `traps` together are what makes grading safe: a verb in `alternatives`
  is never offered as wrong, and a verb in `traps` must not appear in any source as right.
- Explanations are put together at play time from the fields, never stored (same rule as
  `ReflexivExplanation`).

### Size and mix

About **150 entries** was the target; the first run kept **105** (B1 51, B2 54), because a pair
only stays when it is attested and its traps are honest (Phase 0 below). Roughly 90 B1 *Kollokationen* (Entscheidung treffen, Frage stellen,
Platz nehmen, Sport treiben, Bescheid sagen, eine Rolle spielen, Wert legen auf …) and 60 B2
*Funktionsverbgefüge* (zur Verfügung stellen, in Frage stellen, in Kraft treten, Kritik
üben, Einfluss nehmen auf, zum Ausdruck bringen …). Favour nouns on the Goethe B1 list; a
B2 noun may come from outside it.

### The pipeline (Phase 0, offline, under `training/`)

Copy the gap-pack pattern (`training/scripts/gap_review.py`, `past_tense_review.py`); don't
start from scratch.

1. **Candidates.** Three sources, merged by (noun, verb):
   - the Wiktionary dump's *Charakteristische Wortkombinationen* and *Redewendungen*
     sections, kept only where the linked word is a verb in `wiktionary_de.db` (parse
     `dewiktionary-latest-pages-articles.xml.bz2`, ~270 MB; Kaikki's JSON leaves this section out: its
     *Entscheidung* entry has no *treffen*);
   - a drafted list of standard B1/B2 pairs and Funktionsverbgefüge (an offline model may
     draft it; facts only, no copied sentences);
   - Kyle's own class material: the Wortgruppen `KeyPhraseExtractor` already reads (the IT
     workbook's Übung 02 is six of these).
2. **Attestation.** Tatoeba German (`training/data/raw/deu_sentences.tsv`, CC-BY 2.0 FR, ~774k
   sentences; not on this Mac today, so download it again, and see `past_tense_review.py` for how it is read). A candidate needs ≥ 2 sentences where the noun
   and a form of the verb occur in one clause; spaCy (`de_core_news_md`; the older scripts use `_sm`) checks the noun hangs off the verb as
   an object, a passive subject, or inside the chunk's preposition — never as the subject of an
   active verb („Die Nachricht ließ ihn kalt“ says nothing about *Nachricht lassen*). Keep the best sentence as `example`:
   short, Goethe vocabulary, LanguageTool-clean (the two gate rules in
   `docs/VOCAB_EXAMPLES.md` apply verbatim).
3. **Traps.** Draft 1–3 per entry. A trap attested with the noun in Tatoeba or listed for it
   in Wiktionary rejects the entry until a person reads the hits and records a verdict in
   `trap_verdicts.txt` (noise: another structure; note: kept, and the review shows the line).
   Most hits are noise („es gibt Kritik“, „macht das Gespräch unmöglich“); the real ones drop the
   pair (*Frieden machen*, *einen Kredit nehmen*: listed in `seed_pairs.txt` as comments).
4. **English, level, plainVerb**: drafted offline, then gated.
5. **Gate** (`Services/Grammar/Check/NomenVerbCheck.swift`, Foundation, compiled into
   `training/kasus_cli` like `GapChoiceCheck`). Stable codes: `nv.noun.unknown`,
   `nv.noun.genus` (vs `wiktionary_de.db`), `nv.verb.unknown`, `nv.trap.attested`,
   `nv.trap.isAlternative`, `nv.example.missingNoun`, `nv.example.missingVerbForm`,
   `nv.english.empty`, `nv.plainVerb.unknown`, `nv.duplicate`; composition: both levels
   present, no verb is the answer for more than ~15% of entries (*stellen* and *nehmen*
   will try).
6. **Human read.** The script writes `review.csv` (`reads_right`, `note`) and `review.md`.
   **Kyle (or his teacher) reads every B2 row and a sample of 40 B1 rows.** A ✗ fixes the
   source row; the pack rebuilds from the same seed. `--merge` writes
   `Resources/nomen_verb.json` and prints the golden numbers for `NomenVerbFixtures`.
7. `scripts/check_content.py` learns the new corpus (gender claims, the example contains
   its chunk). Re-baseline only on purpose.

**Environment** (installed 2026-12-01): `training/.venv` (Python 3.12 via uv: spaCy +
`de_core_news_md`, `language_tool_python`), LanguageTool locally (`brew install languagetool`,
`languagetool-server --port 8010` while building; the public API otherwise), and the two corpora
in `training/data/raw/`. Exact commands: the run README (`training/data/nomen-verb/2026-12/`).

Credit: Settings ▸ Sources already lists Tatoeba and Wiktionary/Kaikki. Add the de.wiktionary
dump to the Wiktionary line if the wording names Kaikki only.

---

## Phases

Each phase ends green on the iOS tests it touches, `swift test --package-path DieKarteiCore`
when a shared file changed, and `scripts/check_android.sh`. Push the branch after each phase;
merge to main only when Kyle asks. Every new screen or sheet gets a `-nomenVerb.debugOpen
<screen>` case and a row in this doc's launch-argument table.

### Phase 0 — The lexicon (offline data, no app code)

- `training/scripts/nomen_verb_build.py` (candidates → attestation → traps → gate →
  review files) and `nomen_verb_review.py --merge`; run data in
  `training/data/nomen-verb/<run>/` (big downloads gitignored, like `data/raw/`).
- `NomenVerbEntry` + `NomenVerbCheck` + `kasus-cli audit-nomenverb [file] [--golden]`.
- **Stop for Kyle's read** of `review.md`. Put his questions and the row counts in
  `training/data/nomen-verb/<run>/README.md`, not in chat.

**Done when** `Resources/nomen_verb.json` has ~150 entries, every row passes the gate, Kyle has
read the sample, and the golden numbers are pinned.

### Phase 1 — The model, the parser, the deck, and Passende Verben

**Shared code** (Foundation only, added to `DieKarteiCore/core_files.txt`):
- `NomenVerbLexicon`: loads once; `verbs(for noun:)`, `nouns(for verb:)`, `entry(noun:verb:)`,
  `isValid(noun:verb:)` (an entry's verb, or one of its `alternatives`), `traps(for noun:)`,
  `lemma(ofVerbForm:)`. DEBUG asserts the gate at load like `GapChoiceBank`.
- `NomenVerbParser`: reads a phrase card's German as a pair, or returns nil. It must handle
  *eine Entscheidung treffen*, *zur Verfügung stellen*, *Rücksicht nehmen auf*,
  *sich Mühe geben*, *jemandem Bescheid geben*, *Abschied nehmen von*, and the class
  workbook's *Störungen beheben*. Noun = capitalised word that `wiktionary_de.db` knows as a
  noun; verb = the final infinitive (reuse `PhraseGapPlanner.looksInfinitive` and the
  dictionary POS check); `jdm./etw./jemandem` are placeholders. This is what lets every game
  use pairs from **any** deck, class decks included.
- `NomenVerbSuggestPrompt` + parser for the model's answer (below).

**The deck.** One synced singleton deck, **„Nomen + Verb“**: generator `nomen-verb`, id from
`SyncSingletonDecks.deckID` (add the generator to `SyncSingletonDecks.generators`, and a
`DeckKind` case that is `isBrowsableContent` so it shows in the Library). The cards are
ordinary phrase cards (`wordType "phrase"`, through `DeckCardAdder`), so: no codec change,
no schema change, and Android reads them already. **Check whether the generic Daily Review
shows phrase cards German side first**; if it does, the verb is visible before the question,
so keep this deck out of it the way `verb-prep-srs` is kept out, and give it its own review
row (Phase 4).

**Passende Verben sheet** (`Features/NomenVerb/PassendeVerbenSheet.swift`):
- **Where:** the word inspector (`Features/Shared/WordInspector*`: stories, job ads, class
  handouts, chats), the back of a noun or verb card in the card player, and Wortschatz word
  rows. One button: „Passende Verben“ on a noun, „Passende Nomen“ on a verb.
- **Lexicon first.** Instant, offline, no model: 1–5 rows ordered by the learner's level
  (`germanLevel`), then by attestation count. Each row: the pair, English, the example, a
  level chip. The first three at or below the learner's level start ticked.
- **„Mehr vorschlagen“** (the on-device model) shows only when the lexicon has fewer than
  three, or doesn't know the word (class and job words: *Störung*, *Ticket*). Use the model
  the inspector already uses (`ModelReadiness`); with Apple Intelligence, prefer a
  `@Generable` struct, otherwise a strict line format (`PAIR: eine Störung beheben |
  to fix a fault`). Every suggestion passes these gates before it's shown:
  1. the verb is a verb in `wiktionary_de.db` (and a noun a noun);
  2. not a lexicon `trap` for that noun (*Entscheidung machen* never shows);
  3. not a duplicate, at most 5 words, no sentence punctuation.
  It then shows as **ungeprüft**, unticked, with the line "The app couldn't check this
  pair." No example sentence: the model doesn't write German the app teaches.
- **Save:** to „Nomen + Verb“, with „Also add to <this deck/story/job ad's deck>“ on by
  default, the same shape as `PhraseDeckTarget`. Through `DeckCardAdder` (dedupe by
  `CardKind.matchKey`). A lexicon pair saves with its example as the card's sentence.
- **Measure before shipping the model button.** A DEBUG probe (`-nomenVerb.debugSuggestEval
  1`, or a Mac run of the prompt file through FoundationModels as the die-kartei-ios skill
  describes) asks for verbs for 40 lexicon nouns and scores the answers against the lexicon +
  Wiktionary: precision, and how often a trap came back. **If fewer than ~70% of the gated
  suggestions are real pairs, ship the button DEBUG-only** and say so in this doc. Record
  the numbers here either way.

Tests: `NomenVerbLexiconTests` (load, golden numbers, lookups both ways, form → lemma),
`NomenVerbParserTests` (the phrases above plus non-pairs that must return nil: *das ist gut*,
*Kenntnisse in Python*), `NomenVerbSuggestTests` (canned model output through the parser and
gates: a trap dropped, a non-verb dropped, a good line kept).

Debug: `-nomenVerb.debugOpen suggest:<word>` (the sheet on *Entscheidung*, *treffen*,
*Störung*), and a canned model answer for the simulator, where MLX doesn't run.

**Done when** a noun in a story opens the sheet, lexicon rows save to „Nomen + Verb“ as phrase
cards, and the model's suggestions are measured.

### Phase 2 — Welches Verb? (the gap face, with honest wrong choices)

A small change to `PhraseGapPlanner`, which matters because it is where most practice will
happen (flip, Anki, Leitner, deck mix).

- **Always on (a bug fix): never offer a correct verb as wrong.** Filter every choice through
  `NomenVerbLexicon.isValid(noun:verb:)`. Today the planner takes the deck's own verbs as
  wrong choices, so a deck with *fällen* in it can mark *eine Entscheidung fällen* wrong.
  This fixes that for every deck.
- **Behind a setting (off by default; Kyle agreed 2026-12-01):** „Typische Fehler als
  Auswahl · Common mistakes as choices“, `CardStudyPrefs.phraseTrapsKey`
  (`cards.phraseTraps`). With it on, when `NomenVerbParser` reads a phrase card as a pair the
  lexicon knows, **the three wrong choices come from the entry's `traps` first**, then other
  lexicon verbs, then the current pools. After a pick, the back says why in one line built
  from the entry: „Not *machen*: German *trifft* a decision.“
  - Shown where „Gaps on phrase cards“ is (the deck's start screen, the player's text menu,
    Settings ▸ Flashcards), only when gaps are on and the deck has a lexicon pair.
  - The topic's own Wiederholen (Phase 4) always uses the traps: it is new, so it changes
    nothing that already works.

Tests: extend `PhraseGapPlannerTests` (an alternative never offered with the setting on or off;
with it on, traps first; a non-lexicon phrase unchanged; seeding stable); re-render
`PhraseGapCardRenderTests`.

**Done when** a „Nomen + Verb“ deck never offers *fällen* as wrong, and with the setting on asks
*eine Entscheidung ___* with *machen* among the choices.

### Phase 3 — Verbinde (the Pencil exercise)

Nouns on the left, verbs on the right; the learner draws a line from each noun to its verb,
then checks. Recognition, but with a hand and a pen. It comes in two places: **on the
Schreibblatt** (Kyle's most-used exercise, so it ships first) and **as a drill of its own**.
Both run the same shared logic, built first.

#### 3a — The shared logic (Foundation, `DieKarteiCore`)

- **`VerbindeBoard`**: from a list of pairs, the nouns in order (numbered 1, 2, 3 …), the verbs
  shuffled and lettered (A, B, C …), seeded so a board is the same every time it is rebuilt.
  Nouns show their chunk (*eine Entscheidung*, *zur Verfügung*). A verb that appears twice
  (*eine Frage stellen*, *einen Antrag stellen*) gets two tiles, and the tiles are
  interchangeable.
- **`VerbindeGrader`**: a line is right when (noun, verb) is the card's own pair, or
  `NomenVerbLexicon.isValid`, or in the per-device „Passt auch“ allow list. The text of the
  verb counts, not which tile. So a board can never mark a correct line wrong because a second
  pair was possible, and the drill's board builder below only has to keep boards *fair*, not
  *unique*.
- **`VerbindeHitTest.resolve(start:end:anchors:radius:)`**: a stroke's first and last points
  → a (noun, verb) pair when one lands within ~36 pt of a noun's dot and the other of a verb's,
  either direction; nil otherwise. Pure, so both hosts and Android use it.
- A trap row for Schwer: one extra verb that is a `trap` for a noun on the board (6 nouns,
  7 verbs). The trap is what makes it more than elimination.

Tests: `VerbindeBoardTests` (seeded stability, duplicate verbs, the trap row never valid for a
noun on the board), `VerbindeGraderTests` (own pair, an alternative, the allow list, an
unknown wrong pair), `VerbindeHitTestTests` (near and far, reversed, both ends in one column,
a stroke that starts in the middle).

#### 3b — Verbinde on the Schreibblatt (iPad, and the printed sheet)

A block at the end of a sheet: after writing the pairs out five times, connect them from
memory. It suits the sheet: it's pen on paper, it prints as a classic worksheet exercise, and
reading a line's two ends is geometry, not handwriting, so it can be checked without breaking
the sheet's rule that a misread must never mark a right answer wrong.

- **Setup knob**, off by default: „Verbinde am Ende · Match the pairs at the end“
  (`schreibblatt.verbinde`). Shown on `SchreibblattSetupView` only when at least 4 of the
  selected words parse as pairs (`NomenVerbParser`). The block holds those pairs only; other
  words on the sheet are written as usual. Up to 8 pairs (a sheet's words are 3–11 a part).
- **Frozen with the sheet** (invariant 9): the block's pairs and its seed are stored on
  `SchreibblattSheet` when it is made (a local-only model, so no codec), and the layout rebuilds
  it byte for byte. A part of a set gets a block of its own pairs.
- **Layout and rendering**: the block is one unit after the last writing table, never split
  across a page break (invariant 5): on its own page when it doesn't fit under the tables, at
  the end of an endless sheet, the last page of an Einzeln sheet. It is drawn by
  `SchreibblattRenderer` like everything else on the sheet (invariant 1): the numbered nouns,
  the lettered verbs, a dot beside each, a heading „Verbinde · Match“. Weiter/Zurück treat it as
  one more stop after the last table.
- **The printed PDF** gets the same block, and a small „Lösung“ line at the foot of the
  sheet's last page (1–C · 2–A · …), the way a printed worksheet carries its key.
- **Reading the lines**: the ink stays the learner's ink; nothing replaces or straightens it.
  For each pen stroke whose middle is in the block (`PencilBoard.lastStroke` already reports
  them in sheet space), `VerbindeHitTest` resolves its two ends. A resolved line fills its two
  dots (a layer, like the Spickzettel's mark); a stroke that resolves to nothing is just ink and
  is never called wrong. A second line from the same noun replaces the first in the reading;
  erasing (eraser, circle to erase) takes a line back out.
- **Prüfen**: once every noun has a line, the nudge pill offers „Alle verbunden · Prüfen“
  (the same pill as a finished table). Prüfen draws ✓ or ✗ beside each noun on a layer, and for
  a ✗ the right letter beside it; never on the ink. „Passt auch“ on a ✗ adds the pair to the
  allow list. Prüfen is optional: Fertig works without it.
- **Recording**: the first Prüfen on a sheet records a `verbinde` round (3c's kind, source
  „Schreibblatt“), so the misses feed the next step. Fertig still logs the sheet's words as
  today.
- **Braucht Übung**: a pair missed in Verbinde (either host) ranks up in Wörter wählen, a new
  `SchreibblattPractice` reason „missed in Verbinde N×“ beside `matchingMisses`. Check that
  `joinKey` works for a phrase: it goes through `ArticleGameService.bareNoun`, which was built
  for single nouns; key phrases by `CardKind.matchKey` if not.
- **The checkpoint** (Fertig → `SchreibblattCheckpointSheet`): when the sheet has at least 4
  pairs, an offer „Verbinde · N Paare“ beside Karten üben opens 3c's drill on the sheet's
  pairs. That is the connection for a sheet made without the block.
- **Not on a Mac or iPhone**: the canvas is iPad-only; the printed block works anywhere.

Tests: `SchreibblattLayoutTests` (the block's rect, its own page when the tables fill the last
one, Einzeln and endless; the A4 five-of-five without the block stays two pages),
`SchreibblattPDFTests` (block and Lösung line in the PDF text, reading order), a reading test
that feeds synthetic strokes through the block (right, wrong, unresolved, replaced, erased).

Debug: `-schreibblatt.debugSeed 1 -schreibblatt.debugVerbinde right|mixed` (a seeded sheet
with pairs and synthetic lines in the block, since the simulator can't draw a curve),
`-schreibblatt.debugVerbindeChecked 1` (after Prüfen). Add both to SCHREIBBLATT.md's table and
a „Verbinde am Ende“ section to that doc when it ships.

**Kyle on the iPad:** whether the dots are easy to hit with real strokes, how the block feels at
the end of a sheet, and whether the PDF block works on paper.

#### 3c — Verbinde as a drill

A `KasusDrillModule` on the grammar shell, modelled on Die Tabelle (`ArticleTableModule`): a
whole board per step, feedback held until Prüfen, the right answer left in place after a miss.
Kind `verbinde` (new `KasusRoundStep` raw value), topic key `nomenverb`. Reached from the Nomen
+ Verb topic (Phase 4), linked from the Spiele room like Card Matching, from a deck
(„Verbinde“ on decks with ≥ 5 pairs), and from the Schreibblatt's checkpoint, through a
`DrillVariant.verbinde(VerbindeConfig)` whose source is `.lexicon(level)`, `.deck(id)` or
`.cards([id])`.

- **Board**: 5 pairs on a phone, 6 on an iPad. English under the noun only on Leicht.
  Here the builder picks the words, so it keeps boards fair: no two lexicon alternatives of
  one noun on a board, and at most two pairs the lexicon doesn't know (a class pair, an
  ungeprüft suggestion), never next to a common light verb (*machen, geben, nehmen, stellen,
  bringen, haben*).
- **Drawing**: a small touch-capture view over the board, not the full `PencilSurface` (no
  dock, pens or paging needed, and it has to run on the Mac and later Android). On iOS a
  `UIViewRepresentable` reads touches with their type: with a Pencil seen, honour
  `UIPencilInteraction.prefersPencilOnlyDrawing` and ignore fingers while the Pencil is down
  (`PalmGuard.blocks`; reuse it). Elsewhere a `DragGesture`. While drawing the stroke is ink;
  on lift a resolved stroke settles into a clean curve between the two dots with a light
  haptic, an unresolved one fades („Start at a dot“). A new line from a noun replaces its old
  one; tapping a line removes it. Hover (Pencil hover) highlights the dot under the tip.
- **Tap path, always:** tap a noun, then a verb, and the same line appears. iPhone, the Mac,
  VoiceOver and Switch Control need it, and both paths call one `connect` (Die Tabelle's rule).
- **Prüfen**: right lines turn green; a wrong one red and dashed, with the right line drawn
  faintly beside it. The summary lists the misses with their English. „Nochmal“ replays only
  the missed nouns as practice (not recorded).
- **Recording**: `coachPolicy: .never` (a closed set; the last line is free), so it counts for
  the streak and XP, not the coach, the same call as Die Tabelle. Per-pair misses are on the
  round's items for Braucht Übung.
- **Optional, only if it stays fair:** a B2 three-column board for Funktionsverbgefüge,
  Präposition | Nomen | Verb (*zur | Verfügung | stellen*), two lines per item.

Tests: `KasusDrillMetaTests` / `GrammarTaskArtTests` rows, `KasusDrillShellTests.modulesCompose`,
the builder's fairness over 500 seeds per level.

Debug: `-kasus.debugOpen verbinde:nomenverb`, `-nomenVerb.debugLines right|mixed` (lines
pre-drawn), `-nomenVerb.debugChecked 1` (the board after Prüfen).

**Kyle on the iPad:** the 36 pt snap radius, a palm on the glass, fast strokes, whether the
ink-to-line settle reads well, finger vs Pencil.

**Done when** 3b's block reads lines on a seeded sheet and prints in the PDF, 3c plays end to
end with the tap path on the simulator and the Mac, and Kyle has drawn both on his iPad.

### Phase 4 — The Grammatik topic, Im Satz and Umformen

**Topic.** `GrammarTopic.nomenVerb` (key `nomenverb`) with a `GrammarFocus.nomenVerb`
(„Nomen-Verb-Verbindungen“, B1, "Noun + verb pairs"), shelved as a `.struktur` row in the
Verben room (`GrammarArea.rows`). It upgrades from Lektion to topic row by itself once
`GrammarRoute` sends the focus to `.topic`. Follow GRAMMAR_EXERCISES.md ▸ Adding a topic; a
new focus touches about ten switches, and `GrammarFocus.swift` is shared with Android.
Generalise `ReflexivTopicView` for the second topic screen, as that doc says to.

Lesson cards (Swift literals, `KasusLesson` shape), four of them:
1. The verb doesn't come from English: *make a decision → eine Entscheidung treffen*.
2. Learn the pair, not the noun: the light verbs (*stellen, nehmen, treffen, bringen,
   führen*) with two pairs each.
3. In a sentence the verb goes to the end: *Ich **habe** gestern eine Entscheidung
   **getroffen**.*
4. (B2) Some pairs replace a plain verb and sound more formal: *entscheiden → eine
   Entscheidung treffen*, *bereitstellen → zur Verfügung stellen*.

The topic screen offers: Verbinde, Im Satz, Umformen (B2 only), and a **Wiederholen** row for
the „Nomen + Verb“ deck (due / new / learned counts read on appear into `@State`, never a
filtered `@Query` in `body`; see the freeze in VERB_PREPOSITIONS.md).

**Im Satz** (kind `nvsatz`). The B1 problem after picking the verb is putting it in a
sentence: conjugated, and often split from its noun.
- Item: a real sentence with the verb form gapped, four choices in **the same form**:
  „Wir haben gestern endlich eine Entscheidung ___.“ → *getroffen* · *gemacht* · *genommen*
  · *gestellt*. The wrong choices are the entry's traps, inflected the same way (from
  `forms`).
- Content is a bundled pack, `Resources/nomen_verb_items.json`, in its **own item format**:
  `GapChoiceItem` is reflexive-specific (its `GapVerb.takes` is `ReflexivTakes`), so don't
  bend it. Sentences are **retrieved from Tatoeba** (Phase 0's attestation already found
  them), not written: Präsens, Perfekt with the participle at the end, a modal with the
  infinitive at the end, and a subordinate clause. About 3 per B1 entry and 2 per B2 entry.
  The gate checks the sentence contains the chunk, the answer is the entry's verb in the
  stated form, every option is a trap in that form, and no option is an `alternative`.
  `audit-nomenverb-items` in `kasus-cli`; review CSV like the gap packs.
- Mechanic: `GapChoiceModule`'s buttons if it can take a new item type behind a protocol;
  otherwise a small `NomenVerbSatzModule` beside it.
- Coach policy: `.production` (four plausible, same-form choices), pooled per focus with
  `minItemsPerFocus`.

**Umformen** (kind `nvumformen`, B2). Funktionsverbgefüge are what B2 exams and formal
writing test.
- Item: a sentence with a plain verb, and three rewrites to choose from; one is right, the
  others differ in exactly one place: the verb (a trap), or the chunk's preposition or
  article (*~~in~~ Verfügung stellen*, *~~zu~~ Frage stellen*).
  „Die Firma stellt den Mitarbeitern Laptops bereit.“ → „Die Firma stellt den Mitarbeitern
  Laptops zur Verfügung.“
- Also the other way on every third item: the formal sentence → which plain verb.
- Content: only for entries with `plainVerb`. The source sentence is retrieved from Tatoeba
  (it contains the plain verb); the rewrite is drafted offline and must pass the gate (the
  chunk and verb present, LanguageTool clean) **and Kyle's read of every row**, because it is
  the one place a sentence is written rather than found. If that's too few items, ship
  Umformen with what passes rather than lower the bar.
- Coach policy: `.production`.

Recording: rounds file under `unitRaw: "nomenverb"` with their own Verlauf filter, like
Reflexive Verben. `KasusRecordingTests` pin what each kind moves (`-kasus.debugVerifyRecord`
row).

Debug: `-kasus.debugOpen lesson:nomenverb`, `nvsatz:nomenverb`, `nvumformen:nomenverb`,
`-kasus.debugOpen verben` (the room shows the row), `-kasus.debugVerify 1` covers the new pack
and its golden numbers.

**Done when** the topic row shows in the Verben room, the three drills record, the coach moves
on Im Satz and Umformen and not on Verbinde, and the pack's golden numbers are pinned.

### Phase 5 — Using the pairs (small, last)

- **Chat and Aufsatz review see conjugated forms.** `ConversationPrompts.matchedWords` needs
  every content word of a phrase, so *getroffen* doesn't count for *treffen* today. For a
  lexicon pair, accept any of the verb's `forms` (and the noun's plural). Test both ways: a
  form counts; a different verb with the right noun doesn't.
- **Aufsatz targets:** an „Aufsatz“ prompt can carry 3 due pairs from the deck („Use these
  three“); the check marks which were used, through the same matcher. No new tutor
  judgement: whether it was used is decided by the app, the tutor's sentence check stays as
  it is.

**Done when** a Stammtisch sentence with *Ich habe eine Entscheidung getroffen* advances the
card in review.

### Phase 6 — Ship notes

- One What's New bullet per feature, at most three for the whole plan („Nomen + Verb ·
  Noun–verb pairs“, „Verbinde · Draw the pairs“, the gap face folded into the first).
  `python3 scripts/whats_new.py check`.
- Settings ▸ Sources: the Wiktionary dump line if needed (see The lexicon).
- `docs/ANDROID_PARITY_AUDIT.md`: the shared files run on Android already; the Android screens
  (sheet, Verbinde with its tap path and drag, the topic) are a separate item there.
- A section for user docs in `docs-site` only if Kyle asks.

---

## What was left out, and why

| Idea | Why not now |
|---|---|
| Was passt nicht? (odd one out) | Needs authored wrong rows for every set; Welches Verb? already tests the same knowledge with the traps |
| Sortieren (drag nouns into verb buckets) | Same knowledge as Verbinde, and a closed set again. Verbinde is the better recognition game |
| Schreib das Verb (handwritten verb, read by Vision) | Production is the right idea, but the app's handwriting reading is unreliable on short input (`InkLetterReading`: 4 of 30 handwritten single letters read). Im Satz gives production pressure without a misread marking a right answer wrong. Revisit when the Schreibblatt has a better reader |
| Spiele clues (*eine Frage ___* in the crossword) | Low value per effort; the games filter phrases out on purpose (SPIELE.md) |
| The model writing example sentences or judging a pair | The rule above |

## Decisions taken (Kyle, 2026-12-01)

Kyle asked for the plan with phases, quality over quantity, and left the pick to the plan. The
plan's calls, which he can overrule:

1. Suggestions are lexicon-first; the model only suggests for unknown words, labelled
   ungeprüft, and its button stays DEBUG-only if it measures under ~70%.
2. One synced „Nomen + Verb“ deck, plus „also add to this deck“.
3. Verbinde has a tap path everywhere and Pencil drawing on iPad and iPhone.
4. Verbinde never moves the coach; Im Satz and Umformen do.
5. Kyle (2026-12-01): the trap-verb choices go behind a setting, off by default; the fix that
   stops a correct verb being offered as wrong is always on.
6. Kyle (2026-12-01): the Schreibblatt is his most-used exercise, so Verbinde joins it as an
   optional block at the end of a sheet (off by default) and a checkpoint offer, and that
   ships before the standalone drill.

## Debug launch arguments

| Argument | Opens / prints |
|---|---|
| `-nomenVerb.debugOpen suggest:<word>` | Passende Verben on a word (Phase 1) |
| `-nomenVerb.debugSuggestEval 1` | the model probe over 40 lexicon nouns (Phase 1) |
| `-schreibblatt.debugSeed 1 -schreibblatt.debugVerbinde right\|mixed` · `-schreibblatt.debugVerbindeChecked 1` | a seeded sheet with lines in its Verbinde block; after Prüfen (Phase 3b) |
| `-kasus.debugOpen verbinde:nomenverb` | a Verbinde board (Phase 3c) |
| `-nomenVerb.debugLines right\|mixed` · `-nomenVerb.debugChecked 1` | lines pre-drawn; the board after Prüfen (Phase 3c) |
| `-kasus.debugOpen lesson:nomenverb` · `nvsatz:nomenverb` · `nvumformen:nomenverb` | the lesson and the drills (Phase 4) |

Fill in what each phase actually ships; remove rows that didn't.

## Status

| Phase | State | Notes |
|---|---|---|
| 0 Lexicon | built, waiting for Kyle's read | run `training/data/nomen-verb/2026-12/` (105 pairs; its README has the questions and the environment). Merge with `nomen_verb_review.py --merge`, then paste the golden row |
| 1 Model, parser, deck, Passende Verben | not started | |
| 2 Welches Verb? | not started | |
| 3a Verbinde logic | not started | |
| 3b Verbinde on the Schreibblatt | not started | needs Kyle's iPad for feel |
| 3c Verbinde drill | not started | needs Kyle's iPad for feel |
| 4 Topic, Im Satz, Umformen | not started | |
| 5 Using the pairs | not started | |
| 6 Ship notes | not started | |
