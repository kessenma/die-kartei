# Writing German by hand on an iPad: lessons from building Die Kartei's Pencil exercises

Notes for a future research article on diekartei.app/research (draft material, not the article).
Collected 3–4 December 2026, while building written recall, Diktat from decks, the Diktat table,
the Schreibblatt recall sheet and a handwriting-recognition probe. Figures are in
`docs/research/apple-pencil/` (annotated; list at the end).

Feature docs: `docs/WRITING_RECALL.md`, `docs/HOEREN.md`, `docs/SCHREIBBLATT.md`.
Builds: TestFlight 1.7 (10) (first device test), 1.7 (11) (feedback round).

---

## 1. Where it started

- A brief asked for handwriting-first vocabulary practice: gap sentences (Lückentext), dictation
  (Diktat) and written recall from a translation, with an LLM only as an optional content
  proposer, never the grader. Research cited in the brief: Folse 2006 (several gap completions
  beat one), Yu, Boers & Tremblay 2022/2025 (dictation and dictogloss for multiword items),
  Candry, Decloedt & Eyckmans 2020 (retrieval beats copying), Kim & Webb 2022 (spacing).
- The app already had most of the parts: a Diktat (typed, sentences), a self-rated cloze over the
  learner's own corrected sentences, the Schreibblatt (copying tables by hand, the most-used
  exercise), a Pencil surface, Vision reading with a confirm step. The gap was a *written answer
  inside the card player*, the only place that moves the spaced-repetition schedule.

## 2. The one rule that shaped everything: never call unread ink wrong

- Grading handwriting needs a reader you trust on the learner's own hand. We didn't have one
  (section 3), so the design split by input:
  - **Typed / Scribbled answers** are checked by a deterministic checker (NFC, quotes folded;
    case, umlauts and ß kept; verdicts: right · capital only · umlaut/ß · ending · spelling ·
    article missing · article wrong · another word).
  - **Ink** is self-checked: write, reveal, compare, rate. The app never says "wrong" about ink.
- The app's existing line held up: an unconfirmed reading or an unreviewed (AI-made) sentence is
  never a verified wrong answer. AI-deck example sentences show as *ungeprüft* and are self-check
  only.
- Spaced repetition stays honest by having one write path: the card player's rating row. The
  writing face only pre-selects a rating; the learner always taps. Hint or empty reveal =
  assisted = Didn't know. Diktat and the recall sheet never move a card.

## 3. Handwriting recognition on a learner's German: measured, not assumed

**First probe run (Kyle's iPad, TestFlight 1.7 (10), 40 fixed words incl. umlauts, ß, capitals,
phrases):**

- Vision (`VNRecognizeTextRequest`, `.accurate`, `de-DE`, language correction off) read **11 of
  40** exactly (27 %).
- Umlauts were the main loss: schön → schon, Übung → Ubing, Ärger → Arger, Tür → Tur, ungefähr →
  ungefahr, Österreich → Os-erreich. Ignoring umlauts would only lift it to 15/40 (4 words were off by an umlaut alone).
- ß mostly survived (Straße, Fußball, heißen; but weiß → Weil).
- Short articles were misread: die → dre / dr / dee / ore (6 times).
- Phrases were worst: only "Grüß Gott" right; "eine Störung beheben" → "eim Störmg behuken".
- PencilKit's `PKStrokeRecognizer` (new in iOS 27) did **not run at all**, because of our code
  (next point), not because of Apple.

**Lessons**

- **Don't gate a reader on a language-list check.** We only ran `PKStrokeRecognizer` when
  `supportedLanguages` contained German. The check failed on the device (identifier form, an empty
  list before assets load, or an older OS: we couldn't tell remotely). "Unknown" became
  "unsupported" and the reader never ran. On the simulator the same list has 20 entries including
  `de-Latn-DE`. Always try it; record *not run (OS)*, *nil* and *error* as different states.
- **A probe needs a debug header.** Without the OS version, `#available` result, the raw
  language list and the build number in the copied report, "not run" can't be diagnosed from
  Telegram. Probe v2 adds them, plus Copy/Share as plain text.
- **Language correction is not a fix for grading.** It pulls readings toward dictionary words:
  it can't separate real-word confusions (schön/schon, weiß/weil) and it silently repairs the
  learner's misspelling, so a wrong answer would read as right. Measure it as a column; keep it
  off wherever a reading could grade.
- **"Is this word written here?" is an easier question than "what is written here?"**
  (`PKStrokeRecognizer.search(_:fullWordsOnly:caseMatchingOnly:)`). Its risk is false accepts, so
  the probe also searches a near-miss decoy per word (umlaut stripped, ß→ss, the other article,
  first-letter case) and reports a false-accept rate. *Result pending: second run on 1.7 (11).*
- **Apple publishes no per-language list** for PKStrokeRecognizer (WWDC26 session 203: "29
  languages", read `supportedLanguages`). Notes/Scribble list German. Check the device's own list
  before filing Feedback (Developer Technologies & SDKs ▸ Vision / PencilKit) with ink images.
- **Even a good reader only feeds a confirm step.** The card face now shows "Gelesen · Read: …"
  under the ink after reveal (PencilKit, else Vision), display only. Learners can see how the
  machine reads them without the machine grading them.

## 4. The simulator can't tell you anything about the Pencil

- The simulator has no Pencil (mouse = finger), so Pencil-vs-finger and palm bugs never reproduce.
- To screenshot writing, the debug seeders draw "ink" from font glyph outlines. That ink is
  misleading in both directions: Vision read it far better than real hands (33–38/40 vs 11/40);
  PencilKit read it as noise ("dasädenen", „@gergene“).
- iPad Pro 13" and iPad mini simulators on iOS 27.2 drew no ink at all, even on unchanged code;
  a debug flag paints the sample ink as an image under the canvas for screenshots.
- So every Pencil question went to the real device through TestFlight, with Developer-only
  screens (the probe) and a list of exact things to try.

## 5. What a week of real use changed (Kyle's feedback on 1.7 (10))

| Found on the iPad | Change in 1.7 (11) |
|---|---|
| The look–cover–write switch was buried in Settings | Options live on the exercise's start screen ("Schreiben options") |
| A lowercase noun counted as a mistake | Right, with a reminder "Nomen schreibt man groß" |
| One wrong letter = Didn't know felt harsh | Wrong letters highlighted; strictness setting (default Hard) |
| Diktat: "Auschreibung" for "Ausschreibung" marked wrong | One-letter typos count as heard ("Tippfehler"), strict mode optional |
| The ss/ß fold classed that typo as an umlaut/ß slip | Fold only when either word has ä ö ü ß |
| Pencil undo removed both the first answer and the second try | One undo stack per pad |
| Second-try area too small; write-and-fade unlike the rest | Same-size second try; "ink stays" option |
| Writing area cramped | Taller pad, movable and resizable, remembered for every deck |
| Too many taps; "keep hand to pencil" | List layout for cards (3 → 2 taps per card); Diktat as a table, next word plays after a 1.5 s pause (≈ 0.4 taps per word) |
| Recall sheet = "two blank tables per page, double the work" | Redesigned: one table per pass (English · from memory · solution · ✓✗), new order each pass, solution folds back on paper (≈ 1.2 → 0.6 taps per word) |
| Music from another app during exercises | Duck / pause / mix setting while a word plays |
| Voices | Pick installed German voices: one, random, or alternate |
| Motivation | Finish screen with stats + celebration; deck rounds get their own stats line |

**Lessons**

- **Reusing the copying sheet for recall was a mistake.** The Vorlage (model table) with its German
  blanked looked like a second empty table. A recall screen needs its own layout, not a knob on
  the copying layout. Mockups first (HTML, iPad size) let Kyle approve three redesigns in minutes.
- **"Hand to pencil" is a design metric.** Count taps per word and how far the hand travels from
  the writing to the buttons; put reveal and rating at the end of the row just written.
- **A capital letter is a German spelling rule, but not a vocabulary miss.** Teach it with a
  reminder, don't punish it in the schedule.
- **Strictness is personal.** Ship a sensible default and a visible switch at the start of the
  exercise.
- **Ask questions in the learner's language.** "Should Schreib es open when the app pre-selected
  Didn't know?" confused the person who designed the app. Make the call, explain it, move on.

## 6. Pencil engineering notes (PencilKit in SwiftUI)

- Controls on the paper (row eyes, ✓/✗) go in a SwiftUI overlay placed from the canvas viewport,
  not inside the `PKCanvasView`: there a Pencil tap is a stroke and leaves a dot.
- A list where each row is written: one canvas per row in a lazy stack beats one canvas for the
  whole list when rows open and fold; store each row's ink outside the row view (rows are torn
  down off screen).
- A table with one canvas for the whole column: SwiftUI columns beside it, ruling drawn by a
  transparent paper layer, row fills painted under the canvas; fix the row height for the round.
- "The pen started in this row" = `lastStroke` changed, not `strokeCount` (a canvas re-attaching
  after a scroll looks like new writing).
- Pen-down/pen-up timers (Diktat's auto-next) need their own simultaneous, never-preventing
  gesture recognizer on the canvas.
- A recognizer that watches only Pencil touches must never be preventable, or it never hears the
  lift and the palm guard sticks.
- Show finished ink as a `PKDrawing` image over drawn ruling, not a live locked canvas (a canvas
  created already locked drew nothing on the 27.2 simulator).
- Each pad its own `PencilBoard` / undo manager; a window-level undo crossed pads.

## 7. Grounded content: where gap sentences can come from

- Measured on bundled data: Goethe A1 has 383 entries whose example contains the headword exactly
  once; A2 120; B1 0 (no examples). The Perfekt list gives 514 participle gaps.
- Tatoeba could give most Goethe headwords three learner-length sentences (A1 571/579, A2
  1179/1192, B1 2200/2323 before a quality gate), but IT words are missing (Bereitstellung 0,
  Schnittstelle 2): a job-German pack needs the learner's workbook and job ads.
- Cards don't record where an example came from, so trust is decided from the deck kind (Goethe,
  Tatoeba, teacher's document, job ad = trusted or teacher; AI deck, story, chat = ungeprüft).
- The gap planner blanks the headword only when it appears exactly once as a whole word (no
  compounds: Haus ≠ Hausaufgabe), with UTF-16-safe ranges for composed and decomposed umlauts.

## 8. Shared logic, three platforms

- Everything that decides (checker, letter diff, gap planner, example trust, the face's rules,
  the Diktat typo class, the table's timer and marks) is pure Swift in the shared core, tested,
  and compiled for Android, so iPhone, iPad, Mac and Android grade the same way.
- Sync safety: a new enum case inside a synced JSON blob made older app versions drop the whole
  round. A typo is stored as "right" plus a flag instead.
- Test counts at 1.7 (11): 1059 iOS tests, 380 core tests.

## 9. Still open (fill in before writing the article)

- Probe run 2: PencilKit text, search hit rate and decoy false-accepts on Kyle's hand; Vision with
  correction on vs off.
- Device feel: list rows (124 pt), the Diktat pause (1.5 s) and ring, the recall table with the
  wrist guard, music ducking with real music, Premium voices.
- Whether retrieval modes beat copying for Kyle's own retention (immediate and 7–14 days); no
  learning claims before data.
- Feedback Assistant reports (Vision umlauts; PencilKit German if missing).

## Figures (annotated, `docs/research/apple-pencil/`)

Made from existing screenshots (simulator runs) and Kyle's probe photos; numbered marks with
short captions, rendered from HTML with headless Chromium in the docs site's mark style.

1. Probe run 1 results (Kyle's iPad): umlaut drops, article misreads, PencilKit n/a.

   ![Probe run 1 on Kyle's iPad: 11 of 40 exact, umlaut drops, die misread 6 times, PencilKit not run](apple-pencil/01-probe-run1.png)

2. Probe v2 header: OS, language list, three readers per word.

   ![Probe v2 header on the simulator: OS, #available, supportedLanguages, recognitionVersion, timings, the readers' rates](apple-pencil/02-probe-v2-header.png)

3. Card face, typed: letter diff + lowercase reminder.

   ![The card face typed: marked letters, a lowercase noun counted right with a reminder, a one-letter slip suggesting Hard](apple-pencil/03-card-typed.png)

4. Card face, ink: "Gelesen" readout under self-checked ink.

   ![The card face with ink: the answer beside the writing and the Gelesen readout (noise on simulator ink)](apple-pencil/04-card-ink.png)

5. Card list layout: reveal and rating at the end of the row.

   ![The Liste layout: rows written, the German under the ink, rating chips across the row, folded rows](apple-pencil/05-card-list.png)

6. Diktat table (Auto): speaker column, pause ring, ✓/✗ after reveal.

   ![Diktat as a table: Auto switch, speakers, the pause ring, the next button, then rows marked by the learner](apple-pencil/06-diktat-table.png)

7. Recall sheet before/after: two blank tables vs one table with a solution column.

   ![Schreibblatt Abruf before (Vorlage with German blank and writing tables) and after (one table per pass with a Lösung column)](apple-pencil/07-recall-before-after.png)

8. Recall print: solution behind the fold line.

   ![The printed Abruf sheet: help text, fold line, Lösung column, tick boxes, new order per pass](apple-pencil/08-recall-print.png)

9. Design mockups A/B/C (the HTML frames Kyle approved).

   ![Mockups A (cards as a list), B (Diktat as a table) and C (Abruf with Lösung)](apple-pencil/09-mockups.png)

## Sources

- Folse (2006), https://doi.org/10.2307/40264523
- Yu, Boers & Tremblay (2022/2025), https://doi.org/10.1177/13621688221117242
- Candry, Decloedt & Eyckmans (2020), https://doi.org/10.1016/j.system.2020.102206
- Kim & Webb (2022), https://doi.org/10.1111/lang.12479
- Apple, WWDC26 "Read between the strokes with PencilKit", https://developer.apple.com/videos/play/wwdc2026/203/
- Apple, Recognizing handwriting and converting it to text, https://developer.apple.com/documentation/pencilkit/recognizing-handwriting-and-converting-to-text
- Apple, VNRecognizeTextRequest, https://developer.apple.com/documentation/vision/vnrecognizetextrequest
