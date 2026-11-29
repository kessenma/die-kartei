# Android parity audit v2 · LEARNING (cards, Wortschatz, decks, grammar, 3D)

Source read: worktree `die-kartei-android` @ be49f95 (android-port; main is 3 ahead with Schreibblatt work only).
Docs: `docs-site/content/docs/features/karten.mdx`, `features/grammatik/{index,artikel-verben,praepositionen}.mdx`; iOS shots in `public/screens/`.
Paths: **iOS** relative to `german-ai-flashcards/`, **Android** relative to `DieKarteiAndroid/Sources/`. Read-only audit; nothing built or run.
Device notes come from the brief (Pixel 9a). Anything I couldn't confirm in source is marked UNVERIFIED.

---

## karten.mdx

### Karten › Wortschatz · Goethe
- Android: **Partial**
- iOS: one hub for A1–B1 (2,825 words): Fällig heute + Start, "Learn 10 more new words", Paused session/Resume, Heute · Today, Scope chips (levels × word types), the Karteikasten chart, Options, and More (Browse, Vorschau, Perfekt Verbs, Card Matching, Der · Die · Das).
- Differences:
  - No hub. Home ▸ Vocabulary has two rows, "Karteikarten" (opens a session straight away) and "Wortschatz" (a searchable list) (`DieKartei/HomeView.swift:107-121`). iOS has one row, "Wortschatz · Goethe", and Start lives on the hub (`Features/Wortschatz/WortschatzHubView.swift:156,513`).
  - Scope is a single-level segmented picker (`DieKartei/KartenView.swift:27-32`). iOS uses multi-select level chips plus word-type chips (`WortschatzHubView.swift:227-238`). No word-type scope.
  - Missing: the Karteikasten chart (`WortschatzHubView.swift:246-249`), "Learn N more" (`:497`), Paused session/Resume (`:174-182`), Heute · Today (`:211-218`), and the More rows Vorschau, Card Matching and Der · Die · Das (`:337-356`).
  - Options: Android has New per day and Cards per session in Settings ▸ Flashcards (`DieKartei/SettingsView.swift:118-129`). Missing: "Study with" (Anki/Leitner) and Front side (`WortschatzHubView.swift:267-303`).
  - Browse (`DieKartei/WortschatzView.swift`) has no status badges (Neu / fällig / in 5 T. / bekannt, `Features/Wortschatz/GoetheEntryRow.swift:7`), no word-type pill and no word sheet (`WortschatzWordSheet.swift`).
  - Library lists Goethe A1/A2/B1 as decks that open the word list (`DieKartei/LibraryView.swift:16-24`). iOS keeps the Wortschatz box out of the Library (doc). The "1 gelernt on A2 and B1" seen on device is expected: one card per word across levels (`DieKartei/StudyStore.swift:124-129`). With shuffle off (default, `Models/AnkiRound.swift:64-71`) the first new A1 word is „ab“, which is on all three lists, and 57% of A1 words are on all three (checked in the JSON). The per-level "gelernt" label is what misleads.
- Blocker: core split needed: `Services/WortschatzService.swift` (SwiftUI import; status, buckets and today all take `SavedCard`). Make it generic over `SRSCardState`/`CardRecord` and move the colours into an extension. `KarteikastenChart.swift` and `WortschatzScopeChips.swift` are plain SwiftUI.
- Next step + effort: split WortschatzService; build a hub on `StudyStore` with scope chips, chart and Start; add today and Browse badges. **M**

### Karten › Eine Wiederholung · A review
- Android: **Partial**
- iOS: ruled "paper" card that flips. A German noun front hides the article under „der · die · das?“; the back shows the English, the gender-coloured article and a word-type pill. Toolbar: ✕, full screen, pause, text size. Counter "2 / 40" with a timer, ‹ › arrows, four Anki buttons with intervals and the "Only Didn't know counts…" hint. Modes Default/Anki/Leitner, repeat-missed, pause → Continue/Start Fresh.
- Differences:
  - **The article is shown on the front, and the card border is gender-tinted before the flip, so the gender check is lost.** Android: `DieKartei/DeckViews.swift:326-333` (tint and `GenderedWord` regardless of `flipped`). iOS hides it by default (`Features/Cards/CardDeck/CardDeckView.swift:47` `articleQuiz = true`; `Features/Cards/FlashCardView.swift:166-176`).
  - The speaker reads "article + word" on the front (`DeckViews.swift:335`). iOS reads the bare noun while the article is withheld (`FlashCardView.swift:163`).
  - No English-first front (iOS toolbar menu `CardDeckView.swift:339-347`).
  - No flip animation: Android toggles content. iOS uses `rotation3DEffect` (v1: works in SkipUI).
  - No word-type pill (`Features/Cards/CardDeck/CardDeckView+CardContent.swift:95-102`), no Goethe badge, no ruled card style.
  - Counter wording: "Karte N von M" (`KartenView.swift:45`) / "Card N of M" (`DeckViews.swift:171`). iOS: "N / M" plus an elapsed timer (`CardDeckView+CardContent.swift:39-43`).
  - The Wortschatz session has no "Only Didn't know counts as a miss…" hint. User decks have it (`DeckViews.swift:222`).
  - Rating buttons are tinted in Wortschatz (`KartenView.swift:112-119`) but plain in user decks (`DeckViews.swift:227-236`). iOS tints both.
  - Modes: Wortschatz is Anki-only (`KartenView.swift:94`); user decks are Classic/Anki. Leitner falls back to Anki (`DeckViews.swift:244-246`). The comment there says Leitner needs the deck's session count, but iOS's session number is just `quizResults.count` (`Features/Cards/CardDeck/CardDeckView+Leitner.swift:6-10`), which Android already has (`DieKartei/DeckLibrary.swift:47-49`).
  - Label "Classic" (`DeckViews.swift:207-209`). iOS: "Default" (`Models/FlashcardStyle.swift:5`).
  - No pause/resume and no Continue/Start Fresh (`Features/Cards/CardDeck/CardDeckView+Setup.swift:236-258`). No full screen and no text size.
  - No summary screen with Review Missed / Try Again: Wortschatz shows "Fertig für jetzt: N Karten." (`KartenView.swift:57`), decks show "N of M known" (`DeckViews.swift:167`).
  - No Repeat-missed toggle in Settings. The shared default (on) is honoured (`Models/AnkiRound.swift:21-23`).
  - No ‹ › navigation arrows.
  - iPad write-it-after-miss: n/a on Android.
- Blocker: none for article hiding, front side, Leitner and summary. `LeitnerService.swift` takes `SavedCard` (small split). Write-it needs PencilKit (Apple framework).
- Next step + effort: hide article and tint until flip, speak the bare noun (S). Leitner via `results(of:).count` (S). Front side, pause/resume and summary (M).

### Karten › Wortgruppen · Phrase cards
- Android: **Partial**
- iOS: a phrase card shows one word gapped with four choices (`Features/Cards/PhraseGapCardView.swift`). Phrases come from documents, Save phrase (story, job ad, chat) and "Make this sentence a card".
- Differences:
  - Phrases can become cards on Android: Library ▸ Phrase library ▸ Add to flashcards (`DieKartei/PhraseViews.swift:105`, `DeckViews.swift:363-458`, shared `PhraseCards`). They play as normal flip cards: no gap mode, although `Services/PhraseGapPlanner.swift` is already in the core and iOS calls it at `CardDeckView+CardContent.swift:267`.
  - No "Gaps on phrase cards" toggle (`Features/Cards/FlashcardPreviewOptionsView.swift:94`).
  - No "Make this sentence a card".
- Blocker: none for gaps. "Make this sentence a card" needs the tutor.
- Next step + effort: port `PhraseGapCardView` (pure SwiftUI) and wire `PhraseGapPlanner` into `DeckSessionView`. **S**

### Karten › Eigene Decks · Make a deck
- Android: **Missing**
- iOS: Generate Flashcards. Topic field, Surprise me, Browse 100 topics (`Features/Home/HomeView.swift:153,160`), options (word type, count, examples, gender, conjugation), Stop & Keep Cards (`Features/Home/GeneratingFlashcardsView.swift:149`), Keep Which Cards? (`Features/Home/CardSelectionView.swift:70`), dictionary check.
- Blocker: needs tutor. Generation lives in `Services/MLXGenerationService.swift:693` (MLX/FoundationModels): split its prompt and parser into the core and run it on `TutorGenerating` (llama.cpp). The dictionary check needs `wiktionary_de.db` (42 MB, `Services/WiktionaryValidator.swift`, SQLite3 + `Bundle.main`), not shipped to Android. `flashcard_topics.json` is already in Android Resources.
- Next step + effort: core split of the card prompt and parser, then a Create screen on llama.cpp. **L**

### Karten › Aus einem Dokument · From a document
- Android: **Missing**
- iOS: PDF, photo, link or paste → paired word list or highlights → builder with page strip, word-class tags, Only marked rows (✓), Hide repeats (`Features/DocumentDeck/DocumentDeckBuilderView.swift:384,394`), Make the deck; Open the original.
- Blocker: SwiftData + NaturalLanguage (`Services/DocumentDeckService.swift`, `Services/VocabListParser.swift`, whose `WordClass`/`VocabListRow` split is still pending). PDFKit/Vision for import and OCR (Apple frameworks). Translating rows needs the tutor.
- Next step + effort: paste-text word-list pairing first (split `VocabListParser`), PDF/OCR later. **L**

### Karten › Der Deckbildschirm · Deck start
- Android: **Partial** (no start screen. A user deck opens straight into the session; the mode is a toolbar menu)
- iOS: start screen with "N cards ready", dictionary check line (`Features/Cards/CardDeck/CardDeckView+Validation.swift:26`), Study mode Default/Anki/Leitner (`FlashcardPreviewOptionsView.swift:24-28`), See all N words (`:47`), front side (`:53`), Shuffle (`:82`), Gaps on phrase cards (`:94`), Auto-advance (`:117`). Wortliste table with share as PDF/CSV/text (`Features/Cards/DeckWordTableView.swift`).
- Differences: only Classic/Anki in a toolbar menu, locked after the first card (`DeckViews.swift:206-212`). No count screen, no front side, shuffle, phrase gaps or auto-advance controls (shuffle is read from the shared key but has no UI), no Wortliste, no dictionary check, no Open the original.
- Blocker: none for the start screen and options. Dictionary check needs `wiktionary_de.db` on Android (SkipSQLPlus can read it; `WiktionaryValidator` uses `Bundle.main`, so it needs an `AppResources` path). The Wortliste PDF export uses UIKit rendering (UNVERIFIED which API).
- Next step + effort: port `FlashcardPreviewOptionsView` as the deck start (S). Wortliste table without export (S). Dictionary check (M).

### Karten › Bilder · Pictures
- Android: **Missing**
- iOS: Illustrate this deck (`CardDeckView+Setup.swift:181`), picture style, on-device model / OpenRouter / Draw on my Mac (`Features/Cards/CardDeck/MacPictureHandoffRow.swift:78`), Bilder pill.
- Blocker: on-device drawing is Apple frameworks (CoreML/StableDiffusion/MLX, `Services/StoryImageService.swift`). Mac handoff needs iCloud sync. OpenRouter is plain HTTP (`Services/Cloud/OpenRouterClient.swift`), so it could port. `CardRecord.imageFileName` exists (`Services/Sync/Core/Records/DeckRecords.swift:116`), but .kartei import drops pictures (`DieKartei/DeckViews.swift:94-99`).
- Next step + effort: OpenRouter-only pictures on Android with image files beside the DB. **L**

### Karten › Bibliothek · Library
- Android: **Partial**
- iOS: Decks / Chats / Reading / Phrases segments; Mix decks; filter pills (Examples, Verbs, Conjugations); deck rows with type icons, card count, "Last: 12/17 — 70% — 1m 42s", date, ⓘ; swipe Share (.kartei) and Course; .kartei import with Add / Replace my copy / Keep both.
- Differences:
  - One long list with sections instead of segments (`DieKartei/LibraryView.swift:14-65`).
  - Row subtitle "N cards · M due" (`DeckViews.swift:27`). No last score line and no date.
  - No Mix decks (`Features/Library/UnifiedLibraryView.swift:120`), no Course swipe (`:30`), no content-type filter.
  - Import sheet matches iOS wording (`DeckViews.swift:74-137`). Share/Delete swipes are present (`:39-49`).
  - Goethe level rows that iOS doesn't have (see Wortschatz).
- Blocker: none (courses wait on ClassCourse, a SwiftData model).
- Next step + effort: add the last-result line and date to rows (S). Segments (S). Mix decks (M).

### Karten › Batch · Overnight
- Android: **Missing**
- iOS: Batch queue for decks, stories and pictures; Plan It for Me (`Features/Queue/BatchQueueView.swift:178`).
- Blocker: needs tutor, plus Make a deck and Pictures first. Background execution (Android WorkManager) is UNVERIFIED in Skip.
- Next step + effort: after Make a deck. **L**

---

## grammatik/index.mdx (Die vier Fälle)

### Grammatik › Eine Einheit · A unit
- Android: **Missing** (the hub exists only as a flat list)
- iOS: Grammar tab hub: Üben/Fortschritt (`Features/Grammar/Hub/GrammarHubView.swift:111-112`), Weiter · Up next with coach flame (`:181`), Die vier Fälle path ①–⑤ with dots and level (`:277`), Weitere Bereiche (`:365`), Nachschlagen (`:261`), „?“ → Kasus-Check (`:81`). Unit screen: Die Regel, Verstehen, Geschichten, Üben, Deine Runden, Mehr dazu (`Features/Grammar/Topics/KasusUnitView.swift:187,196,233,366`).
- Android today: `DieKartei/GrammatikView.swift:5-33`, titled "Grammatik". Rows: Artikel & Fälle (Kasus-Lektionen, der/die/das, Präpositionen, Die vier Fälle), Lückensätze ×4, Verben (Perfekt). No unit screens.
- Blocker: core split needed. The Kasus value types still live in `Services/Grammar/Kasus/KasusService.swift:36+` (KasusHintLevel, …). `KasusPath`/`KasusConfusion` need rounds, but `KasusRoundRecord` now exists in the core (`Services/Sync/Core/Records/KasusRecords.swift:6`). `Models/Grammar/GrammarArea.swift` is Foundation-only but not in `core_files.txt`.
- Next step + effort: add GrammarArea to the core and restructure the hub like iOS (Üben path rows + Bereiche + Nachschlagen with what exists) (S). Unit screens after the Kasus split (M).

### Grammatik › Verstehen · Understand
- Android: **Partial** (the Lektion only)
- iOS: Lektion sheet. Pager dots, „Lektion · Akkusativ“ with the English role, ? and Done, the kasus3d scene (still, then „Abspielen“) (`Features/Grammar/Topics/KasusLessonView.swift:157,265-313,374`). Rollen, Wer macht was?, Die Probe, Pronomen-Brücke.
- Differences: `DieKartei/KasusLessonsView.swift:114-185` shows the same cards (`KasusLesson.cards`, rich text, check steps, mnemonic) and logs the read (`DieKartei/StudyLog.swift:44`). Missing: the 3D scene or still, dots ("Seite N von M" at `:130` instead), the ? button, the Lektion title prefix. Zurück is a plain button; iOS uses a tinted pill. Reached from a "Kasus-Lektionen" list, not a unit. Missing drills: Rollen, Wer macht was?, Probe, Brücke.
- Blocker: drills need the core split (`KasusService.swift` value types, `Services/Grammar/Kasus/KasusConcepts.swift` imports SwiftData). `kasus_concepts.json` is now on Android. Scene stills (`kasus3d-*-dim.png`) aren't copied.
- Next step + effort: add kasus3d stills to the lesson (S). Concept drills after the split (M).

### Grammatik › Die Geschichte · The story
- Android: **Missing**
- iOS: Lesen → Markieren → Endungen → Ergebnis; 7 bundled stories. Help ladder (Genus-Hilfe A1–A2, Ohne Hilfe B1, `Features/Grammar/Story/KasusStoryView.swift:59`), Sofort/Am Ende, Lösung zeigen (`:487`), ? menu with the table and Kasus-Check (`Features/Grammar/Story/KasusCheckSheet.swift:5`).
- Blocker: core split (`KasusStory.swift`, `KasusMarking.swift`, `KasusStoryBank.swift` are Foundation-only but sit behind the KasusService types). `kasus_stories.json` is copied now. Round storage: `KasusRoundRecord` exists; write it through `RecordStore`.
- Next step + effort: after the split, port KasusStoryView/MarkView/EndingsView. **M–L**

### Grammatik › Üben · Practice
- Android: **Missing** (Lückensätze is the only gap drill, and it isn't Kasus)
- iOS: Schnellrunde, Bau das Wort (3D ending blocks), Blitzrunde, Dativ-Verben, Finde den Fehler (`Models/Grammar/Kasus/KasusRoundStep.swift:31-57`) in `GrammarDrillShell` with case/gender-colour verdicts, never green or red.
- Blocker: core split (the KasusService value types). `EndingBlocksScene` is RealityKit (Apple framework): use `Features/Grammar/EndingBlocks/EndingBlocksFlat.swift` plus `EndingBlocksState.swift` (Foundation, not in the core yet). `gap_choice_items.json` is copied now.
- Next step + effort: the split ANDROID_PORT names, then the shell and Schnellrunde with the Flat blocks. **L**

### Grammatik › Nachschlagen · Look it up
- Android: **Partial**
- iOS: Endungstabelle with Formen/Sinn/Takt lenses (`Features/Grammar/Reference/CaseEndingsView.swift:95-97`), der/ein/kein/mein/dieser, code words rese/nese/mrmn/srsr, tap a cell → 3D build (`:419`). Endungs-Werkstatt. Warum dieser Fall? explainers, Merkhilfen, Kasus-Check, rule sheets.
- Differences: `DieKartei/FaelleView.swift:6-56` shows only the definite-article grid and „Wozu?“ (role and question). Missing: ein-words, the lenses, code words, gender column chips, the +n/+s noun notes, cell → blocks, Werkstatt, explainers (`KasusExplainer.swift` is in the core but has no Android view), Merkhilfen, Kasus-Check.
- Blocker: none for the table, explainers and Kasus-Check text. The 3D cell needs the Flat twin and `EndingBlocksState` in the core. `CaseEndingsView` imports SwiftData (UNVERIFIED for what; likely the hint level).
- Next step + effort: extend FaelleView with ein-words, code words and Flat blocks (S). Explainer list + Kasus-Check sheet (S). Werkstatt (S–M).

### Grammatik › Fortschritt · Progress
- Android: **Missing**
- iOS: Grammatik-Tage (13 weeks), Zeit pro Übung, first tries per case, Verlauf with round detail (`Features/Grammar/Progress/GrammarProgressPane.swift:8-11`). Dein Verwechslungs-Paar card (`Features/Grammar/Hub/KasusConfusionCard.swift:70`).
- Blocker: nothing writes Kasus rounds on Android except lesson reads (`KarteiStore/StudyLog.swift:50`). Grammar drills log study-day counts only (`StudyRound { .grammar }`, `GrammatikView.swift:87`). `Services/Grammar/GrammarProgress.swift` and `KasusConfusion.swift` are Foundation-only, not in the core.
- Next step + effort: after the drills write `KasusRoundRecord`s. **M**

---

## grammatik/artikel-verben.mdx

### Artikel & Verben › Der · Die · Das
- Android: **Partial**
- iOS: setup with Your Progress, Nouns per round 5/10/15/20, Bring back tricky nouns, sources (Goethe A1/A2/B1, Wiktionary Dictionary Shuffle, From Your Coach, Your Decks, Make Your Own Topic) (`Features/Grammar/ArticleGame/ArticleGameSetupView.swift:134-302`). Timed round with personal best (`ArticleGameView.swift:152,441`). Answer in gender colour (`:265-331`). Correct auto-advances (`:372-374`). End list "Worth another look" (`:518`). ? rules sheet.
- Differences: `DieKartei/GrammatikView.swift:83-156`: no setup, a fixed 15 Goethe nouns at the Settings level (`:150-151`), no timer or best, no tricky re-ask, no rules sheet, no Worth another look. Buttons go green/red (`:59-64`) where iOS fills the answer in its gender colour. Every answer needs a Weiter tap (`:137`). A right answer shows "Richtig!" in green, where iOS shows the noun in gender colour. Title "der, die, das" vs "Der · Die · Das". Reachable only from Grammar, not from Spiele or the Wortschatz hub.
- Blocker: ArticleStats is SwiftData (`Models/Grammar/Article/ArticleStats.swift`): needs a record. `Services/Grammar/Article/ArticleGameService.swift` imports SwiftData. Wiktionary source needs `wiktionary_de.db`. Coach source works (CoachMemory exists on Android). Topic source needs the tutor.
- Next step + effort: gender-colour buttons, auto-advance, timer and rules sheet (`ArticleRulesSheet` is portable) (S). Setup + stats record (M).

### Artikel & Verben › Die Tabelle · Fill the table
- Android: **Missing**
- iOS: 16-cell board, drag or tap-to-place, der/die/das or ein/eine, Ganze Tabelle / Zeile für Zeile / Lücken (`Models/Grammar/Kasus/ArticleTableGame.swift:100-102`). Also Die 18 Regeln (`Features/Grammar/Hub/GrammarBereichView.swift:193`) and the Adjektivendungen Lektion.
- Blocker: core split (ArticleTableGame is Foundation-only but runs in the Kasus drill shell). Drag-and-drop is UNVERIFIED in SkipUI; tap-to-place is enough.
- Next step + effort: after the drill shell (M). Die 18 Regeln list from `ArticleRules` (core) (S).

### Artikel & Verben › Verben · Verbs
- Android: **Partial**
- iOS: Reflexive Verben topic: rule, pronoun table, Lektion, two drills (`Features/Grammar/Topics/ReflexivTopicView.swift:11`). 30-second Lektion rows for Perfekt, Modalverben, Präteritum, Futur I, Konjunktiv II (`GrammarLessonSheet`, `GrammarBereichView.swift:53`). Perfekt Verbs in the Wortschatz hub's More: a list with sein/haben filter and search (`Features/PastTense/PastTenseLevelView.swift:55,80`), study as flashcards (`:88-95`), sein-vs-haben guide (`:63-73`).
- Differences: Android has "Perfekt: haben oder sein?" (`GrammatikView.swift:308-371`), a 12-verb multiple-choice quiz that iOS doesn't have, on the Grammar tab. No verb list, filter, search, flashcard study or guide. No Reflexive Verben. No Lektion rows.
- Blocker: Lektion rows: none (`GrammarFocus` + explanation are in the core; `GrammarLessonSheet.swift` is 73 lines of SwiftUI). Reflexive: core split (`ReflexivForms.swift` is in the drill cluster; `ReflexivLesson.swift` is already in the core). Perfekt flashcards: a verb deck as `CardRecord`s on `StudyStore`'s pattern.
- Next step + effort: Lektion rows + SeinHabenGuideView (S). Perfekt list/filter (S). Verb deck (M). Reflexive (M).

### Artikel & Verben › Englisch & Fälle · English and the cases
- Android: **Missing**
- iOS: Welche Frage?, Die englische Falle; Wie viel Hilfe? Leicht/Normal/Frei (`Features/Grammar/Topics/EnglischSetupView.swift:95-111`).
- Blocker: core split (`Services/Grammar/Kasus/EnglishAnchors.swift` needs `KasusConceptPlayable`).
- Next step + effort: with the drill shell. **M**

---

## grammatik/praepositionen.mdx

### Präpositionen › Ort & Zeit · Place and time
- Android: **Partial**
- iOS: Präpositionen hub with Ort & Zeit / Verb + Präposition (`Features/Grammar/Prepositions/PrepositionHubView.swift:60-61`), Your Progress (`:209`), Options (round size, tricky first, Genitiv, hints, pictures, `:239-273`), Kasus Drill ×3 (`:339`), Fill in the Blank (`:366`), Learn & Warm Up: Preposition Cards and Match the Meanings (`:380-412`), ? rules sheet. Drill: progress bar, timer, 1/10, prep3d scene tinted on reveal, WECHSEL pill, Wohin?/Wo? labelled examples, 2×2 case buttons with icons and sub-labels („always dative“). Correct auto-advances, a miss waits for Weiter (`PrepositionCaseGameView.swift:5-8,153-166,228`).
- Differences: Android "Präpositionen: welcher Fall?" = All Prepositions only (28 core, 10 per round, `GrammatikView.swift:228-235`). Missing: the hub, progress/stats, options, Akkusativ or Dativ? and Fixed or Two-Way? variants, Preposition Cards, Match the Meanings, the rules sheet, scene or still, timer and progress bar. Buttons are a single text row coloured green/red after a pick (`GrammatikView.swift:37-65`); iOS keeps case colours. Every answer needs Weiter. Example lines lack the „Wohin? → Akkusativ“ / „Wo? → Dativ“ labels. The data carries them (`PrepositionExample.caseUsed`, `Models/Grammar/Prepositions/Preposition.swift:104-110`), but Android prints only german/english (`GrammatikView.swift:186-191`). The four Fill in the Blank sets show up as top-level "Lückensätze" (`GrammatikView.swift:14-27`) instead of under this hub, with no hints toggle.
- Blocker: `PrepositionStats` is SwiftData (`Models/Grammar/Prepositions/PrepositionStats.swift`), so it needs a record. `PrepositionService.swift` imports SwiftData+SwiftUI (only `+Content` is in the core). 3D: prep3d stills exist (173 `*-dim.png`, none copied); live motion needs GLB + SceneView (spike only, `docs/android-parity/3d-android.md`). Match the Meanings needs Matching (`Features/Matching/MatchingGameView.swift`, SwiftUI + Combine timer).
- Next step + effort: a hub shell that moves Lückensätze under it, the three drill variants, case-colour 2×2 buttons, auto-advance, stills on reveal (S–M). Cards + rules sheet with stills (S). Stats record (M). Matching (S–M).

### Präpositionen › Verb + Präposition · Verbs with prepositions
- Android: **Missing**
- iOS: 42 pairs with verb3d scenes. Lernen (Verb-Karten, Wiederholen SRS, Paare finden) and Üben (Akkusativ oder Dativ?, Lückentext, Die Falle) (`PrepositionHubView.swift:448-532`). Verb-Szenen gallery under In Arbeit (`:618`).
- Blocker: `verb_prepositions.json` and `VerbPreposition.swift` are already in the core. The review queue is in `Services/Grammar/Prepositions/VerbPrepositionService.swift` (SwiftData+SwiftUI): it needs a split plus a record for the review box. Scenes: verb3d stills exist (not copied). Live clips need GLB/SceneView.
- Next step + effort: Verb-Karten with stills (S). Akkusativ oder Dativ? / Lückentext (S–M). Wiederholen SRS on `CardRecord` (M).

---

## 3D scenes on these pages (summary)

| Page surface | iOS | Android | Cheapest path |
|---|---|---|---|
| Kasus Lektion (kasus3d, still → Abspielen) | `KasusLessonView.swift:265-313` | none | ship `kasus3d-*-dim.png` stills |
| Präp drill / cards / rules (prep3d, code-driven motion and tint) | `PrepositionSceneView.swift`, `PrepositionCaseGameView.swift:228` | none | stills (neutral/dat/akk) now; GLB + choreography split later |
| Verb-Karten (verb3d, baked) | `VerbPrepositionCardsView.swift` | none | stills now; baked GLB clips are the easiest live 3D |
| Schnellrunde / Bau das Wort / Endungstabelle / Werkstatt (EndingBlocks, procedural) | `EndingBlocksScene.swift` | none | `EndingBlocksFlat.swift` (no Canvas or TimelineView) |

No stills, GLBs or 3D dependency in the Android tree (grep for prep3d/kasus3d/verb3d/SceneView found nothing; 0 `.glb` in the repo; the GLB/SceneView work is a separate spike app).

---

## Changed since v1

Done or partly done (checked in source):
- **Card progress in the database with iOS ids**: no longer UserDefaults JSON. `StudyStore` on `RecordStore`, one Wortschatz deck, a one-time migration (`DieKartei/StudyStore.swift:28-62`). Wortschatz session plan, new-per-day budget and session cap are the shared rules (`:73-88`, `WortschatzSessionPlan`, `WortschatzPrefs`).
- **Repeat-missed in sessions** via the shared `AnkiRound` (`KartenView.swift:94`, `DeckViews.swift:263`). A finished session saves a `QuizResultRecord` on the deck (`KartenView.swift:101-110`, `DeckViews.swift:285-292`).
- **User decks** (v1 "no user decks"): .kartei import with Add / Replace / Keep both, Share, Delete, a past-results sheet (`DieKartei/DeckLibrary.swift`, `DeckViews.swift:10-137,296-314`).
- **Default ("Classic") ✓/✗ mode** on user decks with a score at the end (`DeckViews.swift:183-191,271-283`). Leitner still missing.
- **Phrases → flashcards** from the phrase library (`DeckViews.swift:363-458`). No gap mode yet.
- **Settings ▸ Flashcards**: new per day and cards per session on iOS's keys, reset per level (`SettingsView.swift:107-160`).
- **Study-day log and streak**: every drill logs rounds the way iOS does (`DieKartei/StudyLog.swift`). Kasus lesson reads are stored as iOS `KasusRoundRecord` rows (`KarteiStore/StudyLog.swift:50`).
- **Data files** v1 listed as missing are now in Android Resources: `kasus_concepts.json`, `kasus_stories.json`, `kasus_triggers.json`, `gap_choice_items.json`, `placement_grammar.json`, `writing_prompts.json`.
- **KasusRound value twin** (`KasusRoundRecord`) is now in the core, so one of the three Kasus blockers is gone.

Not changed: the Kasus value-type split (`KasusService.swift:36`), GrammarArea / EndingBlocksState / WortschatzService not in the core, no 3D stills copied, no Matching, the Präpositionen and der/die/das screens as in v1, article shown on the card front.

---

## UI differences that are cheap to fix (ranked)

1. **Hide the article and gender tint on the card front; speak the bare noun.** `DeckViews.swift:326-335` vs `FlashCardView.swift:163-179`. Today every noun card gives the gender away.
2. **Answer colours: case and gender colours instead of green/red** in der/die/das and Präpositionen (`GrammatikView.swift:59-64`). Fill the answer in its own colour and fade the rest, as `ArticleGameView.swift:312-331` does.
3. **Auto-advance on a correct tap** in der/die/das and Präpositionen (iOS `ArticleGameView.swift:372-374`, `PrepositionCaseGameView.swift:5-8`). Android needs a Weiter tap every time.
4. **Accessibility labels**: the speaker in `StudyCardFace` (`DeckViews.swift:334-339`) reads "speaker.wave.2.fill". Add `.accessibilityLabel("Speak")` and do a pass for other icon-only buttons; iOS labels the prompt "Which article?" (`FlashCardView.swift:179`).
5. **Tint the Anki buttons in user decks** like Wortschatz (`DeckViews.swift:227-236` vs `KartenView.swift:112-119`), and show the "Only Didn't know counts as a miss" hint in Wortschatz too.
6. **"Classic" → "Default"** in the deck style menu (`DeckViews.swift:207-209`; iOS `FlashcardStyle` raw value).
7. **Counter "N / M" with elapsed time** instead of "Karte N von M" / "Card N of M" (`KartenView.swift:45`, `DeckViews.swift:171`); word-type pill under the card.
8. **Library deck rows**: show "Last: c/t — % — time" and the date (`DeckViews.swift:27`); stop calling the Goethe level rows "gelernt" per level, or drop them as iOS does (`LibraryView.swift:116-126`).
9. **Vocabulary room**: one row "Wortschatz · Goethe — A1–B1 word lists · due today · your word box", matching iOS (`HomeView.swift:107-121`); the Grammar tab title „Grammatik · Grammar“ (`GrammatikView.swift:32`).
10. **Lesson pager**: dots instead of "Seite N von M", a tinted Zurück pill, and the „Lektion · <Fall>“ title (`KasusLessonsView.swift:130,164-175`).
11. **Move Lückensätze under Präpositionen ▸ Fill in the Blank**, where all four sets belong (they're all praep-* categories), and the der/die/das title „Der · Die · Das“.

---

## Top gaps by user impact

1. **Kasus path: units, drills, stories, progress.** The core of grammar teaching is still absent. One blocker: the `KasusService.swift` value-type split (the round twin now exists). **L**
2. **The card front gives away the gender** (article and tint shown before the flip). It breaks every noun review. **S**
3. **No Wortschatz hub.** No scope, Karteikasten, today, paused session or status in Browse. Needs the `WortschatzService` split. **M**
4. **Präpositionen depth.** No hub, progress, variants, cards, rules sheet, Verb + Präposition track or scenes, although the data and models are in the core. **M**
5. **Review modes and session flow.** No Leitner (unblocked: session number = results count), no English-first, pause/resume, summary or deck start screen. **S–M**
6. **No way to make a deck on the phone.** No Generate (tutor) and no From a document. Decks only arrive as .kartei files. **L**
7. **3D scenes.** None on Android. The 173 stills would cover the lesson, Präp and verb cards for little work; live motion needs GLB + SceneView. **S** (stills) / **L** (live)
8. **Der · Die · Das setup and stats.** Fixed 15 Goethe nouns, no tricky re-ask, timer, best or Worth another look. **S–M**
9. **Endings reference.** Only the definite table; no ein-words, lenses, blocks, Werkstatt, explainers or Kasus-Check. **S–M**
10. **Phrase-gap cards and Card Matching.** Planner already in the core; Matching is one portable view plus a Combine→Task swap. **S** each
