# Hören — the listening room

A Home room (wide tile under Schreiben; a practice item in the Mac sidebar) for listening as a
skill of its own. It is section A of `docs/FSI_DLI_ROADMAP.md`: DLI's performance tests are mostly
listening tasks, and before this room the app only had Stories ▸ Hören.

| Exercise | Roadmap item | Source | Tutor needed |
|---|---|---|---|
| Zahlen-Diktat: hear a number once, type the digits | 1 | `DLI-FLO` "transcribe (single pass) numbers", bare and in context | No |
| Diktat: hear a sentence, write it, see it word by word | 2 | `DLI-FLO` "transcribe text in native script", `DLI-STRAT` 1c, `FSI-8` | No |
| Erst raten, dann hören: predict words, then listen | 4 | `DLI-STRAT` 1a, 1d | No |
| Worum geht's?: the gist in English, compared with key points | 3 | `DLI-FLO` "produce an English summary" | Key points only |

The old Home tile "Listening" was the phrase library; it is now titled "Phrasen"
(`ActivityCategory.listening` keeps its case name, so nothing routed or stored changed).

## Files

| What | Where |
|---|---|
| Tile, hub, round row, story picker, stats | `Features/Hoeren/HoerenTile.swift`, `HoerenHubView.swift` |
| Playback with replay counting | `Features/Hoeren/HoerenPlayer.swift` |
| Zahlen-Diktat screens | `Features/Hoeren/Zahlen/` |
| Diktat screens, word-by-word view, finish screen | `Features/Hoeren/Diktat/` (`DiktatView.swift` shared: drill, `DiktatDiffView`, `DiktatLegend`, `DiktatFinishView`) |
| Diktat's options (writing, voices, music, strict spelling) | `Features/Hoeren/Diktat/DiktatOptionsSections.swift` (shared); keys, voice plan, panel frame, round numbers in `Services/Hoeren/DiktatOptions.swift` (core) |
| The iPad's writing panel (Scribble field, ink pad) | `Features/Hoeren/Diktat/DiktatView+Pencil.swift` (iOS; Android's `DiktatView+Platform.swift` has empty stand-ins) |
| What a device offers (Pencil, music rule, voices), the two pads | `DiktatDevice`, `DiktatPads` in each app's `DiktatView+Platform.swift` |
| Voice and music per play | `HoerenSpeaking` (in `HoerenPlayer.swift`); iOS `SpeechService` (`speak(segments:music:)`), Android `GermanVoicePlayer` |
| Predict / hidden text / summary / compare | `Features/Hoeren/Gist/StoryGistFlow.swift`, hosted by `StoryDetailView` |
| Number speller, generator, answer parser, confusions | `Services/Hoeren/GermanNumberSpeller.swift`, `HoerenNumberGenerator.swift`, `HoerenNumberAnswer.swift` |
| Sentence bank, course source | `Services/Hoeren/DiktatSentenceBank.swift` |
| Words from a deck, the bold target | `Services/Hoeren/DiktatWordSource.swift` (core: `DiktatWordSource`, `DiktatHighlight`); the decks per app in `DiktatSetupView+Platform.swift` |
| Scorer | `Services/Hoeren/DiktatScorer.swift` (aligns with `WritingDiff.alignment`) |
| Key points and judge prompts, parsers | `Services/Hoeren/GistPrompts.swift` (pure; compiled by `training/hoeren_cli`) |
| Saving, day credit, coach memory, stats | `Services/Hoeren/HoerenScoringService.swift` |
| The Hören deck | `Services/Hoeren/HoerenDeckStore.swift` |
| Model and sync | `Models/Hoeren/HoerenRound.swift`, `Services/Sync/Codecs/HoerenCodecs.swift` |
| Debug | `Features/Hoeren/HoerenDebug.swift` |
| The iPad's table (Diktat als Tabelle) | `Features/Hoeren/Diktat/DiktatTableView.swift` (iOS); the wait, rows and marks in `Services/Hoeren/DiktatTable.swift` (core) |
| Tests | `german-ai-flashcardsTests/Hoeren/HoerenCoreTests.swift`, `DiktatUndoTests.swift` (each writing area undoes only itself); core `DiktatWordsTests` (words from a deck, the bold target, the second try), `DiktatTypoTests` (typos, strict spelling, the stored shape, ink checked by hand, voices, the panel frame, the finish numbers, the deck line), `DiktatTableTests` (the table) |

## Zahlen-Diktat

- **Kinds** (`HoerenNumberKind`): numbers to 100, hundreds and thousands, prices, official clock
  times (A1), everyday clock times (A2: halb, Viertel, fünf vor halb), dates (A2), years (B1),
  phone numbers. Levels add kinds and widen ranges (`HoerenNumberGenerator.make`).
- **Bare or in a sentence**, the two DLI objectives. Carrier templates keep the number where it
  stands alone or before a fixed word, so the spelled form never needs an inflected "eine"; a 1 is
  never put in a carrier sentence.
- **Single pass** is the default. A replay is allowed and counted; "first pass" means right with
  no replay. Study mode adds the slow voice.
- **The voice gets spelled text**, written by `GermanNumberSpeller`, never `NumberFormatter`'s
  `.spellOut` (it puts soft hyphens U+00AD inside words and says 1987 as "eintausendneunhundert…").
  Years 1100–1999 are hundreds, prices are "drei Euro fünfzig", phone numbers use "zwo" and read
  the area code digit by digit (pairs after it from A2), dates are ordinals ("am dritten Mai").
  A test pins that no output contains U+00AD.
- **Answers are values, not strings.** `HoerenNumberAnswer.parse` reads "1.000", "1 000", "14.30
  Uhr", "08:05", "3,5" (= 3,50 €), "99 Cent", "3. Mai"; phone numbers keep leading zeros. The
  everyday clock accepts h and h+12. Input that can't be read as the kind asked shows the format
  hint and does **not** use the attempt: a format slip is not a listening slip.
- **Confusions** (`HoerenConfusion`): tens and units swapped (24 ↔ 42, 1987 ↔ 1978), -zehn vs
  -zig (13 ↔ 30), halb (the coming hour), zwei vs drei. Stats list the top pairs.

## Diktat

- **Sentences are bundled or the learner's own, never generated** (a dictation must be right word
  for word): Goethe A1/A2 example sentences (B1 has none), Tatoeba Perfekt examples
  (`exampleSource == "tatoeba"` only), the Kasus stories' sentences (which carry their targets'
  cases). Filters: 3+ words, a capital first, a full stop last, no digits, brackets, dashes or
  abbreviations; at most 8 / 12 / 16 words for A1 / A2 / B1. Pools at the time of writing:
  A1 808 · A2 1160 · B1 162 (`-hoeren.debugVerify 1` prints them). B1 is thin.
- **A course as the source**: German sentences from the handouts of the last 14 days (else the last
  three entries) plus the example sentences on the course deck. Under 5, the row is greyed.
- **Scoring** (`DiktatScorer`): punctuation is shown, never scored. Words align on a folded key
  (lowercase, ä→a, ß→ss) so a missed capital or umlaut still lines up; removed/inserted runs
  between matches pair up as substitutions. Each word is the worst that applies:
  word > ending > umlaut/ß > typo = capital > right.
  - **Capital** counts as heard (capitals are spelling) and is listed apart; the first word's case
    is ignored.
  - **Umlaut or ß** counts wrong, following the Spiele rule (`docs/SPIELE.md`: Ä is not A). Only
    when one side has ä, ö, ü or ß: the fold behind it also maps ss → s and ue → u, which used to
    call „Auschreibung“ for „Ausschreibung“ (Kyle, 1.7 (10)) and „Maur“ for „Mauer“ umlaut slips.
  - **Tippfehler · typo** (Kyle's feedback, 2026-12-04) counts as heard and is listed apart, in
    purple with the letters that were off bold and underlined (`DiktatScorer.typoSpans`): one edit
    away (a letter missing, added or changed, or two neighbours swapped; case ignored), in a word
    of 5+ letters, the first letter right, two determiners never (meinen for deinen is another
    word), and only when it isn't already a capital, umlaut/ß or ending slip. A typo is never a
    coach slip and never saved to the Hören deck. **Strenge Rechtschreibung · Strict spelling**
    (`hoeren.diktatStrictSpelling`, off) counts it as a word miss, as before. The rule is pure and
    the same on Android; iOS's `UITextChecker` was considered as a hint ("is the typed word a real
    different word?") and left out, so both apps score alike and an inflected form isn't called a
    real word. A perfect result with a typo reads "Gehört · Heard", not "Perfekt".
  - **Stored** as `cls: "right", typo: true` (`DiktatToken`'s own Codable), so an app from before
    the class (Kyle's other devices on 1.7, Android before it updates) still decodes the round and
    reads the word as heard; a class an app doesn't know reads as a word miss instead of dropping
    every item of the round. Untyped tokens encode exactly as before (tested; goldens unchanged).
  - **Ending**: same determiner family (der/den/dem…, ein-, kein-, possessives, dies-, jed-…), a
    pronoun case pair (ihn/ihm, mich/mir…), or a shared stem of 3+ letters with both tails in a
    short ending list (also with the stem cut back up to two letters, so "kleinem" for "kleinen"
    is -em for -en, not a typo; Diktat only, the card checker keeps its rule). Tagged with a grammar point when one is safe to name: the Kasus target's
    case (Nominativ → Artikel), a Perfekt participle or auxiliary, a determiner (Artikel), an
    adjective between a determiner and a capitalised noun (Adjektivendungen).
  - Extra words are shown and not counted. Score = right ÷ the sentence's words.
- **To the coach**: `noteSlips` only, tagged `MemorySource.diktat` (at most two ending slips a
  round, so the 20-slip LRU keeps the learner's conversation slips), plus missed headwords as
  vocabulary touches (at most three). Each slip carries the sentence and the blank index, so it
  is a cloze card. Sourced slips stay out of the correction hint (`LearnerMemoryService.correctionHint`).
- **Invariant: Diktat never calls `applyDrillResult`.** A dictation miss is listening evidence, and
  an unstressed -en or -em is close to inaudible in a synthetic voice. Writing `profile.grammar`
  would turn an estimate into earned pyramid fill.
- **Save to the Hören deck**: the sentence's headword when one was missed, else up to three missed
  content words the dictionary knows (never "ist" or "und"). Through `DeckCardAdder.add`, so the
  one-word-or-phrase rule holds (`docs/PHRASES.md`).
- The field has autocorrect and auto-capitals off (they would fix the learner's spelling) and an
  ä ö ü ß strip.
- **The word the sentence was picked for is bold** once it is revealed (`DiktatHighlight`): a Goethe
  sentence's headword (without its article), a Perfekt sentence's participle, a Kasus sentence's
  target phrase (`DiktatSentence.target`). Matched folded, or for 4+ letters on its stem with an
  ending ("Bahnhof" → "Bahnhofs"). The round summary bolds from the stored headword.
- **Nochmal schreiben · Write it again** (written-recall Phase 2): under a result that wasn't
  perfect, an optional second try in **a card of its own** under the result (Kyle: the old field was
  small and clunky), with "Die Antwort" (the sentence) at its top and the same field as the first
  answer (same font, lines and card), then *Vergleichen* shows it word by word; Weiter sits under
  it. On an iPad with the Pencil it is written in the writing panel, the same size as the first
  answer's, with the sentence on the panel's bar. It is stored as `HoerenItem.corrected` (a blob
  field: nil is left out of the JSON, so no codec, record or golden change); written in ink it is
  `secondInk: true` (nothing to compare). The first attempt (`typed`, `diktat`) stays the score,
  the stats, the coach's slips and the day's count. Offered once, under a result that wasn't
  perfect (Q13: kept).
- **Undo per writing area** (Kyle's bug, 1.7 (10)): Undo in the second try took back the first
  answer's writing too, since both fields shared the window's undo stack. The iPad's Scribble field
  is a `UITextView` with its own `undoManager` (`DiktatTextView`), each ink pad's canvas keeps its
  own (`PencilCanvasView`, one `PencilBoard` per pad in `DiktatPads`, new per item), and checking an
  answer empties the window's text undo (`clearTextUndo`) for the plain fields. `DiktatUndoTests`
  pins the stacks; the Pencil's own undo needs Kyle's iPad.

### Options · Writing, voices, music, spelling

The setup lists them under Start; the drill's slider button (top right) opens the same sections in
a sheet (`DiktatOptionsSheet`). All `@AppStorage`, global (`DiktatPrefs`), so every round keeps them.

| Key | Default | What |
|---|---|---|
| `hoeren.diktatInput` | `pencil` | iPad only: **Stift** or **Tastatur**, also as a pencil/keyboard toggle with icons above the answer in the drill (`DiktatInputToggle`). Phones, the Mac and Android always type. |
| `hoeren.diktatInk` | `fade` | With the Stift: **Schreiben und verblassen** (Scribble into a field; the writing turns into text and the app checks it, as before) or **Tinte bleibt** (a pad like the Schreibblatt's; the ink stays, and Aufdecken shows the sentence as words the learner taps if missed: `DiktatScorer.selfChecked`, `HoerenItem.selfChecked`). Fade stays the default: a pad can't be checked by the app (nothing reads ink, docs/WRITING_RECALL.md invariant 4), so the persistent pad isn't simpler. |
| `hoeren.diktatPad` | lower half | iPad: the writing panel's frame as fractions of the drill (`DiktatPadFrame`): moved by its bar, resized by its corner (min 320×150 pt, kept inside after a rotation), VoiceOver actions bigger / smaller / back. The scroll leaves room for it. Its own small helper: the card face's pad geometry (branch writing-cards) is separate for now. |
| `hoeren.diktatVoiceMode`, `hoeren.diktatVoices` | one, "" | **Eine Stimme** (a menu: the app's voice or one installed German voice, quality shown), **Zufällig** (a random voice per word from the ticked ones, never the same twice running; all German voices if none ticked), **Abwechselnd** (the ticked ones in turn). Voices missing on this device are skipped; none left means the app's voice (`DiktatVoicePlan`). The voice is picked per item, kept for its replays, named under the play button and stored as `HoerenItem.voice` (blob field, omitted when nil). iOS: AVSpeech German voices (`GermanVoiceCatalog`); Android: the engine's installed offline German voices (the online twins are left out), played by name; the list fills once the engine is up (the setup and the drill re-read it for a few seconds). |
| `hoeren.music` | `duck` | iOS: **Musik beim Vorlesen** for music from another app. *Leiser*: `.playback` + `.duckOthers`, then `setActive(false, .notifyOthersOnDeactivation)` after each word so the music comes back up. *Pausieren*: a non-mixable `.playback` session interrupts the music, deactivated the same way so the music app may carry on. *Normal*: `.mixWithOthers`, full volume. Only Diktat passes a rule (`HoerenPlayer.music` → `SpeechService.speak(segments:music:)`); cards, stories and the rest keep the old session (duck, left active). Hidden on the Mac and Android. |
| `hoeren.diktatStrictSpelling` | off | Typos count wrong. |
| `hoeren.diktatTable` | on | iPad, Diktat ▸ Wörter: the round as a table (below). |
| `hoeren.diktatTableMode` | `auto` | The table's Ich tippe (`tap`) or Weiter von selbst (`auto`). |
| `hoeren.diktatTablePause` | 1.5 | Seconds the pen rests before Auto plays the next word (0.8–3). |

### The finish

Every round ends on `DiktatFinishView` (it replaced the summary list): die Figur cheering beside the
gold trophy and the Bauhaus confetti of the Schreibblatt's finish (`SchreibblattJubelScene`,
`BauhausConfetti`, tap to cheer again, Reduce Motion: no confetti), "Diktat geschafft" with the words
heard, then the round's numbers (`DiktatRoundStats`, two to a row): words written, words heard,
right the first time, replays, typos, second tries, time. Then the endings missed, every item word
by word (with its second try), Noch eine Runde and Fertig. Shared, so Android shows it too (its
scene is the stand-in).

### Diktat als Tabelle · Diktat as a table (iPad)

Design B (approved by Kyle 2026-12-04, mockups B-1…B-4), built on branch writing-hoeren. Diktat ▸
Wörter on an iPad, every word a row of a table: listen and write down the column, check them all at
the end. Phones, the Mac and Android keep the one-word Diktat; sentences stay one at a time (two-line
rows for sentences are a later step).

- **Setup**: with a deck chosen on an iPad, **Als Tabelle · As a table** (`hoeren.diktatTable`, on)
  in the deck's section. The writing input is the existing Stift | Tastatur switch: Stift = ink rows
  (the ink always stays; the fade/stays choice steps aside for a table round), Tastatur = a text
  field per row. `DiktatConfig.table` carries it; each app's `DiktatSetupView+Platform.roundView`
  opens `DiktatTableView` (iOS) or `DiktatView` (Android: always).
- **The table** (`Features/Hoeren/Diktat/DiktatTableView.swift`): the left column holds a speaker
  per row, the right one is ruled writing space, one Pencil canvas over the whole column on the
  shared surface (`PencilSurface`, the dock, the wrist guard, undo/redo); the end column holds ▸ on
  the row being written, later the marks. Rows fit the screen (64–96 pt each, fixed for the round);
  with more rows than fit, the table scrolls itself to the row being played and only scrolls by
  hand after the reveal (a hand resting on the glass must never move it).
- **On top**: **Ich tippe · I tap** | **Weiter von selbst · Auto** (`hoeren.diktatTableMode`,
  default `auto`, Kyle's pick), **Langsam** in study mode, and in Auto the pause menu
  (`hoeren.diktatTablePause`, 1.5 s, 0.8–3 s; also a slider under the dock's gear).
- **Auto** (`DiktatTableFlow`, pure, core): the first word plays; nothing moves until the learner
  has written something; then, once the pen has been off the glass for the pause, the next word
  plays. A gold ring fills round the next speaker during the wait ("gleich in 1 s"); the pen going
  down holds it, lifting starts it over (a watcher on the canvas, `DiktatPenWatcher`; with the
  keyboard every key does). Writing while the word plays waits for the voice. ▸ at the row's end
  goes on at once, and so does a Pencil Pro squeeze set to **Weiter** (the existing `nextTable`
  action, renamed "Weiter · Next table or word": the table offers its rows to the dock as pages,
  so the dock also shows the row count and an arrow on). Nothing plays by itself after the last
  word. The Pencil's double-tap stays unused (dropped after device tests, docs/SCHREIBBLATT.md).
- **Replays**: every heard row keeps its speaker; tapping it plays the word again and counts as a
  replay of that row (`HoerenItem.replays`), in the row's own voice (`DiktatVoicePlan`, picked per
  row when the round starts).
- **Rows never lock before the reveal**: a late umlaut dot or a fix in an earlier row is fine. A
  stroke belongs to the row its middle is in (`DiktatTableGeometry.row(forStrokeFrom:to:)`), so a
  capital or a descender crossing a line stays with its word.
- **Alle aufdecken · Show all**: after the last word in Single pass, at any time in Study mode
  (rows never played then drop out of the round); Study mode also has an eye on each heard row to
  see that one word while the dictation goes on. The speakers turn into the words (German and
  English, a small speaker to hear it again). Each row gets ✓ / ✗ beside the ink; the same mark
  again opens it; **Rest richtig** marks every open row ✓. A row with no ink (or nothing typed) is
  marked ✗ when revealed, so Rest richtig can't call a blank row right. Typed rows come marked by
  `DiktatScorer` as today (the first word's case counts; typos count as heard unless spelling is
  strict) with what it saw beside the text (Umlaut oder ß, Endung, Tippfehler, Großbuchstabe), and
  the mark can be changed. **Fertig** once every row is marked.
- **No reading of ink**: the "Gelesen" line (what Vision or PencilKit read) is not built for the
  table. Ink is self-marked, as everywhere in the app; the readers were unreliable on Kyle's hand
  (docs/WRITING_RECALL.md invariant 4), and a reading would at most ever be a hint.
- **Round done**: the shared `DiktatFinishView` (die Figur, confetti, the numbers) with the table's
  card under the numbers (its `practice` slot; Android passes none): "8 of 10 right, by your own
  marks. 2 replays (counted).", **Zum Üben** with each miss, the learner's ink cut from the canvas
  beside the word (or what they typed), **+ Hören-Deck**, and **Nur diese N nochmal** (a new table
  of just the misses). Noch eine Runde shuffles the deck's words again.
- **Data**: each heard row is a `HoerenItem`. An ink row: `selfChecked: true` (existing) and the new
  blob field **`selfMarked: Bool?`**, the learner's ✓/✗ for the whole row; its `diktat` is
  `DiktatScorer.selfChecked` with every word right (✓) or missed as a word (✗), so ink never feeds
  the ending or umlaut numbers. A typed row: `typed` and `diktat` as today, `selfMarked` only when
  the learner changed the app's mark (`correct` follows it). `selfMarked` is a Bool (no new enum
  case), left out of the JSON when nil, so no codec, record or golden change; a test pins that an
  older item shape still decodes it. Misses go to the coach (`DiktatCoachNotes`) and the Hören deck
  as today; still never `applyDrillResult`, never a card's schedule. Leaving early saves the typed
  rows and the ink rows already marked.
- **Calls made while building (Kyle wasn't asked; say if any should change)**:
  1. The table is on by default for a deck round on an iPad (`hoeren.diktatTable`), with a switch
     back to one word at a time; the Stift | Tastatur switch decides ink or typed rows (no third
     "Stift (Tabelle)" choice).
  2. Auto waits for the first stroke after a word: if the learner writes nothing, nothing plays on
     by itself (▸ goes on). The pause menu sits beside the switch (and under the dock's gear),
     not only under the gear.
  3. While writing, the table scrolls itself to the row being played and can't be scrolled by hand
     (palm safety); after the reveal it scrolls. About 15 rows fit on a 13" iPad held upright without scrolling.
  4. Langsam only in study mode, as in the one-word Diktat.
  5. A row left blank is pre-marked ✗ at the reveal; Fertig needs every row marked.
  6. The squeeze reuses the existing "Nächste Tabelle" action, renamed "Weiter · Next table or
     word" (no second action doing the same thing); the dock's arrows and row count show too.
  7. Leaving before Fertig saves typed rows and the ink rows already marked; an unmarked ink row
     isn't saved.
  8. No "Gelesen" readout (off by default was asked; it isn't built at all for now).
- **Tests**: core `DiktatTableTests` (the wait: start, pause, pen down/up, writing during the word,
  ▸, replays, modes, the pause range; the reveal in both modes; marks and Rest richtig; rows by a
  stroke's middle; row heights; ink and typed rows as items; the summary; the stored shape).

### Wörter aus einem Deck · Words from a deck

A source in Diktat's setup (written-recall Phase 2, docs/WRITING_RECALL.md): one of the learner's
Library decks (`isBrowsableContent`, at least `DiktatDeckChoice.minimum` = 3 usable cards) instead of
sentences. Picking a deck sets the level and the sentence sources aside (and a course; a course sets
the deck aside).

- **What is dictated** (`DiktatWordSource.spoken`): the card's German, a noun with its article
  ("der Bahnhof"), a phrase whole and never with an article (`CardKind`, docs/PHRASES.md). Sheet
  notation is dropped ("Tisch, -e", listed verb forms). Cards a dictation can't fairly ask are left
  out: placeholders (jdm., etw., sth.), brackets, slashes, digits, more than six words.
- **Which cards** (`pick`): due and missed first, then due, then missed, then never reviewed, then
  the rest; shuffled within each tier, each German once, the round shuffled. 3–30 words.
- **Scored by `DiktatScorer`** like a sentence, except the first word's case counts
  (`firstWordCaseFree: false`), so "haus" for "Haus" is listed as a capital slip (still counted
  as heard). The English is shown under the result.
- **Still never `applyDrillResult`, and never the card's schedule**: picking reads the SRS fields,
  nothing writes them. Misses go to the coach (vocabulary touches, an article slip as a cloze) and
  the Hören deck exactly as for a sentence.
- A deck round is saved with `sourceRaw = "deck:<id>"`; it counts in the Diktat totals and on its
  own line of the Hörprofil, **Aus deinen Decks** (`HoerenStats.deckWords` / `deckRight`, Q12), not
  per level (`wordsByLevel`), since a deck's words have no level.
- "Save to the Hören deck" still shows for a missed deck word (Q11: kept).
- Its row in Zuletzt / Verlauf says "N words", not "N sentences" (`HoerenRoundFacts.summaryLine`).
- Android: the same shared screens; the decks come from `DeckLibrary`.

## Stories ▸ Hören (predict, listen, summary, compare)

Every story's listen mode now runs `StoryGistSession`'s phases; the Hören room's Worum geht's? row
opens a story straight into it (`StoryDetailView(initialMode: .listen)`).

1. **Erst raten**: title and topic, a field for German words the learner expects. "Überspringen"
   skips.
2. **Hören with the text hidden** (decided 2026-11-20). "Text zeigen" reveals it early and the
   attempt records `revealedEarly`; so does opening "Vorlesen & mitlesen". The story playing to its
   end (not a stop or a mode switch: `manualStop`) or "Fertig gehört" moves on.
3. **Worum geht's?**: one or two English sentences; skippable.
4. **Vergleichen**: the summary, which guesses came up (`StoryGlossaryHighlighter.hits`: exact,
   lemma, inflection endings, verb stem; compounds never match; a split separable verb is missed),
   and the key points ticked Ja · Teilweise · Nein by the learner. The app computes the score
   (ja + ½ teilweise). Fertig saves a gist `HoerenRound` and credits one item. The transcript
   shows from here on.

- **Key points** (`StudyStory.keyPointsData`, synced as `keyPoints`): 3–4 English points written
  with the story after the questions (`StoryStudyService.makeKeyPoints`, non-fatal). The gate
  wants 2–5 points of 3–20 words in English. Stories made before key points existed get a "Make
  key points" button (needs the tutor) and the English translation as the fallback reference.
- **News report** (`StoryGenre.nachrichten`, appended last): a short radio report, so both DLI
  text types (conversation via Dialog, broadcast) exist.
- **The tutor judge is DEBUG-only.** `judgeSummary` asks for one line per point (`n: ja ; why`),
  parsed by `GistPrompts.parseJudge` (an echoed format line is unreadable, not "ja"), scored by the
  app. Release ships the learner's own ticks until `training/GIST_PROBE.md` has been read and a
  decision made. `-hoeren.debugCannedJudge 1` returns a fixed pattern in the simulator.

## Data, sync, day credit

- `HoerenRound` (kind zahlen | diktat | gist), every field defaulted, items as one JSON blob
  (`HoerenItem`, optional fields per kind). Synced append-only by `HoerenRoundCodec` keyed on
  `roundKey`; a new kind on the generic `KarteiItem` record, so no CloudKit schema deploy.
- `StudyDay.hoerenItems` / `hoerenSeconds`: per-device counters in `StudyDayCodec.counterFields`,
  summed by `SyncCanonicalizer.foldStudyDayTwins`, 1 XP per item (`ExperienceService`), a "Hören"
  slice and day rows in the streak calendar. Items count right or wrong; listening is the work.
- A round is saved once, on finishing or on leaving with at least one answer.

## Hör-Check (roadmap item 11)

Every four weeks, for someone who uses Hören, Today offers a Hör-Check (`HoerenCheckView`): eight
numbers in sentences and three dictated sentences at the learner's level (B1 at most), single pass.
They are ordinary rounds tagged `check:` in `sourceRaw`. Hören ▸ Statistik shows a **Hörprofil**
(numbers and Diktat words right, per level) and the **Hör-Checks** over time. The app names no
listening level: that rule waits for the numbers. DLI's ODA, the roadmap's model, could not be
reached to read, so nothing cites it. `-today.debugHoerCheck 1` offers the check now.

## Debug launch arguments (DEBUG only)

| Argument | Does |
|---|---|
| `-hoeren.debugSeed 1` | A Zahlen and a Diktat round, and a news story with key points (the sim can't run a tutor). Refuses while sync runs. |
| `-hoeren.debugOpen hub\|zahlen\|diktat\|gist\|stats\|speller\|story` | Opens that screen in a sheet. `story` is the seeded story in Hören mode; `speller` plays each kind as digits and as spelled text. |
| `-hoeren.debugOpen diktatWords` | Seeds the document deck "[debug] Diktat Wörter" (eight cards, two due and missed) and opens the setup with it chosen. Refuses while sync runs. Add `-hoeren.debugDeckName "Meine Wörter"` to give the seeded deck another name (docs screenshots, no "[debug]" on screen). |
| `-hoeren.debugOpen diktatWordsPlay` | A word round, "der strasse" typed for "die Straße" and revealed: the English and the second-try field. |
| `-hoeren.debugOpen diktatRevealed` | A Goethe sentence answered with an ending miss and revealed: the headword in bold, the second try in its own card (on an iPad with the Pencil: in the writing panel). |
| `-hoeren.debugOpen diktatSecond` | The same with the second try typed and compared. |
| `-hoeren.debugOpen diktatTypo` | Kyle's case: "die Auschreibung" for "die Ausschreibung" in a word round, revealed: the typo in purple, "Gehört · Heard". |
| `-hoeren.debugOpen diktatPlay` | A fresh three-sentence round, full screen: on an iPad the writing panel and the pencil/keyboard toggle (add `-hoeren.diktatInk stays` for the ink pad, `-hoeren.diktatInput keyboard` for the field). |
| `-hoeren.debugOpen diktatInk` | Ink that stays, Aufdecken pressed: the sentence as words to tap, the first marked missed (iPad: the panel shows the sentence as glyph-outline ink; pass `-hoeren.diktatInk stays`). |
| `-hoeren.debugOpen diktatOptions` | A sentence revealed, then the options sheet (after 1.5 s): voices, music, strict spelling (and writing on an iPad). |
| `-hoeren.debugOpen diktatTable` | The table, fresh (iPad; ten words from the mockup). `-hoeren.diktatTableMode tap` for Ich tippe, `-hoeren.diktatInput keyboard` for typed rows. |
| `-hoeren.debugOpen diktatTableAuto` | Four rows written in glyph-outline ink, the fourth being written, the ring held part-way round the fifth speaker (Auto). |
| `-hoeren.debugOpen diktatTableRevealed` | Every row written (two wrong: „Strasse“, „Verspatung“), Alle aufdecken pressed, rows 1–7 marked. With `-hoeren.diktatInput keyboard`: typed and marked by the scorer. |
| `-hoeren.debugOpen diktatTableFinish` | The same, Rest richtig and Fertig: the finish with the misses and their ink. |
| `-hoeren.debugOpen diktatFinish` | A three-sentence round answered (an ending miss with its second try, a typo, a right one): the finish screen. |
| `-hoeren.debugSeed 1` also | adds a Diktat ▸ Wörter round (for "Aus deinen Decks" in the stats) if there is none. |
| `-hoeren.debugVerify 1` | Prints "Hören ALL OK" and the pool sizes, or the failures. |
| `-hoeren.debugCannedJudge 1` | The DEBUG judge answers ja / teilweise / nein in turn without a model. |

## Still open

- **Kyle's iPad and Pencil** (the simulator has neither a Pencil nor another app's music): Scribble
  into the panel's field and Undo from the Scribble palette in the second try (must not reach the
  first answer); the ink pad's undo, wrist guard and lines; moving and resizing the panel by hand;
  each music rule with real music playing (does it come back up after Leiser, does the music app
  carry on after Pausieren); the Premium/Enhanced voices he has installed, Zufällig and Abwechselnd
  by ear.
- Diktat als Tabelle on Kyle's iPad with the Pencil (the simulator has no Pencil): whether 1.5 s
  suits his pace, the ring, writing on into the next row, the pen watcher with the wrist guard on,
  a squeeze set to Weiter, ink cut for the finish. Sentences in the table (two-line rows) and a
  "Gelesen" hint are not built.
- Screens from the build (iOS simulator iPad Air 13" / iPhone Air, Android emulator):
  `~/.hermes/cache/scratch/kartei-hoeren/shots/`.
- Android: no music rule yet (`AudioManager` focus with `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` would
  be the route) and no Pencil options.

- Listen to the speller A/B on a device's premium voice; give digits to a kind only if the voice
  reads them right.
- Read `training/GIST_PROBE.md` and decide whether any tutor's judge ships.
- Answering a Diktat with the Pencil ("Read my handwriting" from Schreiben).
- Read `CASL` before citing it in the app.
- Item 11 (listening in the diagnosis) builds on these rounds.
