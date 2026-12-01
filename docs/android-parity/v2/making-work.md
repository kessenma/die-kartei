# Parity audit v2: Making + Work (Schreiben, Schreibblatt, Zeichnen, Deutschkurs, Übungen, Beruf) + infra

Scope: docs pages `features/schreiben/{index,schreiben,schreibblatt,zeichnen}.mdx`,
`features/deutschkurs/{index,uebungen}.mdx`, `features/beruf.mdx` (32 `##` sections), plus the
cross-cutting infrastructure these rooms need. Read-only, from source: iOS = `german-ai-flashcards/`
on `android-port` (HEAD be49f95) and, for the Schreibblatt table navigation, `origin/main`
(3 commits ahead, all Schreibblatt: Zurück/Weiter, nudge pill, Einrasten, Einzeln, Mehr Karten).
Android = `DieKarteiAndroid/Sources/**`. No builds run; "portable" claims about a file come from
reading its imports and the types it uses. They are not compile-checked, so each one is marked
UNVERIFIED.

**Overall: all 32 sections are Missing on Android.** No Android view, store or record touches
journals, sheets, drawings, courses, handouts, worksheets, job postings or résumés. Android Home
offers only Vocabulary/Grammar/Hören/Spiele + Gespräch/Satz prüfen
(`DieKarteiAndroid/Sources/DieKartei/HomeView.swift:34-60`). iOS opens these rooms from
`Features/Home/HomeHubView.swift:148-187` (JobPrep, ClassNotes, Schreibblatt, Zeichnen, Schreiben
tiles). Settings footer: "Not on Android yet: iCloud Sync, Reminders and themes."
(`SettingsView.swift:59`).

iOS size of the area (Swift lines): Schreiben 2.5k, Schreibblatt 3.7k, Zeichnen 3.1k, ClassNotes
(incl. worksheets) 10.1k, JobPrep 4.9k, Shared/Pencil ~3.7k, Queue 1.5k, plus about 40 services.
No iOS screenshots were compared, because no screen in this area exists on Android.

Blocker legend: SwiftData model = needs a `KarteiRecord` twin in `Services/Sync/Core/Records/`
plus a store on `RecordStore` (the step 2–8 pattern). The `SyncKindSpec`s for every synced kind here
already exist (`Services/Sync/Core/SyncKinds.swift:242-300`). Records exist only for decks, chats,
learner, Kasus and study days.

---

## Schreiben & Zeichnen (index)

### Schreiben & Zeichnen › Was jeder Raum braucht · What each room needs
- Android: Missing
- iOS: intro page. Typing needs nothing, Prüfen needs the German tutor, handwriting needs iPad,
  Schreibblatt needs nothing, Zeichnen needs iPad/iPhone, Bildermappe styles need OpenRouter.
- Blocker: none of its own (it's a summary of the three rooms below).
- Next step: once a room ships, give the Android Home the same three entries, and gate them the way
  iOS does (tablet ≈ iPad, `smallestScreenWidthDp ≥ 600`, per `docs/android-parity/stylus.md` §6). S.

## Schreiben · Writing

### Schreiben › Tagebuch · Journal
- Android: Missing
- iOS: the hub has Heute schreiben/Weiterschreiben, Neuer Eintrag, Neuer Aufsatz, Zuletzt and Alle
  Einträge (`Features/Schreiben/SchreibenHubView.swift:34-78`). The timeline is grouped by month with
  a Handwritten badge (`JournalTimelineView.swift:97,123`). The editor has an umlaut strip, DE/EN
  switch and autocorrect off (`JournalTextEditor.swift:7,84`, UIKit). Today nudges "Schreib ein paar
  Zeilen" (`Services/TodayPlanner.swift:360`).
- Blocker: SwiftData model (`JournalEntry`, `Models/JournalEntry.swift`). Core split needed:
  `JournalKind` (:23), `JournalPromptSource` (:56), `WritingCheck`/`WritingSentenceCheck`/
  `WritingScore`/`JournalLookup` (:226-331) into a Foundation file. The editor is UIKit
  (`UITextView` + accessory view), so Android needs a SwiftUI `TextEditor` + umlaut row (whether
  Skip honours autocorrect-off is UNVERIFIED).
- Next step: split the value types → `JournalEntryRecord` (codec `Services/Sync/Codecs/JournalCodecs.swift`
  gives the field list) → hub + timeline + typed editor. M.

### Schreiben › Aufsatz · Essay
- Android: Missing
- iOS: Neuer Aufsatz picker with Vorschlag / Bank / Eigenes Thema / Vom Tutor
  (`JournalPromptPickerView.swift:30-32,239`) and a target "Ziel 60–110" per level
  (`WritingPromptBank.swift:45-52`, :230 picker). 64 bank prompts (`Resources/writing_prompts.json`,
  64 ids).
- Blocker: core split. `WritingPromptBank.swift` is Foundation-only but uses `JournalKind`. The
  data file already ships on Android (`DieKarteiAndroid/Sources/DieKartei/Resources/writing_prompts.json`).
  Vorschlag needs the coach's shaky grammar points (LearnerMemory is on Android). Vom Tutor needs tutor
  (available on Android).
- Next step: after the JournalKind split, link `WritingPromptBank` into the core and port the
  picker. S (on top of Tagebuch).

### Schreiben › Prüfen · Check
- Android: Missing
- iOS: sentence-by-sentence check: fine / fix / "prüfen", Übernehmen · Apply fix, score (essays
  only, computed by the app), one comment, "Edited since the last check."
  (`JournalCheckView.swift:81,126,258`).
- Blocker: core split + needs tutor (which Android has). The engine is already behind a protocol:
  `WritingTutor { prepare(); reply(system:user:maxTokens:) }` (`Services/Schreiben/WritingCheckRunner.swift:28-29`),
  but it sits in a SwiftData file with an MLX adapter (:64). `WritingTutorCheck.swift` (Foundation) needs
  `JournalKind`, `WritingSentenceCheck` and `WorksheetTutorCheck` (from `Services/Worksheet/WorksheetGrader.swift`).
  `WritingSentences`/`WritingDiff` are already in the core.
- Next step: move the runner's flow to the core behind `WritingTutor`, and have `TutorStore` adopt it
  (as it adopts `TutorGenerating`). Split `WorksheetTutorCheck.strayNouns` out, or link WorksheetGrader
  after the worksheet split. M. This is the highest-value item on the page: Android already has a
  tutor and Satz prüfen.

### Schreiben › Mit der Hand · By hand (iPad)
- Android: Missing
- iOS: Eingabe Tastatur/Stift (`JournalEntryView.swift:101`), a ruled PencilKit page, "Handschrift
  lesen" with Vision (`Services/Schreiben/JournalInkReader.swift`), a confirm sheet with unsure lines
  first (`JournalHandwritingSheet.swift:67,79`), Mehr Platz, Lesehilfe (`JournalEntryView.swift:489-494`).
- Blocker: Apple framework (PencilKit, Vision). Needs the KarteiInk module + ML Kit Digital Ink (de).
  Ink format: the PKDrawing binary isn't readable on Android, so it needs the neutral `.kink` format
  (`docs/android-parity/stylus.md` §4).
- Next step: stylus rollout step 4 (after the ink spike). M on top of the spike.

### Schreiben › Nachschlagen · Look up
- Android: Missing
- iOS: ⋯ ▸ Nachschlagen with the offline dictionary, "In den Deck" to the room's writing deck
  (`JournalLookupSheet.swift:44,65`, `Services/Schreiben/JournalDeckStore.swift`).
- Blocker: needs data file (`wiktionary_de.db`, not shipped to Android: v1 says it waits on its
  SQLite validator). `WordInspection`/`WordTokenizer` are already in the core. The writing deck
  needs `CardKind` + user decks, which Android has since step 8.
- Next step: ship the dictionary DB through SkipSQLPlus, then the lookup sheet. S–M.

### Schreiben › Mit dem Coach teilen · Share with the coach
- Android: Missing
- iOS: per-item toggles for Ausrutscher / Nachgeschlagen / Selbstbericht and a "What never travels"
  footer (`JournalCoachShareSheet.swift:115,200,217`). The hand-off is `Services/Schreiben/JournalCoachExport.swift:49,71`
  (SwiftData).
- Blocker: core split (JournalCoachExport's plan builder off `JournalEntry`). The destination exists:
  `LexicalSlip` etc. in core `Models/LearnerMemory.swift:48-82`, and Android has
  `KarteiStore/LearnerMemoryStore.swift` + `CoachNotesView.swift`.
- Next step: port with the journal. S.

## Schreibblatt · Writing sheet

### Schreibblatt › Wörter wählen · Pick the words
- Android: Missing
- iOS: every word from every deck, lenses Neu/Deck/A–Z/Braucht Übung with reasons, written-on
  counts, Decks pill, Alle abwählen (`Features/Schreibblatt/SchreibblattWortwahlView.swift:307`,
  `Services/SchreibblattPractice.swift:214`).
- Blocker: core split. `SchreibblattPractice.swift` is Foundation-only and runs on value structs, but
  uses `ArticleGameService`/`PyramidService` (SwiftData files) and `SchreibblattWord` (in
  `SchreibblattLayout.swift`). The word sources (decks, Wortschatz) exist on Android.
- Next step: split the two service calls behind values and link it. Then the picker. S–M.

### Schreibblatt › Das Blatt · The sheet
- Android: Missing
- iOS: setup with Wiederholungen (default 5, `Models/SchreibblattSheet.swift:38`), Englisch
  vorgedruckt, Heftlinien, Aufteilen (10 per part) (`SchreibblattSetupView.swift:90,99,134`), and Format
  Hochformat/Querformat/Endlos (`SchreibblattFormatPicker.swift:42-44`). Einzeln is on main only.
- Blocker: SwiftData model (`SchreibblattSheet`, local-only: no codec). `RecordStore` has no
  local-only path today (no such flag in `KarteiStore/RecordStore.swift`), so one is needed, or the
  record is kept unsynced by convention. `SchreibblattParts`/`SchreibblattStats` are already in the
  core. `SchreibblattLayout.swift` says it is "CoreGraphics + Foundation, no UIFont" (:12) and uses only
  CGRect/CGSize/CGPoint, which Android's Foundation also has, so a `#if canImport(CoreGraphics)` import
  guard may be enough (UNVERIFIED).
- Next step: link Layout, then a `SchreibblattSheetRecord` (local) and the setup screen. M.

### Schreibblatt › Auf dem iPad · On the iPad
- Android: Missing
- iOS: PencilKit sheet with the wrist guard (`Features/Shared/Pencil/PencilRail.swift:398`) and a
  floating Spickzettel (`SchreibblattCribSheet.swift`). On main only: dock Zurück · 2/5 · Weiter, the
  "Tabelle N geschafft · Weiter" pill, Einrasten (`origin/main: SchreibblattNextTableButton.swift`,
  `SchreibblattSheetView.swift:869`). Paper Weiß/Sepia/Dunkel (`Services/SchreibblattRenderer.swift:371`).
- Blocker: Apple framework (PencilKit) → KarteiInk. `SchreibblattTableNav` (main) depends on
  `PencilBoard`. Merge main first: this worktree lacks the newest table navigation.
- Next step: stylus rollout step 3 (tablet only). M after the spike.

### Schreibblatt › Fertig · Done
- Android: Missing
- iOS: Fertig works on any device. Then Karten üben (just the sheet's words), Mehr Karten (main:
  `SchreibblattCheckpointSheet.swift:235`), Abschließen with die Figur cheering
  (`SchreibblattSheetView.swift:258,271`, `SchreibblattCelebration.swift`, RealityKit).
- Blocker: Apple framework (RealityKit, for the cheer only). Use the still/confetti fallback until
  Kartei3D exists. Practice reuses Android's deck study (`DeckViews.swift`).
- Next step: checkpoint sheet + practice handoff with no 3D. S.

### Schreibblatt › Drucken · Print it
- Android: Missing
- iOS: Share as PDF (PDF mit Heftlinien / ohne Linien) on every device, carrying ink
  (`SchreibblattSheetView.swift:293,297`; `Services/SchreibblattPDF.swift`, `SchreibblattRenderer.swift`:
  CoreGraphics/CoreText/PencilKit/UIKit).
- Blocker: Apple framework (CoreGraphics/CoreText render). Android route: draw the layout rects
  into `android.graphics.pdf.PdfDocument` in a transpiled module. Share goes through the existing
  `DeckFiles.share` + FileProvider (`GermanVoice/DeckFiles.swift:54`, `AndroidManifest.xml` provider).
- Next step: a `SheetPDF` helper next to DeckFiles that takes the shared layout's rects and strings.
  M. **This is the iPhone path on iOS, so phones get the whole room without any ink:** pick → setup →
  PDF → Fertig → cards.

### Schreibblatt › Schreib es · Write it
- Android: Missing
- iOS: on iPad, a missed card opens "Schreib es": write it once looking, Verdecken, write again
  (`Features/Cards/WriteItSheet.swift:57,103`). The toggle is in Settings ▸ Flashcards and on the deck
  start screen (`Features/Settings/CardSettingsView.swift:68`).
- Blocker: Apple framework (PencilKit) → KarteiInk.
- Next step: the first consumer after the ink spike (stylus rollout step 1). Tablet-gated toggle. S.

## Zeichnen · Draw

### Zeichnen › Schnellskizze · Quick Draw
- Android: Missing
- iOS: setup (Coach/Decks/Sets, 5/10/20 words, 20/40/60 s, Recall/Copy, Keep my sketches)
  (`QuickDraw/QuickDrawSetupView.swift:100,103,116`), a run with a ring clock and Aufdecken / Wusste ich
  (`QuickDrawRunView.swift:90,175`), review with Save words as a set (`QuickDrawReviewView.swift:60`).
- Blocker: Apple framework (PencilKit, `ZeichnenCanvas.swift`). SwiftData models (`WordArtwork`,
  `QuickDrawSet`, `WordDrawingStat`). Core split: `QuickDrawSession.swift` (Foundation) needs
  `QuickDrawMode` (`Models/WordArt/WordArtwork.swift:79`) and `ZeichnenWord`
  (`Services/WordArt/ZeichnenCatalog.swift:6`).
- Next step: split those two types out, add WordArt records, build a finger-first canvas on KarteiInk
  (stylus rollout step 2). S–M after the spike.

### Zeichnen › Atelier · Studio
- Android: Missing
- iOS: 7 inks with Deckkraft, a reference layer, Schwarzes Blatt, finishes Raster/Farbraster/Linien/
  Schraffur, Sichern (`Atelier/AtelierView.swift:69,130,161`; `ZeichnenHalftone.swift:28`, CoreImage).
- Blocker: Apple framework (PencilKit brushes, CoreImage halftone).
- Next step: last in the stylus rollout (custom `BrushFamily` textures, an android.graphics port of
  the halftone). L.

### Zeichnen › Malen nach Zahlen · Paint by number
- Android: Missing
- iOS: numbered regions, swatches with German colour names (long-press to hear them), Zeig mir, Wie
  fein Leicht/Mittel/Schwer (`PaintByNumber/PaintByNumberView.swift:166`, `PaintByNumberStartView.swift:84,136`).
- Blocker: Apple framework (CoreGraphics bitmap: `PaintByNumberGenerator.swift` uses CGImage/
  CGContext/CGColorSpace but no app types). It also needs a picture source (an Atelier piece or an
  OpenRouter Malvorlage). `GermanColorName` is in the core. Tap-to-fill needs no ink.
- Next step: give the generator an RGBA-buffer entry point (keep the CGImage wrapper on iOS) → core.
  Decode with `BitmapFactory` on Android. Ships once a picture source exists. M.

### Zeichnen › Bildermappe · Picture folders
- Android: Missing
- iOS: per-word folder of sketches, Atelier pieces, paintings and styled pictures (Skizze, Kontur,
  Anime, Volkskunst, Bauhaus, …, Malvorlage, `Models/WordArt/WordArtStyle.swift:11-22`, in core), Use as
  card picture (`WordArtGalleryView.swift:264`). It syncs via iCloud.
- Blocker: SwiftData model (`WordArtwork`) + files (`Services/WordArt/WordArtStore.swift`,
  UIKit/ImageIO) + pictures infra (OpenRouter account in the Keychain, see below). The Android
  .kartei import says "Card pictures stay on the device that drew them." (`DeckViews.swift:96`), so
  card pictures aren't imported either.
- Next step: after the OpenRouter port. The folder view itself is S once records + a file store exist.

## Deutschkurs · Your German class

### Deutschkurs › Erste Schritte · Getting started
- Android: Missing
- iOS: an intro wizard (kind of class incl. "I'm not taking a class", basics, handouts) that creates
  the real course, then an Erste Schritte checklist that ticks itself off. Its ? menu has How it works
  and Take the tour (`ClassNotes/Guide/ClassNotesIntroView.swift:226,340`, `ClassNotesHubView.swift:127,132`).
- Blocker: SwiftData model (`ClassCourse`).
- Next step: with the course records below. S–M.

### Deutschkurs › Kurse und Stunden · Courses and classes
- Android: Missing
- iOS: courses with dates label entries by week ("Woche 7", `ClassEntryDetailView.swift:81`). An
  entry has grammar pills, topics, new words with "Paste a list" (`ClassEntryEditorView.swift:237`),
  notes and homework. A course has several decks, each with a Wortliste (`ClassCourseDetailView.swift:33`).
  Hausaufgaben across courses (`ClassNotesHubView.swift:447`).
- Blocker: SwiftData models (`ClassCourse`, `ClassEntry`, + `ClassWord` struct in `ClassEntry.swift`).
  Specs are in core (`SyncKinds.swift:259-273`). `Models/ClassLoop.swift` (Foundation) needs the
  models → it needs record-based inputs. Grammar pills → lessons need the Kasus/grammar topic screens
  (partly on Android).
- Next step: `ClassCourseRecord`/`ClassEntryRecord` (parent index = course) → hub, course and entry
  screens, course deck through Android's user decks. M. No AI, no PDF.

### Deutschkurs › Handouts
- Android: Missing
- iOS: handout from PDF (scans read on device), photo, paste, or an in-app text
  (`ClassMaterialImportView.swift`: PhotosUI, UTType). A word-by-word reader with Unbekannte Wörter
  (`ClassMaterialDetailView.swift:385`). Translate the whole text into a sentence-aligned reader
  (`HandoutTranslationReaderView.swift`, `Models/HandoutTranslation.swift:56` NLTokenizer).
- Blocker: SwiftData model (`ClassMaterial`), text intake (PDFKit text layer, Vision OCR), needs tutor
  for double-tap and translation (MLX-only on iOS today, per the docs). `ClassMaterialStore.swift` is
  Foundation-only with no app deps (portable, UNVERIFIED). The NLTokenizer sentence split needs a
  Foundation splitter.
- Next step: paste-text handouts first (no intake module), then PDF/photo once text intake exists. M + intake.

### Deutschkurs › Rund um die Stunde · Around a session
- Android: Missing
- iOS: meeting days → Today offers Vor der Stunde / Nach der Stunde. Bericht für die Lehrerin is a
  German report shared as PDF/text (`ClassCourseDetailView.swift:296-311`; `Loop/TeacherReportView.swift`,
  CoreText). Also Ask my teacher (`AskTeacherSheet.swift:31`), Korrekturen der Lehrerin to course cards
  (`Loop/TeacherCorrectionsSection.swift:84`), Sprechen vorbereiten with a rehearsal chat
  (`Loop/ClassLoopViews.swift:7-11`), and the tutor reading class notes (iOS
  `Features/Settings/ConversationSettingsView.swift:162` "Use my class notes";
  `ClassTutorContext+Prompt.swift` is in core, `ClassTutorContext.swift` is SwiftData).
- Blocker: SwiftData models (course/entry), Today plan (Android's Home has no Today planner beyond
  due cards), PDF render for the report (PdfDocument). The rehearsal chat needs tutor (present).
- Next step: after courses: report as text share (S), Vor/Nach der Stunde (M, needs a Today plan on
  Android), add the Use my class notes toggle to Android `ConversationSettingsView.swift` (S).

## Übungen · Homework from a lesson PDF

### Übungen › Die Hausaufgabe · Pick the pages
- Android: Missing
- iOS: the PDF is parsed into exercise pages, each set In the app / Pencil. "Her answer key was found
  for N Übungen" (`ClassNotes/Worksheet/WorksheetSetupView.swift:214`). Arrives via "Do the exercises
  here" (`ClassMaterialDetailView.swift:240`) or Open in Die Kartei (`IncomingHandoutSheet.swift`).
- Blocker: Apple framework (PDFKit: `Services/Worksheet/WorksheetPDFReader.swift`, `WorksheetDocumentActor.swift`).
  The parser is close to portable: `WorksheetParser.swift` (1,079 lines) uses no app types and only
  CGRect/CGFloat (UNVERIFIED; needs an import guard). That unlocks `WorksheetKeyReader`,
  `LessonWordExtractor` and `WorksheetGrader`. `Models/Worksheet.swift` + `WorksheetReviewPlan` are
  already in the core. The PDF text layer with positions needs pdfium/PDFBox-Android (Android's
  PdfRenderer only rasterises).
- Next step: core split of the worksheet cluster (S, a big unlock). The PDF reader is part of the
  text-intake module (L).

### Übungen › In der App · Answer in the app
- Android: Missing
- iOS: blanks, chips and choices, with a live preview "Wie sie es bekommt" (`WorksheetView.swift:232`,
  `WorksheetItemsView.swift`). Answers sync blank by blank.
- Blocker: SwiftData model (`ClassMaterial.worksheetAnswersData`), PDFKit for the preview
  (PdfRenderer bitmap + overlay would do).
- Next step: after the parser split + intake. M.

### Übungen › Mit dem Pencil · On the slide
- Android: Missing
- iOS: ink on her slide with a rail, Notizrand, and Lösungen in green (`WorksheetView.swift:534`,
  `WorksheetCanvas.swift`, PencilKit).
- Blocker: Apple framework (PencilKit) → KarteiInk + the PdfRenderer slide.
- Next step: stylus rollout step 5. L.

### Übungen › Prüfen · Check
- Android: Missing
- iOS: ✓ ? ✗ per answer, citing the source (teacher's key, article rules, tutor), with a Fix and
  re-check. The share includes marks only "With the check marks" (`WorksheetCheckView.swift:66,395`,
  `WorksheetView.swift:412`). Handwriting is read with Vision (`WorksheetInkReader.swift`,
  `InkLetterReading.swift`).
- Blocker: core split (`WorksheetGrader`, see above); needs tutor for the remainder (present);
  Vision → ML Kit for ink answers.
- Next step: grader into the core with the parser (typed answers first). S–M.

### Übungen › Teilen und wiederholen · Share and redo
- Android: Missing
- iOS: share only the worked pages as a PDF (her slides + answers + ink, `Services/Worksheet/WorksheetExport.swift`,
  PDFKit), Mark as sent (`WorksheetView.swift:436`), redo the next day and a week later
  (`WorksheetRedoView.swift`, plan in core `WorksheetReviewPlan.swift`), and Wörter → course deck
  (`WorksheetWordsSheet.swift`).
- Blocker: Apple framework (PDFKit writing onto an existing PDF: Android needs pdfium/PDFBox to
  stamp text onto her pages; PdfDocument can only re-draw rasterised pages).
- Next step: the redo + Wörter parts first (S once parsed). Export after the PDF library choice (M).

### Übungen › Her material stays yours
- Android: Missing (nothing to keep yet)
- iOS: the PDF stays on device / own iCloud. Reading, handwriting and the check are all on-device.
- Blocker: none (a policy). On Android, Auto Backup today includes only `kartei.sqlite(-wal)` +
  `defaults.xml` (`Android/app/src/main/res/xml/data_extraction_rules.xml`), so handout files would
  not back up.
- Next step: decide whether handout/ink files join the backup rules (watch the 25 MB quota). S.

## Beruf · Job prep

### Beruf › Eine Anzeige lesen · Study a job ad
- Android: Missing
- iOS: import from a link (web clipper where you tap sections, page snapshot), PDF, paste, or an
  interview chat (`JobPrep/JobPostingImportView.swift:274,319,345,528`). Text · PDF · Seite surfaces
  (`JobPostingWebSurface.swift` WebKit, `JobPostingPDFSurface.swift` PDFKit), dotted Formeln and
  "Your decks cover N%" (`JobPostingDetailView.swift:545,564`). Double-tap translate needs tutor.
- Blocker: SwiftData model (`JobPosting`; spec at `SyncKinds.swift:242`). Apple framework (WebKit,
  PDFKit). The scripts (`JobPostingScripts`, `JobReadingScripts`, `JobPostingCapture`) are already in
  core. `JobPostingSnapshotStore.swift` has no app deps (UNVERIFIED portable). No WebView package in
  `DieKarteiAndroid/Package.swift` (skip-web not a dependency).
- Next step: paste-text postings + text surface + Formeln (`JobAdGlossary`, see Häufige Wörter) first. M.
  Link/clipper later (skip-web or an Android WebView bridge, M). PDF with text intake.

### Beruf › Sammeln · Collect
- Android: Missing
- iOS: Collect mode: tap words (washed yellow) into a tray → Add to deck save sheet with a deck
  picker, compound split, and the ad sentence as the example (`JobPostingDetailView.swift:628`,
  `Vocab/JobVocabBasket.swift`, `Vocab/JobVocabSaveSheet.swift`). Pencil circling on iPad
  (`JobReadingPDFView+Pencil.swift`).
- Blocker: core split (`GermanCompound` → `JobAdGlossary` → `GlossaryEntry` in `Models/StudyStory.swift`,
  a SwiftData file, plus `GlossaryHighlight` in `Features/Stories/StoryGlossaryHighlighter.swift`,
  NaturalLanguage). Android has user decks to save into (step 8). The Pencil part needs KarteiInk.
- Next step: move `GlossaryEntry` to a Foundation file (also unblocks stories), then link JobVocab. S–M.

### Beruf › Häufige Wörter · Word count
- Android: Missing
- iOS: count across ads with Wörter / Wendungen / Formeln tabs, filters (basic words, in my decks,
  Goethe up to a level, "in at least n of m ads"), tick → deck. Bulk import of PDFs/links
  (`Vocab/JobVocabAnalysisView.swift:60-61`, `Vocab/JobPostingBulkImport.swift`).
- Blocker: core split. `JobVocabAnalyzer.swift` imports NaturalLanguage only for `NLTokenizer(unit:
  .sentence)` (:22, :230). `GermanBasicWords`/`GermanStem` are already dependency-free (UNVERIFIED
  portable). `JobVocabCoverage`/`JobVocabDeck` are SwiftData.
- Next step: a Foundation sentence splitter behind `#if canImport(NaturalLanguage)`, link the
  JobVocab cluster, port the analysis view. M.

### Beruf › Vorstellungsgespräch · Interview practice
- Android: Missing (the engine is in the core)
- iOS: a German interview with a recruiter who has read the posting + Kurzprofil, on Apple
  Intelligence or the tutor.
- Blocker: none for the engine. The interview prompts are in core `Services/ConversationPrompts.swift:26-60`
  (`config.mode == .interview`, `jobContext`, `resumeProfile`), and Android runs the same
  `ConversationSession`. But Android's Gespräch setup offers only Freies Gespräch + scenarios
  (`DieKarteiAndroid/Sources/DieKartei/TutorViews.swift:220-254`). Library already has the employer
  pills for interview chats (`LibraryView.swift:79-100`). Needs a posting source (JobPosting record)
  or pasted context. Apple Intelligence doesn't exist on Android, so tutor only.
- Next step: an interview setup with pasted job text (+ round/format pickers) → `config.mode = .interview`.
  S, and it ships before the rest of Job prep.

### Beruf › Lebenslauf · Your résumé
- Android: Missing
- iOS: paste / PDF / photo import, "Write it with the tutor" → Kurzprofil, "Split the facts"
  (`Resume/ResumeView.swift:121,155`). It stays on the device (:64). The recruiter gets the Kurzprofil +
  one fact per question.
- Blocker: SwiftData model (`Resume`, local-only, + `ResumeFact`). `ResumePrompts` is already in core.
  PDF/photo import needs text intake. Needs tutor (present).
- Next step: paste-only Lebenslauf on a local record + the two tutor calls. S–M.

---

## Cross-cutting infrastructure (status today)

| Area | Android today (verified) | Blocker | Next + effort |
| --- | --- | --- | --- |
| **Sync** | Store is sync-shaped: every put goes through `SyncRecordLogic` (`KarteiStore/RecordStore.swift:98-160`). Auto Backup of DB + prefs works (step 9). An iOS test reads Android records (step 10). No transport. | Apple framework (CloudKit) → Google Drive app folder + OAuth project (`docs-site/content/docs/android/sync.mdx` step 3). Records missing for 11 kinds in this area. | Drive transport M + Google Cloud setup; records per feature as they port (S each). |
| **Reminders** | None. No `POST_NOTIFICATIONS` in `AndroidManifest.xml`. No notification module. | Apple framework (UserNotifications, `Services/LocalNotificationService.swift`). `PracticeReminderService.swift:105` reads `StudyDay` via SwiftData, but `reschedule(lastActivity:enabled:checkpoints:)` (:86) is pure input. The last-activity source now exists on Android (`KarteiStore/StudyLog.swift`). | Bridged module (NotificationChannel + WorkManager unique delayed work), ladder logic into the core, Settings ▸ Reminders. S–M. Also serves "download done" banners. |
| **Themes / fonts** | System/Light/Dark picker only (`SettingsView.swift:18`). `Palette.swift` copies the gender/case hexes. No bundled fonts. | `Models/AppTheme.swift` (SwiftUI+UIKit) defines klar/sanft/kritzel/grundform (:23-26) with Apple fonts Noteworthy/Bradley Hand/Marker Felt/Futura (:172-198). | Split the tokens out of UIKit, bundle OFL fonts (Caveat/Patrick Hand, Jost), Klar+Sanft first. M. Kritzel's handwriting look also matters for Schreibblatt/Schreiben. |
| **3D module** | Not in the app: modules are CLlama, DieKartei, DieKarteiCore, GermanVoice, KarteiStore. A GLB export + SceneView spike exists only in `docs/android-parity/tools/glb/`. | RealityKit. In this area only `SchreibblattCelebration.swift` (the Figur cheer). | Use stills/confetti for Abschließen. Kartei3D per v1 phase 4. M–L. |
| **Ink / stylus** | No KarteiInk module. SkipUI `Canvas` is still a stub (`.build/checkouts/skip-ui/.../Graphics/Canvas.swift:148,198` → `fatalError()`). | PencilKit (`Features/Shared/Pencil/*`, ~3.7k lines incl. main's changes). | KarteiInk spike (Jetpack Ink + ComposeView) M, then Write it (S), Quick Draw, Schreibblatt tablet, journal, worksheets, Atelier (`stylus.md` §5). Gates 9 sections here. |
| **Text intake (OCR/PDF/URL)** | Partial plumbing only: a system document picker (`*/*`) + `content://` byte reading + share via FileProvider (`GermanVoice/DeckFiles.swift:26-54`, `Android/app/src/main/kotlin/Main.kt:60,70`). The VIEW intent filter accepts only octet-stream/json (manifest). No text extraction. | Vision (`PhotoOCRService.swift`), PDFKit (`PDFTextExtractor.swift`, `WorksheetPDFReader.swift`), WebKit (clipper). | One `TextIntake` module: ML Kit text recognition (photo), pdfium/PDFBox-Android (text layer with positions: worksheets need boxes), URL fetch + readability. Add `application/pdf` + `image/*` to the VIEW filter. L. Gates handouts, worksheets, job PDF/link, Lebenslauf PDF/photo, DocumentDeck, Paper. |
| **Overnight queue** | None. | BackgroundTasks + SwiftData (`BatchQueueService.swift`, `Models/BatchJob.swift`). Its jobs (AI deck generation, stories, pictures) don't exist on Android yet. | WorkManager foreground work after those features exist. M, last. |
| **Pictures** | None. The .kartei import drops pictures ("Card pictures stay on the device that drew them.", `DeckViews.swift:96`). `CloudImageModel`/`WordArtStyle`/`WordArtKey` are in the core. | `Services/Cloud/OpenRouterClient.swift` (Foundation+CryptoKit, portable via swift-crypto, UNVERIFIED). `OpenRouterAccount.swift`/`KeychainItem.swift` need the Keychain → Android Keystore/EncryptedSharedPreferences. The OAuth PKCE redirect needs Custom Tabs + an intent filter. `CloudPictureWriter`/`WordArtStore` are ImageIO/UIKit. On-device diffusion (CoreML) has no Android route. | OpenRouter port M; card picture files in .kartei S once a file store exists. |

### Foundations, in order (for this area)
1. **Merge main** (3 Schreibblatt commits) before any Schreibblatt port. S.
2. **Core splits, no new screens** (each a behaviour-neutral move on main):
   `JournalKind`+writing check structs out of `JournalEntry.swift` → WritingPromptBank,
   WritingTutorCheck. Worksheet cluster (`WorksheetParser` import guard → KeyReader, Grader,
   LessonWordExtractor). `GlossaryEntry` out of `StudyStory.swift` + a sentence splitter → JobVocab.
   `QuickDrawMode`/`ZeichnenWord` out of model files. `SchreibblattLayout` import guard. S–M total.
3. **Records:** JournalEntry, ClassCourse/Entry/Material, JobPosting, WordArtwork/WordDrawingStat/
   QuickDrawSet (synced, specs exist), plus a **local-only record path** for SchreibblattSheet,
   Resume and BatchJob. A sidecar **file store** under `files/` (handouts, snapshots, ink, pictures)
   and a backup-rules decision. M.
4. **Bridged platform modules**, which can run in parallel: notifications (S–M), PDF *writing*
   (PdfDocument, M), text intake (L), KarteiInk spike (M), WebView (M), OpenRouter + Keystore (M).
5. **Look:** theme tokens + fonts (M), so the new rooms aren't built twice.

---

## Changed since v1

- **Sync specs for every kind here landed** (`SyncKinds.swift:242-300`: jobPosting, classCourse/
  Entry/Material, wordArtwork, wordDrawingStat, quickDrawSet, journalEntry; commit 8957350, after
  v1). Records + stores for them: not yet.
- **The data layer v1 named as the blocker is built** (RecordStore, steps 0–10). User decks + card
  results (step 8) give Collect, course decks, the writing deck and Schreibblatt practice somewhere to
  save. The study-day log (step 5) gives reminders their last-activity source. LearnerMemory (step 6)
  gives the journal's coach share a destination.
- **Auto Backup** (sync plan step 2) done (`data_extraction_rules.xml`). Drive (step 3) not started.
- **Tutor on a real phone:** in-app GGUF download (`TutorViews.swift:10-75`), so every "needs tutor"
  item here (Prüfen, Vom Tutor, translation, interview, Lebenslauf) is no longer blocked for real
  users. STT for the tutor (`AndroidSpeechInput.swift`, `GermanVoice/GermanEar.swift`) covers spoken
  interview / Sprechen vorbereiten.
- **`writing_prompts.json` ships on Android** (`Sources/DieKartei/Resources/`). v1 listed it as not
  copied.
- **File plumbing exists:** document picker, `content://` read, FileProvider share (`DeckFiles.swift`),
  the start of text intake and PDF sharing.
- **Interview-chat filtering** (employer pills) is in the Android Library (`LibraryView.swift:79-100`)
  on core `ConversationListFilter`. There's still no way to start an interview.
- **Icons:** 463 symbolsets mean the SF Symbols used by these rooms will render (not checked per
  icon). The a11y bug (labels read the symbol names) will carry into every new screen.
- Unchanged: Schreiben, Schreibblatt, Zeichnen, Deutschkurs, Übungen, Job prep, reminders, themes,
  ink, 3D in-app, text intake, queue, pictures: all still Missing. SkipUI `Canvas` is still a stub.

## UI differences that are cheap to fix

There are no Android screens in this area, so these are the existing screens that touch it:
1. **Gespräch setup has no Interview mode** (`TutorViews.swift:220-254` vs iOS setup + core
   `ConversationPrompts.swift:26-60`). Add a "Vorstellungsgespräch" option with a pasted job text. S.
2. **Settings footer** (`SettingsView.swift:59`) names only iCloud Sync, Reminders and themes. iOS
   users moving over also miss Schreiben, Deutschkurs and Job prep. Name the rooms honestly (no fake
   entries). S.
3. **Settings ▸ Conversation lacks "Use my class notes"** (iOS `ConversationSettingsView.swift:162`).
   Add it with Deutschkurs, not before (it would do nothing). S.
4. **Settings ▸ Flashcards lacks "Write it after a miss"** (iOS `CardSettingsView.swift:68`). Add it
   on tablets with ink, not before. S.
5. **Accessibility labels read symbol names** (observed on the Pixel 9a). Fix it before porting these
   rooms (e.g. a shared `Label`/`accessibilityLabel` rule), or every new hub repeats the bug. S.

## Top gaps by user impact

1. **Schreiben typed (Tagebuch + Aufsatz + Prüfen):** the tutor is already on Android, so this is the
   only missing writing practice that's close. JournalKind split + record + `WritingTutor` into the
   core. M.
2. **Schreibblatt on the phone (pick → setup → PDF → Fertig → Karten üben):** needs no AI and no ink,
   and it's exactly iOS's iPhone flow. Layout import guard, Practice split, local record, PdfDocument
   writer. M.
3. **Interview practice from pasted text:** the engine is in the core, so it only needs a setup screen.
   Then Lebenslauf (paste) and posting reading + Collect + Häufige Wörter. S → M.
4. **Reminders:** a small module, and its data source now exists. S–M.
5. **Deutschkurs courses/entries/homework** (no AI, no PDF), then paste handouts and the teacher
   report. M.
6. **Text intake module** (PDF text with positions, OCR, URL): unlocks handouts, worksheets, job
   PDFs/links and résumé import. L.
7. **KarteiInk spike → Write it → Schreibblatt tablet → journal ink → worksheets → Quick Draw/Atelier:**
   gates 9 sections. M spike, L total.
8. **Themes + fonts:** every new room otherwise looks Material-plain. Kritzel matters for the writing
   rooms. M.
9. **Worksheets (Übungen):** high value for class-takers, but it needs the parser split, text intake and
   PDF stamping. L.
10. **Pictures + Zeichnen** (OpenRouter on Keystore, Bildermappe, Malen nach Zahlen, card pictures in
    .kartei): M–L. Google Drive sync (M + OAuth) ranks alongside it.

UNVERIFIED overall: every "portable after an import guard / split" claim (no cross-compile run); whether
Skip honours `.autocorrectionDisabled()` on `TextEditor`; whether the 463 symbolsets cover every SF
name in these rooms; whether skip-web works under Fuse.
