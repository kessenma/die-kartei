# Schreibblatt · Writing sheet

Kyle's German teacher recommends a paper drill: fill a page with "five tables of five" — English
on the left, German on the right — and write the words out again and again. This is that drill.
Pick the words, say how many times to write each one, then write them with the Apple Pencil on
iPad, or export the sheet as a printable PDF anywhere.

**It is copying practice, not a test.** The German is given. Nothing is graded and no OCR reads
the handwriting: a wrong verdict on real handwriting would make a working feature feel broken.
**Abruf** (the "Deutsch verdecken" knob, below) drops the Vorlage: every word is written from the
English, and the German waits in a covered Lösung column; the learner uncovers it and marks each
row himself. Still no OCR, still no grade from the app.

## The sheet

One **Vorlage** — the model table, both columns printed — then one blank writing table per
repetition, same words, same order.

```
VORLAGE                          1
┌───────────┬──────────────┐     ┌───────────┬──────────────┐
│ the house │ das Haus     │     │ the house │              │
│ the dog   │ der Hund     │     │ the dog   │              │
└───────────┴──────────────┘     └───────────┴──────────────┘
```

| Knob | Default | Means |
|---|---|---|
| `Wiederholungen` | 5 | writing tables — how many times each word gets written |
| `Englisch vorgedruckt` | on | off = the English column is blank too, so you write both |
| `Format` | Hochformat | Querformat = A4 on its side, the tables two by two (`Paper.columns = 2`), filled row by row. Endlos = one endless sheet, tables in a list, 2/3/4 across, or one long row (`SchreibblattArrangement`). Einzeln = one table at a time on the screen, the Vorlage above it or beside it (below) |
| `Deutsch verdecken · Abruf` | off | on = the Lösung table: no Vorlage, each pass "Englisch \| Deutsch · aus dem Kopf \| Lösung \| ✓ ✗" in its own order; written from the English and self-checked (Abruf, below). Frozen on the sheet (`SchreibblattSheet.hideGerman` + `recallSeed`); the English is always printed, so `Englisch vorgedruckt` steps aside |
| `Heftlinien` | on | exercise-book ruling on the paper around the tables; looks only, so it can change any time. Each line beside a table is one of its row lines carried out to the paper's edge (and across between tables side by side); none in the strip between rows of tables; the free paper below continues the last rows' spacing |

**Endless sheets** (`Paper.endless`): one "page" as big as its tables, the Vorlage once, no
header, a table's height of free paper below, tables as wide as an upright A4 page's. Capped at
`SchreibblattFormat.endlessMaxRepetitions` (20) tables; one row of them is ~12,000 points wide.
Written on the iPad only: never exported or printed (`SchreibblattSheet.canExport`). "Fit the
width" fits two tables when three or more sit across (`Paper.fitWidth`). The format picker
(`SchreibblattFormatPicker`) draws its pictures from a real layout of the same word count, so
the picture is what gets built.

**Einzeln sheets** (`Paper.single`, arrangements `.single` and `.singleBeside`): the digital way
to write the drill. Each page is one Vorlage and one writing table (above each other, or side by
side), no header, tables as wide as on A4. The pages sit at least 1,600 pt apart
(`Paper.singleMinimumGap`, or three page heights), so with a page fitted whole (the fit is
always Ganze Seite here) no other page shows. Weiter on the dock brings the next page to the
middle of the screen; a two-finger swipe snaps page to page (`singleSnapOrigin`; zoomed in past a
page it scrolls within it, and a flick at its edge goes on); a refit (rotation, full screen)
keeps the page in the middle (`PencilSurface.focus`). It is still the one paged layout and one
renderer, so nothing else had to learn about it. Like endless sheets: iPad only, never exported
(`SchreibblattArrangement.isScreenOnly`), at most 20 tables.

Rows per table **is the number of words selected**, up to a page (11 upright on A4); a bigger
selection is split into parts (below), never cut.

At the A4 defaults, the teacher's five-of-five is **two pages** — asserted in
`SchreibblattLayoutTests.a4DefaultsPaginateTheTeachersFiveOfFiveToTwoPages`, so changing a paper
metric fails a test and makes someone look rather than quietly producing a three-page worksheet.

**The English column is measured, the German gets the rest.** When a sheet is made,
`SchreibblattRenderer.englishColumnWidth` measures the longest English as printed (half as wide
again when it is handwritten, i.e. `Englisch vorgedruckt` off) and the sheet freezes it
(`SchreibblattSheet.englishColumnWidth`). The layout keeps it within 22–50% of the table, so a
long German phrase ("jemandem (Dat.) beistehen") gets about 72% of an upright row instead of a
fixed 58%. Sheets from before it was measured store 0 and keep `Paper.englishColumnFraction`, so
their ink stays on its rules. On its side a table is half as wide, so upright gives long phrases
the most room; zooming in to write smaller works too.

## Parts · Teile (a deck in chunks)

For writing a whole deck a chunk at a time. The setup screen's **Aufteilen** stepper
(`schreibblatt.partSize`, default 10, 3 up to a page) splits a selection into parts: one sheet per
part, the words shared out evenly (`SchreibblattParts.sizes`: 52 at 10 → 9,9,9,9,8,8, never a stub
of 2). A selection that fits the stepper's size stays one sheet; one bigger than a page is always
split.

- **All parts are made at once**, sharing `SchreibblattSheet.seriesID` (+ `partIndex`,
  `partCount`, `seriesTitle`: the deck's name when the words come from one deck, else the first
  word). Each part is an ordinary sheet (frozen words, its own ink, its own format) titled
  "… · Teil 3 von 5", and names only its own words' decks.
- **The hub lists a set as one row** with its progress ("4 Teile · 24 von 32 Wörtern · weiter mit
  Teil 4"), in Fertig once every part is. It opens `SchreibblattSeriesView`: progress, the next
  part to write, practice offers from the finished parts, every part. Swiping a set away deletes
  every part and its ink, after a confirmation when any part has writing on it.
- **"Weiter" swaps the page in place.** `SchreibblattSheetView` is a host holding the current
  sheet; `SchreibblattSheetPage` is the page, rebuilt per sheet (`.id`). Going on to part 4 never
  stacks part 3's canvas underneath, and Back leads to wherever the set was opened from.
- A blank copy of a part ("Nochmal schreiben") is a sheet on its own, outside the set.

## Karten üben · Practice as flashcards

Fertig opens a checkpoint (`SchreibblattCheckpointSheet`): the words just written as flashcards,
only those, nothing else from their decks. For a part it also offers **the last two parts** and
**everything written so far** (the whole set at the end), and **Weiter: the next part** at the top.
Offers covering the same words collapse into one (`SchreibblattParts.practiceOptions`). Only
finished parts count as written, apart from the one just finished, so a skipped part never joins.

- A sheet's words are `SavedCard` ids (`SchreibblattWord.id`); `DeckStore.practiceSession` fetches
  them in the sheet's order, skips any deleted since (nothing is offered when none is left), runs
  the dictionary check on those cards only, and starts the regular player as a deck mix
  (`isDeckMix`: no pause, each deck credited its share) in **Default** style whatever the app
  default, since an SRS style deals only what is due. The setup screen can still switch.
- A practice set can hold a Goethe-box or other SRS-holder word; `creditDeckMix` skips decks that
  are not `isBrowsableContent`, so their own session clocks don't move.
- The finished banner, the details (iPhone/Mac) and "…" offer it again ("Karten üben…" opens the
  checkpoint's offers for a part). The player is the shell's cover, so the checkpoint acts in its
  `onDismiss`, once it is down.
- "Practice" means `writtenWords`: the words actually on the page (a page-limit prefix).
- **The way on rides with the cards** (`StudySession.onward`, a `StudyOnward`). Practice launched
  from a finished sheet carries "Weiter: Teil N schreiben", or "Abschließen" when no part is left.
  The player makes it the main button on its summary (Done steps down to bordered) and, once a
  round has ended, on its start screen too. It only records the choice; the page acts when the
  router's `active` goes nil (the cover is down), the same pattern as `PaperDetailView`.
- **Closing the cards any other way** (×, or Done and then ×) brings the checkpoint back on a
  finished sheet (`practised`: "Karten geübt", going on leads, the offers stay below as "Nochmal
  üben"). A locked page with only a banner was the dead end.
- **Mehr Karten · Add more cards.** Back from the cards, the checkpoint also offers the rest of the
  words' decks (`SchreibblattParts.moreCards`, from every part's `sourceDeckIDs`; review-box decks
  that are not `isBrowsableContent` are left out): "Alle dazu" (the round just practised, then
  every other card of those decks) or "Karten auswählen" (`SchreibblattMoreCardsPicker`: tick
  cards, searchable, grouped by deck when there are several). The words practised always come
  first. So the written words are studied alone first, and the deck joins after. The next time
  back, the round just practised is the base, so adding again offers only what is still left.
- **At the end** (no part left, or a sheet on its own) the checkpoint leads with the last round
  ("Letzte Runde: Alle Teile", or "Karten üben · N words") and offers "Abschließen" beside it. The
  banner and the details offer Abschließen too.

## Abruf · Recall (Deutsch verdecken)

Written-recall Phase 2 (docs/WRITING_RECALL.md), redone to Kyle's approved flow C after 1.7 (10)
("two blank tables per page… double the work"; he couldn't find the answer or Braucht Übung).
Design: `~/.hermes/cache/scratch/kartei-design/DESIGN.md` ▸ C, frames C-1…C-5. The knob is on the
setup screen (shared with Android), `schreibblatt.hideGerman`, off by default, frozen on the sheet.

**The Lösung table** (every Abruf sheet made now, `SchreibblattSheet.recallSeed` ≠ 0):

- **No Vorlage.** Each pass is one table: `Englisch | Deutsch · aus dem Kopf | Lösung | ✓ ✗`, with
  a strip of column headings inside the border and a strip of free paper under it
  (`SchreibblattLayout.Paper.recall`: `hasVorlage` false, `columnHeaderHeight` 14, `stripHeight`
  26, `hintHeight` 44 under the header for the help, a 46 pt marks column, the Lösung 26% of the
  table, the English measured and held to 20–32%; the handwritten German gets the rest). The
  English is always printed. Three passes of five fit an upright A4 page.
- **A new order each pass.** Pass 1 keeps the order the words were picked in; every later pass is
  shuffled (`SchreibblattRecall.passOrders`, SplitMix64 from the frozen seed, never the same order
  as the pass before) and says "neue Reihenfolge · new order" beside its label. Each row carries
  its word (`Row.word`); marks are keyed by pass and word, never by place. The seed is frozen,
  so the layout rebuilds byte for byte (invariant 9); a pinned test fails if the generator moves.
- **On the iPad** (`SchreibblattRecallTable`): the paper is the renderer's as always; what changes
  with each tap is a SwiftUI overlay over the canvas, placed from the canvas's viewport
  (`PencilBoard.viewport`, published every frame of a scroll or zoom once a screen asks,
  `tracksViewport`). Over the canvas rather than in it, so a Pencil tap on a button never reaches
  PencilKit (no dot), and touches anywhere else fall through to the canvas.
  - The Lösung is covered (pale stripes) with an **eye per row**: a peek shows that row's German;
    before anything is written in the row it is pre-marked ✗ (changeable).
  - Under the table: "Write all 5, then show the answers." → "4 of 5 written" with **Tabelle N
    aufdecken** (dark once something is written) → after uncovering, "3 ✓ · 1 ✗ · 1 open. A ✗ goes
    to Braucht Übung." with **Rest richtig** (marks the open rows ✓) (`SchreibblattRecall.status`).
    A table's strip shows once it is touched, and for the next table to uncover.
  - The German appears in the Lösung column beside the ink; ✓ / ✗ per row (tap the chosen one to
    take it back); a ✗ row is tinted pale red. The dock's eye uncovers (or covers again) the
    table being written. The nudge pill ("Tabelle 1 geschafft · Weiter") works as on every sheet.
  - No Spickzettel and no list button: the answer is in the table. A finished sheet keeps what was
    uncovered and marked, without buttons.
- **On paper**: the same table, printed by the same code on every platform
  (`SchreibblattPrint.drawRecallBand/Table/Page` on a `SchreibblattPageCanvas`: Core Graphics on
  the iPad and in the iOS/Mac PDF via `SchreibblattRenderer.CGPageCanvas`, Android's PDF canvas
  there). The Lösung is printed (blue) behind a dashed fold line on its left edge ("hier knicken
  · fold here"), two tick boxes per row, the help ("So geht's", German then English) under the
  header, and a footer saying to mark ✗ words in the app too. On screen the same function draws
  the headings and the help but not the Lösung or the boxes (`print` false).
- **On paper** (iPhone, Mac, Android: `SchreibblattSheetDetails`): unchanged: the words section
  lists the English with the German covered; *Aufdecken · Show the German* uncovers it, with
  ✓ / ✗ per word (paper table 0).
- **The marks** (`SchreibblattRecallMarks`, core): "table:row" → right (table = pass, 1-based;
  paper 0; row = word index), plus `shownTables` and `shownRows` (both optional, so older JSON
  reads), on the sheet as `recallMarksData` (local-only like the ink).
- **Fertig → the checkpoint** leads with the check (`SchreibblattCheckpoint.recall`, a
  `SchreibblattRecall.Summary`): "Abruf fertig · Recall done", "5 words, 3 passes, marked by you.
  Each pass in a new order.", a grid of every word's mark per pass (a "Papier" column for a sheet
  checked on paper), the words going to Braucht Übung by name with their misses, where that is
  ("Neues Blatt ▸ Wörter wählen ▸ Braucht Übung"), how many rows aren't marked, then **Neues
  Abrufblatt: nur diese N** (a new Abruf sheet of the misses, `recallCopy`, "Nochmal: <title>",
  not part of a set), Karten üben and Abschließen. Shared with Android, which offers the same.
- **Where a miss goes**: Braucht Übung in Wörter wählen ranks it (`Reason.recallMisses`, summed over
  sheets, weight 10 per miss up to 5: "missed on recall sheets 2×"). **The flashcard schedule
  moves only in the checkpoint's card practice**, through the player's own rating row; nothing
  here writes a card.
- Nochmal schreiben (a blank copy) keeps Abruf, starts with no marks, and gets a seed of its own:
  the same words in new orders, the Lösung table even when copied from an older sheet.

**Older Abruf sheets** (`recallSeed` 0, made before the Lösung table) keep the layout their ink was
written on: the Vorlage with its German blank, and on the iPad the Spickzettel as the answer
(`SchreibblattRecallDock`: hidden until Aufdecken on the dock shows it for the current table,
"Tabelle N · aufgedeckt", ✓ / ✗ per row; Verdecken, its ×, or another table covers it again).

**Calls made while building it (Kyle wasn't asked; change any):**

1. Pass 1 keeps the picked order; later passes are shuffled and never repeat the pass before.
2. A peek after the row is written only shows the Lösung (no pre-mark); covering a table again keeps
   its marks.
3. Rest richtig marks every open row ✓, written or not (rows may have been written on paper).
4. The strip under a table shows once the table is touched, and for the next table to uncover;
   untouched tables further down stay plain, as in frame C-1.
5. Unmarked rows count for nothing; the checkpoint says how many there are.
6. "Nur diese N" makes a sheet on its own (not a part of the set) with the same knobs, format and
   decks, titled "Nochmal: <title>", and opens it over the finished one.
7. A blank copy of any Abruf sheet, older ones included, is the Lösung table with a new seed.
8. With Abruf on, "Englisch vorgedruckt" is hidden: the English is always printed.
9. The checkpoint shows the grid instead of the writing number for an Abruf sheet on its own; a part
   of a set keeps its part heading and shows the grid under it.
10. On the iPad the Abruf checkpoint is a page sheet, not the form sheet: the grid, the Braucht Übung
    note and the three buttons didn't fit the form sheet. The note sits right above the buttons.
11. The screen's help line sits under the empty header strip (the nav bar names the sheet); the
    ✓ ✗ heading and the tick boxes are on paper only.
12. Phone, Mac and Android keep their details screen for marking (one column, "Papier" in the grid);
    their printed sheet is the new Lösung table.

## Bilder · Pictures

Kyle asked for a picture of the word to come up while he writes it, to tie the word to its
meaning, behind a switch; then for every way of showing it, each a setting, because which one
works best depends on the screen. Four ways, all built (branch `schreibblatt-pictures`):

| Way | What it does | Kind |
|---|---|---|
| **Spickzettel** | the picture of the word to write at the top of the floating crib sheet, with the word beside it; it changes as the pen moves on. Folded, the crib is just the picture and that word | live |
| **Am Rand · Beside the row** | a small picture in the free paper beside the row being written (left of the table first: a right hand rests right of the pen, else right of it), moving down row by row. Never over a table, a table's label or a stroke; where the paper has no room it goes to the Spickzettel | live |
| **Bildspalte · Picture column** | the Vorlage gets a picture cell at the left of each row, drawn by the renderer, so it is on the iPad and in the PDF | frozen on the sheet |
| **Abruf · Hinweis** | on an Abruf sheet the prompt cell shows the picture: Englisch (default) / Bild + Englisch / Nur Bild. A word without a picture keeps its English; the German never shows | frozen on the sheet |

**Settings.** One master switch, then the live preferences, all `@AppStorage` keys, the same in
three places: the setup screen's Bilder section (`SchreibblattPictureOptions`), the gear ▸ Blatt
(`SchreibblattPictureGearRows`) and the picture button in the Spickzettel's title strip
(`SchreibblattPictureMenu`, a menu: one tap to the choices; each submenu names its current value,
"Wo · Where: Automatisch"). On the setup screen each choice keeps its value at the row's end and its
caption wraps beside it.

| Key | Default | Means |
|---|---|---|
| `schreibblatt.pictures` | off | Bilder at all: the live pictures, and whether a new sheet gets the frozen knobs below |
| `schreibblatt.pictureSpot` | `auto` | Wo · Where: Automatisch / Spickzettel / Am Rand / Beides |
| `schreibblatt.pictureSize` | `medium` | Größe · Size: Klein 56 / Mittel 84 / Groß 120 screen points (the same whatever the zoom) |
| `schreibblatt.pictureTiming` | `beforeRow` | Wann · When: Vor der Zeile / Beim Schreiben |
| `schreibblatt.pictureColumn` | off | Bildspalte for the next sheet made (setup screen only) |
| `schreibblatt.recallCue` | `english` | Hinweis for the next Abruf sheet made (setup screen only) |

**Automatisch** is the screen-size rule (`SchreibblattPictureSpot.resolve` +
`SchreibblattLayout.pictureMarginFit`, pure, tested): Am Rand when the free space beside the
current row, in screen points at the current zoom, fits the picture: at its size with 8 pt to spare
on each side, or else **shrunk to fit** with 6 pt to spare, but never below 36 pt
(`SchreibblattPictureSize.floor`); else the Spickzettel. So Automatisch picks Am Rand once even the
36 pt floor fits, and Am Rand chosen by hand uses the same smaller picture; below the floor both
fall back to the Spickzettel. Only the picture shrinks: the sheet's layout (its 40 pt margin) never
changes, so existing sheets look exactly as before. The free space runs from the table's edge to
the next table in that band of rows, or to the edge of the screen (the grey gutter around a page
counts: it is paper-free screen, never ink). It is decided again whenever the view settles
(rotation, full screen, a pinch, Weiter), never mid-scroll, so it cannot flicker.

What that means upright, full screen, the page fitted to its width (the canvas starts 70 pt in,
beside the dock; simulator shots and `amRandShrinksToFitAPageFittedToItsWidthButNeverBelowTheFloor`):

| iPad, upright | canvas | 40 pt margin on screen | Am Rand / Automatisch |
|---|---|---|---|
| Pro 13 | 962 pt | ~65 pt | beside the row, ~52 pt |
| Pro 11 | 764 pt | ~51 pt | beside the row, ~39 pt |
| Air 11 | 750 pt | ~50 pt | beside the row, ~38 pt |
| mini | 686 pt | ~46 pt | Spickzettel (34 pt < 36 pt floor) |

Zoomed out (or a whole page on a wide screen, or landscape) there is room for the chosen size.
Tables side by side (2×2, Endlos nebeneinander, Einzeln beside) only have the outer margins, so it
mostly stays in the crib.

**Wann.** `SchreibblattPictureTiming.row` (pure, tested). *Vor der Zeile* (default): a table not
yet written in shows its first unwritten row; while the pen is in a row, that row; once the pen has
rested 1.2 s after a stroke in a written row, the next row's picture comes, so it is there before
the word is begun. *Beim Schreiben*: the row of the pen's newest stroke, nothing before the first
stroke. The current table is the one the dock counts (`PencilBoard.pages.current`, so Weiter moves
the picture too), else the one under the pen or showing most. "The pen's row" in both is the row
the guardrail below has confirmed, never a single stroke's.

**Which row the pen is in** (`Services/SchreibblattPenRow.swift`, pure, core, tested in
`SchreibblattPenRowTests`; on screen `SchreibblattPenFollower`, one per page, read by the Spickzettel's
mark, its scroll, its picture and the picture beside the row, so they always move together). Kyle on
build 12: writing a g, the row below's picture "flashed" in, in the Spickzettel (picture and text)
too, even while still on the first word. Cause: every one of them took the row under the middle of
one stroke's bounding box, so a single descender (g, j, y, p, a long z or f tail) or a loop below
the line put it in the next row, and everything jumped at once, unanimated. Now two parts:

1. *A stroke's row* (`SchreibblattLayout.penCell(for:)`): the row holding most of the stroke's
   **upper half** (its top to its middle), the upper row on a tie; a flat stroke (a dash) goes by
   its middle. A descender is the lower part of its stroke, so it never pulls the stroke down: a
   letter's tail may be up to three times as long as the part above the line and still count for
   its row. The trade-off: a capital reaching up into the row above by more than a quarter of its
   height counts for the row above; the crossing rule below makes that harmless (it can delay a
   switch by one stroke, never cause one). Strokes under 7 pt both ways (dots) count for no row,
   as before.
2. *The guardrail* (`SchreibblattPenRow`, a state machine; the clock is passed in, the screen wakes it
   at `nextDeadline`): the row changes only when the pen has stayed in the new row for
   **`dwell` = 0.7 s** from its first stroke there. Within that window a stroke back in the old row
   cancels the switch, and so does a stroke that crosses from the new row into the old one (it
   reaches more than `touch` = 3 pt into the current row). Two quick strokes in the new row, or one
   and a rest, switch 0.7 s after the first. Another table (a stroke in it) switches at once;
   Weiter/Zurück drop a switch still waiting in the old table. The very first stroke sets the row
   at once (nothing to protect yet). Dots start or stop nothing, but they do keep the pen "busy"
   for the rest below.

*With Vor der Zeile:* the rest is part of the same state (`rested`): the pen has rested
`SchreibblattPictureTiming.pause` = 1.2 s after its **newest stroke**, of any row. A stroke in the
current row takes it back (the learner is still on that word, or fixing it: its picture returns);
strokes in a row the pen is moving to keep it, so the next row's picture that came during the rest
stays while the move is confirmed, and confirming starts a fresh rest. No double waits: both clocks
run from strokes, never one after the other, and a waiting switch (0.7 s) always settles before a
rest (1.2 s) can end. In practice: finish a word, lift the pen, and the next word's picture comes
1.2 s later; start writing it and the Spickzettel's mark moves 0.7 s after the first stroke while the
picture stays put. Beim Schreiben: the picture changes when the row is confirmed, 0.7 s into the word.

**How pictures change** (`SchreibblattMotion`): a crossfade, the old picture fading out while the
new one fades in, overlapping, 0.4 s ease-in-out (`SchreibblattPenRow.crossfade`). Beside the row,
each row's picture is its own view (`.id` of the row), so it fades out at the old row and in at the
new one, never sliding across the page. In the Spickzettel the picture block (picture, German,
English) crossfades in one place (a ZStack, so the panel does not grow), the marked row's tint and
accent bar fade from row to row, a folded crib's two rows keep their places and crossfade their
words, and the list scrolls to the marked row, animated, only once the guardrail has confirmed it.
Reduce Motion: a plain 0.15 s fade, and the scroll jumps. Nothing is decoded again (the 320 px
thumbnails stay cached) and the tiled paper is never touched.

**Which picture.** `SchreibblattPictureLookup` (main actor): the card's own picture
(`SavedCard.imageFileName`, `CardImageStore`) first, else the newest Bildermappe picture of the word
(`WordArtwork` by `WordArtKey.make`, not in progress), only files that are really on disk
(`SchreibblattPictureSource.choose`, pure). No picture: nothing is shown, no empty box (the margin
and the crib simply show none; a Bildspalte cell stays blank paper). Read only: nothing here
writes a picture, goethe-srs cards included.

**Performance.** `SchreibblattSheetPictures` looks the words up once per sheet (when Bilder is on,
or the paper has picture cells) and decodes thumbnails off the main thread through ImageIO at 320
px (`SchreibblattPictureSet.load`, cached by path in `SchreibblattThumbnailCache`; card and
Bildermappe files get a new name on every redraw, so a path never goes stale). The tiled paper's
`draw`, which runs off the main thread, only draws those `CGImage`s into 28 pt cells; the paper is
replaced once when they arrive (`restyle`, same geometry), and only for a sheet with picture cells.
The live pictures are SwiftUI overlays over the canvas (the margin one placed by
`PencilBoard.viewport` in a `SchreibblattViewportReader`, so only it redraws as the paper moves);
they take no touches. The PDF decodes the same thumbnails when someone shares
(`SchreibblattDocument.pictureSources`).

**Bildspalte geometry** (frozen, `SchreibblattSheet.pictureColumn`): the picture cell is a square
as tall as a row (28 pt) at the left of each Vorlage row, with a ruled line after it, and the
English column is that much wider on *every* table so the columns still line up (the measured
`englishColumnWidth` is unchanged; the layout adds the cell). Writing tables get no cell. Never on a
Lösung table (no Vorlage).

**Abruf Hinweis geometry** (frozen, `SchreibblattSheet.recallCueRaw`): the picture square sits at
the left of the prompt cell. *Bild + Englisch* widens the English column by the square (the English
follows the picture); *Nur Bild* does not widen it (the picture takes the English's place). A word
without a picture prints its English in the whole cell either way
(`SchreibblattLayout.englishTextCell`, which every renderer asks, Android's PDF included). The
picture is the only thing added; the German stays in the covered Lösung.

**Fehlende Bilder machen · Make missing pictures.** The setup screen says how many of the words have
a picture ("4 von 5 Wörtern haben ein Bild"), and offers to draw the missing card pictures through
the app's own deck run (`DeckIllustrationService.launch`, now with `only:` so just these cards, in
the learner's picture source, the background pill and run report as usual), deck by deck
(`SchreibblattPictureMaker`; a stopped run or one stopped on credit or a key stops the rest). Only
after a confirmation that says where they are drawn and, for the cloud, that OpenRouter bills about
1¢ a picture: never by itself. Without a picture source it says where to set one (Settings ▸
Model). Wortschatz (goethe-srs) cards and words whose card is gone are counted but never drawn
("can only get one in Zeichnen ▸ Bildermappe").

**Calls made while building it (Kyle wasn't asked; change any):**

1. The master switch also decides whether a new sheet gets Bildspalte or a Hinweis: with Bilder off,
   no sheet is made with pictures. Sheets already made keep theirs (frozen).
2. Abruf sheets show no live picture (no Spickzettel there; their prompt is the place for it).
   Older Abruf sheets (blank Vorlage) get none either.
3. Am Rand prefers the left of the table (a right hand rests right of the pen) and falls back to
   the right; a stroke where the slot would go moves it to the other side or to the crib.
4. "Vor der Zeile" moves on after the pen rests 1.2 s in a written row
   (`SchreibblattPictureTiming.pause`); a row counts as written by the nudge's rule (a stroke bigger
   than a dot in its German cell).
5. The Spickzettel picture needs the Spickzettel open; with it closed and no room beside the row,
   no picture shows (the setting's caption says so).
6. Sizes: Klein 56, Mittel 84, Groß 120 pt; Am Rand shrinks to fit a narrow margin, down to 36 pt
   (6 pt to spare each side instead of 8). The Bildspalte and Abruf cells are a row's height (28 pt
   on paper, ~8 mm).
7. The Bildspalte has a ruled line after the picture column but no box per picture.
8. The row guardrail waits 0.7 s (`SchreibblattPenRow.dwell`) and crossfades take 0.4 s, after
   Kyle's "a 0.5–1 s guardrail" and "more gradual" on build 12. A stroke's row is its upper half's.

**Android** has none of this yet: the setup screen's Bilder section and the frozen knobs are empty
there (`picturesSection`, `applyPictureKnobs` in its `SchreibblattSetupView+Platform.swift`), its
sheet reads no picture fields (`SchreibblattSheetFacts` defaults: false / "english"), and its PDF
asks `englishTextCell` with no picture, so a sheet looks exactly as before. The pure rules are in
the core (`SchreibblattPictureRules.swift`) for when it does.

**Open questions for Kyle:**

- Which way reads best on your iPad Pro 11 in portrait at Seitenbreite? Automatisch now puts a
  ~39 pt picture in the margin there (the margin picture shrinks to fit, floor 36 pt); is that big
  enough, or would you rather keep the Spickzettel's bigger picture there?
- The iPad mini upright still has no room (34 pt); fine, or should the floor go lower?
- A Spickzettel dragged once keeps its place for good. Want a way back to its own placement
  (say, a double tap on its title strip)?
- "Vor der Zeile": is 1.2 s of rest the right moment for the next picture, or should it wait for the
  pen to land in the next row (that is "Beim Schreiben")?
- The guardrail's 0.7 s: does the Spickzettel's mark (and Beim Schreiben's picture) now come late
  when you really move on, or does a descender still flip it? It is one constant
  (`SchreibblattPenRow.dwell`); 0.5 s or 1 s are a one-line change. And is the 0.4 s crossfade
  gentle enough, or too slow beside the pen?
- Should Bilder off also hide a sheet's frozen Bildspalte on screen (it would still print)?
- Bildspalte in the writing tables too, or only the Vorlage (as now)?
- "Fehlende Bilder machen" draws card pictures in the learner's `CardImageStyle`; or should it draw
  Bildermappe pictures in a `WordArtStyle` instead (then goethe-srs words could get one too)?

## Abschließen · The finish

`SchreibblattCelebration`, a full-screen cover from the page: die Figur cheering beside a gold
trophy, Bauhaus confetti once (circles, squares, triangles, half-discs in red, yellow, blue and
black), a writing number, and Fertig.

- **The scene is the shipped „sich freuen über" verb scene** (`verb3d-freuen_ueber.usdz`: the
  figure with figur.py's `jubel` clip, the trophy as its `subject`, the slab). Nothing new was
  baked: the trophy is tinted gold, everything else takes `FigurScene.defaultTint`, the clip plays
  three times (`repeat(count:)`) and holds its first pose, arms up. Tap it to cheer again.
  Lightweight graphics and Reduce Motion get the scene's still on a light disc, and no confetti.
- **Fertig leaves the flow.** The hub sets `schreibblattLeave` on the word picker it pushes, so a
  sheet made there goes back past Wörter wählen and the setup screen to the hub (it used to land
  on the setup screen). A sheet opened from a list just dismisses back to it. The page leaves in
  the cover's `onDismiss`, not while it is still going down.

## Schreibzahlen · Writing numbers

`SchreibblattStats` (pure, `SchreibblattStatsTests`), shown one at a time by
`SchreibblattStatCard` on the checkpoint and, bigger, on the finish screen. Each appearance shows
the next in turn (`schreibblatt.lastStat`), a tap shows another.

| Kind | Counts | From |
|---|---|---|
| `lastHour` | words on sheets first finished in the last hour | sheets (`loggedAt`) |
| `byHand` | words × passes, every logged sheet | sheets |
| `streak` | days in a row with sheet words, back from today or yesterday (2+) | `StudyDay` |
| `total`, `week`, `today` | `sheetWordsWritten` summed | `StudyDay` |
| `topWord` | the word on the most sheets (2+) | sheets |
| `distinct`, `sheets`, `strokes` | different words, sheets finished, pen strokes | sheets |

`StudyDay` syncs, so total, week, today and the streak include another device's sheets; the sheets
are local, so the rest are this device's. A zero is left out rather than shown.

## Weiter und Zurück · From table to table

The wrist guard stays on while writing, so moving on never needs a finger to scroll. The
navigator is `SchreibblattNextTableButton.swift`; which table is current, which is written and
where a scroll snaps are pure (`Services/SchreibblattTableNav.swift`, `SchreibblattTableNavTests`).

- **Zurück and Weiter on the dock**, with "2/5" between them (`PencilBoard.pages`, offered by the
  screen; a screen without pages shows none). Weiter brings the next pass in at the learner's
  zoom (`PencilBoard.reveal`, the table's label 20 pt under the top of the screen, sideways only
  when it is not all in view), across page breaks and columns; on an Einzeln sheet its page comes
  to the middle. The current table is the one under the pen's newest stroke while that stroke is
  on screen, else the one showing most of itself; the one just revealed counts until the pen
  writes, since a sliver of the one before (and its stroke) can still show above. The gear's
  Leiste · Dock ▸ "Zurück und Weiter" hides them for a small screen (`PencilPrefs.pageButtons`).
- **Squeeze → Nächste Tabelle** (Apple Pencil Pro): a squeeze action (`PencilPrefs.Action.nextTable`),
  never the default, listed only on a screen with tables. On the last table it says so.
- **The nudge**: once every row of a table is written, a pill offers the next one ("Tabelle 3
  geschafft · Weiter"), and after the last "Alle Tabellen geschrieben · Fertig" (inline; full
  screen just says so for three seconds). A row is written when a stroke bigger than a dot
  (`dotSize`, 7 pt) has its middle in the German cell, and the English cell too when the English
  is not printed (`writtenRows`). The pill goes when tapped, when the pen writes in another table,
  when the table scrolls away, or when erasing takes a row back. A sheet reopened on a written
  table offers it at once. It never shows before a table is done: the old "Nächste Tabelle" pill
  showed whenever the guard was on, which read as coming up at random.
- **Einrasten · Snap to tables** (gear ▸ Blatt, `schreibblatt.snap`, off by default): a let-go
  scroll comes to rest at the top of a row of tables, the nearest in the direction it was going
  (`snapOrigin`). Nothing snaps while a table is taller than the screen, or its last rows would be
  out of reach. The surface asks the screen through `PencilSurface.snap` in
  `scrollViewWillEndDragging`; let go without a flick, it animates there itself, since a scroll
  view at rest jumps to a new target.

## Written words · Geschrieben

- **Wörter wählen** shows a pencil and a count on the right of every word already written: how many
  finished sheets it was on (`SchreibblattWortwahlView.writtenCounts`, read once with the cards;
  unfinished sheets and blank parts don't count).
- **The day's log.** A sheet's first Fertig adds its word count to `StudyDay.sheetWordsWritten`
  (synced, a per-device counter like the rest) and stamps `SchreibblattSheet.loggedAt`, so reopening
  and finishing again never counts it twice. It keeps the streak, earns 1 XP a word, counts toward
  the calendar's Items shading, and the day sheet lists each sheet ("8 words by hand, each 5×");
  another device's sheets (sheets don't sync) show as one row from the day's total. No time is
  logged, so the minutes-based Tagesziel doesn't move.

## Invariants

1. **One renderer, two contexts.** `SchreibblattRenderer.draw(_:page:in:)` is the only code that
   draws a sheet. The canvas's ruled view hands it `UIGraphicsGetCurrentContext()`; the PDF writer
   hands it a `CGPDFContext` page. Screen and paper cannot drift, because they are not two
   renderers. Do not add a second drawing path. Abruf's Lösung table is drawn there too (its
   columns through `SchreibblattPrint`'s recall functions, which Android's PDF shares); only what a
   tap changes on the iPad (the cover, the uncovered German, the marks) is an overlay over it.
2. **One coordinate flip, in `SchreibblattPDF` only.** A PDF page is origin-bottom-left; the
   layout is top-left. Both contexts are y-down by the time the renderer sees them.
3. **Sheet space.** Every rect is measured from the top-left of one continuous space holding all
   pages stacked with `pageGap` between them. That is the canvas's content space directly; the PDF
   subtracts `pageOrigin(page)`. `pageGap` is nonzero for *both* — zeroing it for the PDF would
   mean two sets of numbers.
4. **The Vorlage is not a repetition**, and it is reprinted at the top of every page, so the word
   being copied is never scrolled away.
5. **A table never splits across a page break.** The knobs are clamped to
   `maxWordCount` / `maxRepetitions` instead; the layout has no failure mode.
6. **A lens is a permutation, not a filter.** All four lenses return the same set in a different
   order, so a ticked word cannot vanish by switching lens. Search narrows the visible rows, never
   the selection.
7. **The ranking is a sort, not a cutoff.** Every card is in the Braucht-Übung list, carrying its
   reasons and their counts. There is no threshold, so there is nothing to calibrate.
8. **Ink lives on disk and is local-only.** Sheets do not sync; they stay on the device that made
   them. `SchreibblattSheet` is in `AppSchema.models` but not in `SyncRegistry`.
9. **A sheet's words and knobs are frozen** (the orientation and the measured English column
   included). A blank sheet may still turn (`SchreibblattSheetView.turn`); a written one is offered
   a blank copy the other way up instead. The layout must rebuild byte for byte or the ink
   sits on the wrong rules.
10. **Pictures are additive and never touch the ink.** `pictureColumn` and `recallCueRaw` default to
   nothing, so every sheet made before them lays out byte for byte as before
   (`SchreibblattPictureTests.sheetsWithoutPicturesLayOutByteForByteAsBefore`). A live picture is an
   overlay that never covers a table, its label or a stroke (`pictureMarginFit`), and no picture is
   ever decoded per tile. A picture never shows the German.

## Files

| File | Role |
|---|---|
| `Services/SchreibblattLayout.swift` | the pure geometry + `SchreibblattWord` |
| `Services/SchreibblattRenderer.swift` | the one draw function, shrink-to-fit, ink |
| `Services/SchreibblattPDF.swift` | the PDF context + `SchreibblattDocument` |
| `Services/SchreibblattInkStore.swift` | ink bytes in `Application Support/Schreibblatt` |
| `Services/SchreibblattPractice.swift` | the card snapshot, the four lenses, the ranking |
| `Models/SchreibblattSheet.swift` | the local-only SwiftData model |
| `Features/Home/SchreibblattTile.swift` | the third wide Home tile |
| `Features/Schreibblatt/SchreibblattHubView.swift` | saved sheets + Neues Blatt |
| `Features/Schreibblatt/SchreibblattWortwahlView.swift` | the selection screen |
| `Features/Schreibblatt/SchreibblattSetupView.swift` | the knobs, Aufteilen (parts), making the sheet or the set |
| `Features/Schreibblatt/SchreibblattSheetView.swift` | the host (swaps parts in place) + the page: canvas on iPad, details + Share elsewhere; the "…" menu; full screen; Fertig → checkpoint |
| `Features/Schreibblatt/SchreibblattCheckpointSheet.swift` | what Fertig opens, and what the cards come back to: practice offers, progress, a writing number, the next part or the last round and Abschließen |
| `Features/Schreibblatt/SchreibblattCelebration.swift` | the finish screen (`SchreibblattJubelScene`, `BauhausConfetti`) and `SchreibblattStatCard` |
| `Features/Schreibblatt/SchreibblattNextTableButton.swift` | Zurück/Weiter on the dock and the nudge after a written table |
| `Services/SchreibblattTableNav.swift` | the current and next writing table, written rows, snapping, Einzeln pages; pure |
| `Services/SchreibblattStats.swift` (+ `Features/Schreibblatt/SchreibblattStats+Store.swift`) | the writing numbers and their turn; reading them from the store |
| `Features/Schreibblatt/SchreibblattSeriesView.swift` | a set of parts: progress, next part, practice, every part |
| `Services/SchreibblattParts.swift` | the pure splitting, the practice offers, the next part |
| `Features/Schreibblatt/SchreibblattCribSheet.swift` | the Spickzettel: the floating word table that follows the pen; on an Abruf sheet the uncovered table with ✓ / ✗ |
| `Services/SchreibblattCribPlacement.swift` | the Spickzettel's own place before it is dragged, pure: free room over no table, else the corner covering least |
| `Features/Schreibblatt/SchreibblattRecallTable.swift` | Abruf's Lösung table on the iPad: the overlay (covered Lösung, row eyes, ✓/✗, the strip under each table), the dock's eye, saving the marks |
| `Features/Schreibblatt/SchreibblattRecallDock.swift` | older Abruf sheets on the iPad: Aufdecken on the dock, the covered Spickzettel; also routes a sheet to its crib (`schreibblattCrib(for:)`) |
| `Services/SchreibblattRecall.swift` | Abruf (core): the pass orders, marks (uncovered tables and rows, peeks, Rest richtig), the line under a table, the checkpoint's summary, misses as Braucht-Übung stats |
| `Features/Schreibblatt/SchreibblattCanvas.swift` | `SchreibblattPaper` (the ruled pages as a `PencilPaper`), the thin wrapper over `PencilSurface`, + Mac stub |
| `Features/Shared/Pencil/` | the Pencil controls every drawing screen shares (below) |
| `Features/Shared/Pencil/Surface/` | the Pencil surface: `PencilPaper`, `PencilSurface`, `PencilPad`, `PencilFullScreen`, `PencilFit` (below) |
| `App/NavBarVisibility.swift` | drawing mode: a Pencil page takes the tab bar away (`hidesNavBar()`) |
| `Features/Schreibblatt/SchreibblattDebug.swift` | launch arguments, seeder, self-verifiers |
| `Services/SchreibblattPictureRules.swift` | Bilder, pure (core): the keys, `SchreibblattRecallCue`, the spot rule, the timing rule, the margin slot (and its shrink to fit), which file |
| `Services/SchreibblattPictures.swift` | Bilder on Apple platforms: `SchreibblattPictureSet` (thumbnails, decoded off-main, cached), `SchreibblattPictureLookup` (card picture, else Bildermappe; the setup screen's count and what can be drawn) |
| `Features/Schreibblatt/SchreibblattPictureOverlay.swift` | Bilder on the iPad: `SchreibblattSheetPictures`, `.schreibblattLivePictures` (which row, where, the margin picture), the Spickzettel's picture menu, the gear's rows |
| `Services/SchreibblattPenRow.swift` | which row the pen is in, pure (core): a stroke's row (its upper half), the 0.7 s guardrail and Vor der Zeile's rest, the crossfade constants |
| `Features/Schreibblatt/SchreibblattPenFollower.swift` | the guardrail on screen: one per page, fed by `.schreibblattFollowPen`, read by the Spickzettel and the live pictures; `SchreibblattMotion` (the crossfade, Reduce Motion) |
| `Features/Schreibblatt/SchreibblattDebugStrokes.swift` | DEBUG: `-schreibblatt.debugStrokes 1`, a scripted run of strokes to watch the guardrail and the crossfades |
| `Features/Schreibblatt/SchreibblattPictureOptions.swift` | Bilder on the setup screen: the switch, Wo/Größe/Wann, Bildspalte or Hinweis, the count, Fehlende Bilder machen (`SchreibblattPictureMaker`) |

## Platforms

PencilKit is split, which decides the whole shape:

| | iOS | macOS |
|---|---|---|
| `PKCanvasView`, `PKToolPicker` | yes | **no** (`TARGET_OS_IPHONE` only) |
| `PKDrawing`, `PKStroke` | yes | yes |
| `PKDrawing.image(from:scale:)` | `UIImage` | `NSImage` |

So the Mac cannot author a sheet but *can* render one's ink into a PDF — which is why the PDF
writer is Core Graphics + Core Text rather than `UIGraphicsPDFRenderer` (UIKit-only, and
`MacCompat` has no PDF-context stand-in). The tile and screens exist on every device; only the
canvas is gated, on `ThisDevice.kind == .iPad` — this is about a physical page and a pencil, not
window width.

## Choosing the words

One list of every `SavedCard` on the device, four lenses over the same selection:

| Lens | Order |
|---|---|
| `Neu` | newest first — **a proxy**: `SavedCard` has no `createdAt`, so this sorts by `(deck.createdAt, sortOrder)`. A real `addedAt` would cost a `SavedCardCodec` change, since cards sync. |
| `Deck` | grouped by deck, newest deck first; the section header toggles a whole deck |
| `A–Z` | alphabetical on the noun, ignoring the article |
| `Braucht Übung` | the ranking: `lapses`, `lastReviewWasCorrect == false`, overdue, `MatchingPairStat.timesMissed`, `ArticleWordStat.timesMissed` |

The three sources key on different things; the only shared key is
`SchreibblattPractice.joinKey` = `ArticleGameService.key(for: bareNoun(german))`.
**`bareNoun` on the matching side is mandatory, not defensive**: `MatchingStats.swift` claims its
`german` is bare, but `MatchingGameView` stores `card.germanWord` verbatim, article and all.
`WortschatzBrowseView.Lookup` gets away without it only because a `GoetheWord` is bare by
construction.

The screen **snapshots the cards once on appear** into value structs. A filtered `@Query` whose
cards are read in `body` re-renders forever once the screen is pushed, and the freeze looks like a
crash; with thousands of cards this is the likeliest screen in the app to hit it.

- **Decks on the rows.** Outside the `Deck` lens every row names its deck in the free space on
  the right (the `Deck` lens heads each group with it instead).
- **The Decks pill** (beside the lenses, when there are two or more decks) narrows the rows to
  the decks ticked in its menu. Like the search, **it narrows the rows, never the selection**: a
  word ticked under another deck stays ticked, and the bar says "N of them not in this view".
- **Alle abwählen** in the bar clears every tick. A new sheet starts from the last sheet's words
  (`schreibblatt.lastSelection`), so this is the quick way to start over.

The hub lists each sheet's decks (`SchreibblattSheet.sourceDeckIDs`, titles read once on appear):
beside the sheet on a wide screen, under it on a narrow one, two at a time with a "+N" that opens
the rest in place. A deck chip, or a pill in the strip above the list, shows only that deck's
sheets. A deck deleted since is left off.

## On screen (iPad)

- **The page fits the screen**, the page's width (default) or the whole page, centred, chosen
  under "…" ▸ Ansicht (`@AppStorage("schreibblatt.fit")`). It refits when the space changes
  (rotation, full screen, the rail changing sides) until the learner pinches; choosing a fit
  refits at once and keeps what was at the top of the screen there.
- **The rules zoom with the ink.** PencilKit zooms only its own ink, so the paper
  (`SchreibblattRulesView`) is scaled by hand as one transform, and `contentSize` is always
  sheet × zoom. It is a `CATiledLayer` (8 levels of detail, bias 3): only the tiles on screen are
  drawn, at the detail the zoom needs, so an endless row is never one bitmap. **Its `draw(_:)` is
  `nonisolated` and runs off the main thread**: the view is immutable (layout, ruling, palette are
  `let`s) and replaced, never mutated, when any of them changes; the renderer is values and Core
  Text only and skips tables outside the tile. `SchreibblattCanvasTests` holds the fit and the zoom.
- **Paper** ("…" ▸ Papier, `@AppStorage("schreibblatt.paper")`, a screen preference, not part of
  a sheet): Weiß, Sepia or Dunkel (`SchreibblattPaperStyle` → `SchreibblattRenderer.Palette`).
  **The canvas's appearance follows the paper, not the app**: light on white and sepia (in Dark
  Mode PencilKit would turn a black pen white, on white), dark on dark paper, where that same pen
  shows white. Strokes keep their light-appearance colour, so a sheet written on dark paper prints
  as dark ink on white. The PDF is always white paper (`drawInk` renders the ink in the light
  appearance too).
- **Drawing mode**: while the sheet is on screen the tab bar steps aside (every Pencil page does,
  see Pencil surface), so nothing under the page can be tapped. The top bar stays.
- **Full screen** (`SchreibblattFullScreen`, on `PencilFullScreenPage`): the sheet without the
  navigation bar either, through the shared hand-off (`PencilHandOff`, below).
- **Spickzettel · Crib sheet** (`SchreibblattCribSheet`): the sheet's words in a small table that
  floats over the page, so the German is never a scroll back to the Vorlage away. On by default
  (`schreibblatt.crib`); the top bar's list button, the full-screen bar's "Spickzettel" and the
  gear show or hide it, and its × closes it. It **follows the pen**: the surface reports each new
  pen stroke's bounds in sheet space (`PencilBoard.lastStroke`), and the row guardrail
  (`SchreibblattPenFollower`, Bilder ▸ Which row the pen is in) decides the row: a stroke counts for
  the row holding most of its upper half, so a descender never moves it, and a new row of the same
  table takes over only after 0.7 s there (another table at once). That row is marked (the tint
  and bar crossfade) and scrolled into view, animated, after the guardrail confirms it.
  Strokes under 7 pt both ways (an umlaut's dots, an i's) never move the mark; highlighter strokes
  and erasing don't either. **Only its title strip drags it**, in global space, so a Pencil near
  it never moves it and dragging never inks the page; where it is let go is kept as a place in
  the free space (`cribX`/`cribY`, 0 to 1), so it stays on screen through rotation and full
  screen. **Until it is first dragged it places itself** (`SchreibblattCribPlacement.origin`, pure,
  tested): where it covers no table (or label, or stroke) at the current fit, nearest the top
  right, when there is such room (beside, between, above or below the tables on screen); else the
  corner that covers least: rows still to write counted by how much of each is covered, Vorlage
  rows at a quarter (the crib shows the same words), and strokes; ties go top right, bottom right,
  top left, bottom left. It is placed again when the fit changes (rotation, full screen, a pinch)
  or the panel outgrows the size it was placed for (a picture comes), never on a plain scroll or
  when it shrinks, so it does not hop while being read. In practice: Querformat 2×2 puts it in the
  free paper under tables 2 and 3 instead of over table 1's ink; an upright page fitted to its
  width has no free room, so it stays top right over the Vorlage's German. A crib dragged once
  (in any build) keeps its place; there is no "back to automatic" yet.
  Folded, it shows the row being written and the next one. A finished sheet hides it.
  **Its rows use plain colours, not `.secondary` or `Divider`**: hierarchical styles over the
  material are drawn vibrant, and inside its scroll view they rendered invisible.
- **"…"**: Seite (turn a blank sheet, or start a blank copy the other way up), Ansicht,
  Nochmal schreiben (a blank copy of the same sheet), Alles löschen (undoable until you leave).
- **Fertig** (every device, so a sheet written on paper can be marked too): stamps
  `SchreibblattSheet.finishedAt` and locks the page. Locked means `PencilBoard.isLocked`: the
  canvas scrolls and zooms, its drawing recognizer is off, undo, redo, clear and squeeze do nothing,
  and the rail steps aside. It then opens the checkpoint (Karten üben, above) and logs the day's
  words. A banner offers "Wieder öffnen" (clears `finishedAt`), "Karten üben", and the way on:
  "Weiter: Teil N" for a part with parts left, else "Abschließen" (the finish). "Nochmal
  schreiben" (a blank copy) stays in "…". The hub lists finished sheets in their own Fertig section. The rail modifier keeps
  the same view structure when locked, so the canvas is never rebuilt (a rebuilt canvas would
  re-read the ink the screen opened with).
- **Share** writes the PDF when someone shares (`SchreibblattDocument` holds the layout and the
  ink file's name), so it carries the ink as it is on disk then, not as it was when the screen
  opened.

## Pencil surface

Every Pencil drawing screen (this sheet, the Deutschkurs slide, whatever drawing exercise comes
next) runs on one engine in `Features/Shared/Pencil/Surface/`. A screen gives it paper; the
engine does the rest.

| | |
|---|---|
| `PencilPaper` | the protocol a screen implements: `sheetSize` (the ink's space), `pageSize` (what "whole page" fits), `fitWidth`, the ink's `appearance`, `gutterColor`, `makeLayers()` (views behind the ink, each at an origin, made fresh), `toSheet`/`toStore` (stored ink ↔ sheet; a worksheet keeps ink in the slide's points), `zoomDidSettle` (sharpen a non-tiled layer) |
| `PencilTiledPaperView` | the `CATiledLayer` base for paper bigger than the screen; `drawPaper` runs **off the main thread**, so subclasses read only `let`s and are replaced, never mutated |
| `PencilSurface` | the engine: container + transparent `PencilCanvasView` + layers; the viewport (offset and zoom, KVO on `contentOffset`) to `PencilBoard.viewport` for a screen that places controls over the paper (`tracksViewport`); fit (`PencilFit`: width or whole page, refit on a new size until a pinch, top line kept), zoom (layers scaled by hand, `contentSize` = sheet × zoom), centring, debounced save to a sink in stored space, `flush()`, board attach/detach and stroke count, `restyle` (same geometry) and `replace` (new geometry; the ink keeps its stored place, undo cleared if it moved) |
| `PencilPad` + `PencilBlankPaper` | the ready-made page for a new exercise: plain or ruled paper (Weiß/Sepia/Dunkel), the dock, drawing mode; the screen keeps the ink (`onSave` hands `Data?`, nil when wiped) and may add gear rows and tips. `WriteItSheet` (Schreib es, below) is the smallest user |
| `PencilFullScreen` | `PencilHandOff` + `.pencilFullScreen` + `PencilFullScreenPage`: take the inline canvas down a beat before the cover opens (it flushes), rebuild it (`token` as its `.id`) when the cover closes, after `onReturn` re-reads anything held in `@State`; the cover's frame is a Done bar over the canvas, no status bar |

**Schreib es · Write it** (`Features/Cards/WriteItSheet.swift`): after a missed flashcard, a
sheet with the word (article included) over a small `PencilPad` page (400 × 336, so fitted to the
sheet's width its lines come out about 40 pt apart) to write it once looking and once with it
covered (Verdecken). iPad only and optional: `CardStudyPrefs.writeAfterMissKey`, on by default,
switched in the deck's start screen, the player's text menu and Settings ▸ Flashcards, none of
which show it on an iPhone or a Mac (`writeAfterMissAvailable`). It opens once per miss as it is
marked (quiz ✗, Leitner Wrong, Anki Didn't know, a wrong gap choice after a beat, the full-screen
card's ✗), before any auto-advance, so it names the missed card. Copying practice like the sheet:
nothing reads the handwriting, nothing is kept, and the rating is already made. Swipe-to-dismiss
is off so a downward stroke can't close it; Done does. Its cover step (`WriteCoverWord`, `WriteCoverButton`) is shared with the Schreiben face's
look–cover–write (docs/WRITING_RECALL.md).

**Drawing mode.** `.pencilRail` also applies `.hidesNavBar()` (iOS): while a Pencil page is up the
shell slides the NavBar off, stops it taking touches, and lets the tabs run to the bottom
(`navBarClearance` is 0 by the flag, since a slid-off bar keeps its last measured top). Holds are
per tab (`shellTab`, set by the shell on each tab's root) because hidden tabs stay mounted, so a
deep link to another tab still finds its bar. Covers and sheets have no `shellTab`, and the
modifier does nothing there.

Each screen's own rows in the "?" sheet come through `.pencilRail(…, tips:)` (`PencilTipRow`), so
the shared tips never describe paper a screen doesn't have.

## Pencil controls

There is no system `PKToolPicker` anywhere: it floats in its own window over the bottom of the app,
tab bar included. Both writing surfaces (this sheet and the Übungen slide, docs/WORKSHEETS.md) use
the shared layer in `Features/Shared/Pencil/` instead, with Procreate's gestures:

| | |
|---|---|
| `PencilCanvasView` | the `PKCanvasView` subclass both wrappers build. The highlighter (`PencilHighlighter`: PencilKit's marker in yellow/green/pink/blue, its own tool beside the pen, so each keeps its colour; the eraser toggle goes back to whichever was in hand; colour and width cycling act on the tool in hand). The pen (`PencilPen`: Kugelschreiber/Füller/Bleistift/Fineliner = PencilKit's pen/fountainPen/pencil/monoline, black/blue/red (+ yellow on dark paper), three widths), bitmap eraser (rubs out only what it passes over; `fixedWidthBitmap`, the kind that takes a size: 16.4–80.4 pt, the plain `bitmap` one ignores a width; sizes in `PencilEraserSize`), squeeze (Pencil Pro) = pen ↔ eraser, two-finger tap = undo, three-finger tap = redo, the wrist guard. **No Pencil double-tap**: tried, dropped after device testing, and left alone |
| `PencilEraseLoop` | circle to erase: an eraser loop around a word removes every stroke mostly inside it |
| `PencilBoard` | the screen's `@State`: tool, pen, prefs, wrist guard, dark paper, lock, can-undo/redo. The canvas attaches in `makeUIView`, detaches in `dismantleUIView`. `perform(_:)` runs a squeeze action (nothing on a locked page); `notice` is the word shown beside the rail for a moment (what a squeeze switched to, the wrist guard changing) |
| `PencilRail` | `.pencilRail(board, accent:) { canvas settings }`: the slim dock in its own strip on one edge (pen, highlighter, eraser, undo, redo, Zurück/Weiter on a screen that offers pages, wrist guard, gear, ?). Upright on the left or right, lying flat along the top or bottom (`PencilRailEdge`); dragged by its handle it follows the finger, turns to match the nearest edge, and settles where it is let go (`pencil.railSide` + `pencil.railPosition`). Only the handle drags, so nothing in the dock or its popovers fights a drag. Tapping the pen, highlighter or eraser in hand opens its picker; the gear opens `PencilSettingsPanel`. Every German label keeps its English beside or under it |
| `PencilPrefs` | the gear's settings, kept for every surface: the squeeze action (`Action`: undo, redo, eraser, next colour, next width, pen picker, Nächste Tabelle (only offered where there are tables), off; default eraser), the wrist guard's scrolling (one or two fingers) and pause (0–1 s, default 0.25), the finger taps. Plus the bar's side, and a screen's own canvas settings under "Blatt" (a Schreibblatt's paper, ruling and fit: `SchreibblattCanvasSettings`) |
| `PencilHelpSheet` | the ? sheet: every gesture, the two eraser ones as loops |

Invariants:

- **Each canvas has its own undo stack**: `undoManager` is overridden, so undo needs no first
  responder and never reaches the window's text-field undo. PencilKit registers strokes and erasures
  there; a loop's erase registers a snapshot of the whole drawing beside them (`replaceDrawing`).
  Assigning `drawing` fires `canvasViewDrawingDidChange`, so undo and loop-erase save like a stroke.
- **The tool always starts on the pen** and is never kept. The pen (`pencil.ink`, `pencil.shade`,
  `pencil.weight`) and the wrist guard (`pencil.wristGuard`) are kept for every surface.
- **No custom brushes, no pressure curve.** PencilKit draws only its own inks and has no API for a
  force curve; thickness is the knob it does have. A Procreate-style brush or curve means our own
  stroke engine.
- **The wrist guard** (the hand button on the rail; on: `.pencilOnly`) keeps a hand off the
  canvas. **One finger does nothing: scrolling and zooming take two** (`panGestureRecognizer
  .minimumNumberOfTouches = 2`, re-asserted in `layoutSubviews` because PencilKit configures its
  own pan; 1 on a locked page, or when the gear sets one-finger scrolling, which only applies with
  the guard on: a finger that writes cannot also scroll). That does not fight the two-finger undo tap: a tap is two fingers
  that lift without moving, a scroll two that move, the same split Procreate makes. On top,
  `PalmGuardRecognizer` swallows a finger touch while the Pencil is down, for the gear's pause
  (default 0.25 s) after it lifts, or when it is bigger than a fingertip (`majorRadius` > 30), and the scroll view's pan and
  pinch and the undo taps all `require(toFail:)` it. **A fingertip is not a hand**: iPads report a
  fingertip pressed flat at up to ~42 pt (`majorRadius` comes in ~10.4 pt steps), so the hand
  threshold is 50; at 30, two fingers scrolling or tapping to undo were swallowed with the guard on (the pinch only exists once zoom is allowed, hence
  `layoutSubviews`). A touch it lets through waits 0.08 s first, since a resting hand lands small
  and spreads. `PencilWatcher` sees Pencil touches without taking them; **nothing may fail it**
  (`canBePrevented` false, simultaneous with everything): PencilKit's drawing recognizer used to
  fail it as a stroke began, so it never heard the Pencil lift, `pencilDown` stayed true, and
  every finger touch after the first stroke was taken for the hand: two-finger scrolling and the
  undo tap did nothing on a device (the simulator has no Pencil, so it never showed). The guard
  also reads the Pencil from the event's own touches (`guards(_:in:)`), which corrects a missed lift. Default: the old
  `pencil.fingerDraws` turned around, else the system's "Only Draw with Apple Pencil"; the first
  Pencil touch turns it on if nobody has chosen. The rule is `PalmGuard.blocks`, tested. Turning
  it on or off (by hand or by itself) shows a note beside the rail for a moment.
- **The Pencil's double-tap is not handled.** A squeeze set to Off in Settings stays off.
- **Circle-to-erase rides on `drawingGestureRecognizer`**, so it sees exactly the eraser's input.
  Its points are `location(in: canvas) / zoomScale`: drawing space is the unzoomed content. Loop
  vs scrub: ≥ 270° total turning, back near the start, real enclosed area (a scrub's cancels out);
  inside is nonzero winding, and a stroke goes when ≥ 70% of its *visible* points are inside (a
  rubbed stroke's `mask` is the part that still shows). The thresholds are a first guess for tuning
  on a device; `PencilEraseLoopTests` pins the synthetic cases.
- **A board only detaches the canvas it holds**: a new page's canvas (`.id(page)`) can be made before
  the old one is torn down.

## Traps already paid for

- **A subview at index 0 of a `PKCanvasView` is invisible** unless the canvas is transparent: its
  internal ink view is opaque when the canvas is, and covers the rules. The canvas is therefore
  `isOpaque = false` inside a container that paints the gutters.
- **Ink must be read before the canvas is made.** `updateUIView` deliberately never reassigns
  `canvas.drawing` (that would round-trip the learner's ink through a copy and reset
  `contentSize`), so ink loaded in `onAppear` — which runs *after* `makeUIView` — never arrives
  and a written sheet reopens blank. `SchreibblattSheetView` reads it in `init`.
- **`contentSize` is set after `drawing`, never before**: assigning `drawing` resets it. It is also
  re-asserted in `canvasViewDrawingDidChange`, because the canvas grows it to keep stray ink
  reachable — otherwise a sheet silently gains a blank page the first time someone writes past the
  margin.
- **`PKDrawing.bounds` is `.null` when empty**, which poisons arithmetic.
- **`drawingPolicy` is `.anyInput` or `.pencilOnly`, never `.default`**, which is pencil-only when
  no tool picker is visible and makes the simulator a dead sheet. The board sets it from the wrist
  guard: on, only the Pencil draws and one finger scrolls; off, a finger draws and scrolling is
  two-finger.
- (Gone with the tool picker: it showed only for a first responder in a window, so it was shown one
  beat after `makeUIView` and torn down in `dismantleUIView`, or it floated over the next screen.)
- **Never nest `PKCanvasView` in a SwiftUI `ScrollView`** — it *is* a `UIScrollView`.
- `canvasViewDrawingDidChange` fires per stroke *and* again when delayed pressure data lands, so
  saves are debounced ~1.5s and flushed in `dismantleUIView`.

## Testing

`SchreibblattLayoutTests` runs on a round synthetic page so expectations are exact arithmetic;
A4 gets its own section, and Abruf's Lösung table one more (passes per page, columns, ruling,
written rows, Einzeln). Core `SchreibblattRecallTests` pins the pass orders, the Lösung table on
every format, older sheets' layout, the seed on Android's record, peeks and Rest richtig, the
status line and the checkpoint summary; `SchreibblattPDFTests.anAbrufSheetPrintsTheLoesungBehindTheFold`
reads the printed Lösung back, right of the fold, each pass in its order. `SchreibblattPracticeTests` covers the join, the lenses and the ranking
over value structs. `SchreibblattPDFTests` reads real PDF bytes back with PDFKit.
`SchreibblattVerifierTests` runs the two self-verifiers. `SchreibblattPictureTests` covers Bilder: the
spot and timing rules, which file, old sheets unchanged, the picture column and the Abruf prompt in
the layout (and its fallback to the English), the margin slot (room, ink, neighbouring tables, a
row off screen, shrinking to fit an upright page down to the floor), small thumbnails, and the PDF read back as pixels (pictures where the words have
one, plain paper where not, no English beside a Nur-Bild picture). `SchreibblattCribPlacementTests`
covers the Spickzettel's own place (free room first, else the corner over the Vorlage or without
ink; Querformat 2×2 never over table 1's ink). `SchreibblattPenRowTests` covers which row the pen
is in: a g/y/j tail stays in its row, dots and off-table strokes count for none, the 0.7 s switch
(first stroke, two quick strokes, back in the old row, a crossing stroke, another table, Weiter),
and Vor der Zeile through it (the next picture stays while the move is confirmed; the rest runs
from the newest stroke). `SchreibblattPartsTests` covers the split,
the checkpoint offers, the next part and the day counter. `SchreibblattTableNavTests` covers which
table "Nächste Tabelle" brings up; `SchreibblattStatsTests` the writing numbers and their turn.

Two DEBUG self-verifiers exist because the things that matter most cannot be asserted from a
layout: a PDF that opens but is blank or upside down passes everything else. **Mirrored text
extracts perfectly well, so only the reading-order check catches a botched flip.**

| Launch argument | What it does |
|---|---|
| `-schreibblatt.debugOpen hub\|wahl\|setup\|blatt\|fertig\|mehr\|abruf` | opens a screen (one presenting argument per launch); `setup` the setup screen for the five Bilder cards (its Bilder section: add `-schreibblatt.pictures 1`, and `-schreibblatt.hideGerman 1` for the Abruf Hinweis), `fertig` is the finish screen, `mehr` the checkpoint back from the cards with Mehr Karten, `abruf` an Abruf sheet's checkpoint at its full (page sheet) height |
| `-schreibblatt.debugInkImage 1` | the sheet's opening ink also drawn as a picture under the canvas: the iPad Pro 13 (M5) and iPad mini (A20 Pro) simulators on iOS 27.2 draw no PencilKit ink, so screenshots there need it |
| `-schreibblatt.debugNextTable <n>` | with `blatt`: Weiter n times, a second and a half apart, and logs where it went and the dock's count |
| `-schreibblatt.debugArrangement <raw>` | with `debugSeed`: seeds that `SchreibblattArrangement` (`single`, `singleBeside`, `list`, …) |
| `-schreibblatt.debugSeed 1` | a sheet with synthetic ink, so the canvas is reachable without a Pencil |
| `-schreibblatt.debugAbruf 1` | with `debugSeed`: the seeded sheet is an Abruf sheet ("Abrufblatt"): the Lösung table, 3 passes, seed 7, pass 1 written in a handwriting font ("die Stat" and "der Löfel" misspelt on purpose). `-schreibblatt.debugInkRows n` writes only its first n rows (0: none). `-schreibblatt.debugAbrufOld 1`: an older one (blank Vorlage, 5 passes, two words marked on paper) |
| `-schreibblatt.debugRecall uncover\|marked\|peek\|checkpoint` | on an Abruf sheet, after 3 s on the iPad: `uncover` table 1; `marked` also ✓ ✓ ✗ ✓ with one row open; `peek` its last row; `checkpoint` every pass marked as in the design (die Stadt missed once, der Löffel twice), then Fertig and its checkpoint. An older sheet: Aufdecken (+ two marks). On a phone the details open uncovered |
| `-schreibblatt.debugExportPDF 1` | writes the newest sheet's PDF (as Share would) to the app's Documents/`schreibblatt-debug.pdf` |
| `-schreibblatt.debugLandscape 1` | with `debugSeed`: the seeded sheet on its side, two by two |
| `-schreibblatt.debugVerifyPDF 1` | the PDF round trip — **run this on the Mac**, which the test target cannot reach |
| `-schreibblatt.debugVerifyInk 1` | save → read → overwrite in place → orphan sweep → delete |
| `-schreibblatt.debugPictures crib\|margin\|both\|auto\|column\|abruf\|abrufBoth` | with `debugSeed` (+ `debugOpen blatt`): the seeded sheet's words are the cards of a deck „[debug] Schreibblatt-Bilder" (das Haus, der Hund, die Stadt, das Buch, der Löffel), all but das Buch with a picture (an SF Symbol drawn to a 512 px PNG, DEBUG only). The live modes turn Bilder on with that Wo (they write the setting); `column` makes the sheet with the Bildspalte (Wo: Spickzettel); `abruf` an Abruf sheet with Hinweis „Nur Bild", `abrufBoth` „Bild + Englisch". Ink in the first two rows only, so „Vor der Zeile" shows row 3 (die Stadt) |
| `-schreibblatt.debugStrokes 1` | with `debugSeed` + `debugOpen blatt` (+ `debugPictures both`, `debugInkRows 1`): after `-schreibblatt.debugStrokesDelay <s>` (default 4) it writes, stroke by stroke, „Hund" in row 1 and a g whose tail hangs ~23 pt into row 2 (its box's middle is in row 2), a stray dash in row 2 and straight back in row 1, rests (row 2's picture fades in), „Stadt" and a long y in row 2, rests (row 3, das Buch, has no picture: fades out), „Buch" and rests. Logs each stroke with the guardrail's state as `[penrow]` lines (`simctl launch --console-pty`) |
| `-schreibblatt.debugInkRows n` | with `debugSeed`: ink in the first n rows of the first table only (also on an Abruf sheet) |
| `-schreibblatt.debugFullScreen 1` | with `debugOpen blatt`: full screen after 2 s by itself (the debug sheet is a form sheet) |
| `-schreibblatt.debugZoom <factor>` | the canvas zoomed by that factor from the fit after 3 s, as a pinch would (at least the surface's minimum, 0.8 of the fit): the simulator can't pinch or turn, and Am Rand needs room. `0.8` shows it beside the row on every iPad in portrait |
| `-schreibblatt.pictureSpot …`, `-schreibblatt.pictureSize small\|medium\|large`, `-schreibblatt.pictureTiming …`, `-schreibblatt.cribFolded 1`, `-schreibblatt.fit page` | any `@AppStorage` key overrides its setting for one launch |

Unusually for this app the whole feature runs in the simulator: PencilKit takes mouse input as
finger input with `.anyInput`, and nothing loads an MLX model. Still unverified on hardware: real
Pencil behaviour (palm rejection, pressure, squeeze, two- and three-finger taps,
how circle-to-erase feels) and actual printing. The simulator cannot draw a curve, so
circle-to-erase is checked on the iPad.

## Not built yet

- OCR grading. `PhotoOCRService` exists, but handwritten German with umlauts reads unreliably and
  a false "wrong" is worse than no verdict.
- Sync. Travelling means a codec, a `SyncRegistry` entry and the ink through `SyncDocuments`.
- A real `addedAt` on `SavedCard`, which would make `Neu` exact.
- The ~2,800 unreviewed Goethe headwords, which are not `SavedCard` rows and so are not "words on
  your device".
- Letter paper — `paperRaw` is on the model from day one so this needs no migration.
- Attaching a finished sheet to a course as a Deutschkurs handout.
