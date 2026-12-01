# Parity audit v2: Tutor + Skills (Hören, Spiele, Sprechen, Lesen, Tastatur, tutor infrastructure)

Source: worktree `android-port` @ be49f95 (database steps 0–10). iOS refs are `german-ai-flashcards/…` in the same worktree; Android refs are `DieKarteiAndroid/Sources/…`. Docs: `docs-site/content/docs/features/{hoeren,spiele,sprechen,lesen,tastatur}.mdx`. Phone screens compared: Pixel 9a captures from today (`pixel/10–25`) against the iOS docs shots.

Read-only. Nothing was built or run. Claims are from reading source unless marked *(Pixel)* or UNVERIFIED.

**Cross-cutting fact:** every iOS feature tagged `apple-ai` (Gespräch, Stammtisch, Bericht, Phrasen, Papers, keyboard) runs on iOS with **no download**, through Apple Intelligence. On Android the same features need a 1.4–5 GB GGUF tutor first (`TutorStore.available`, `DieKartei/TutorStore.swift:119`). This is a platform difference, not a bug, but it is the first thing a new Android user hits.

---

## Hören (features/hoeren.mdx)

### Hören › Zahlen-Diktat · Numbers, heard once
- Android: **Partial**
- iOS: a hub row opens a setup screen: level, which number kinds (multi-select, none = mix), Alone / In a sentence, Single pass / Study mode, a 5–30 stepper. One play button: a replay is counted. Feedback reads "Nicht ganz", with "You typed …" struck through, the number and its spelling. The summary shows first-pass count, replays and "Was dich erwischt hat" mix-ups.
- Differences:
  - The hub's level picker leads to one row per kind, so each round has a single kind. iOS has a setup with multi-kind, mode and playback pickers and a count stepper (`Features/Hoeren/Zahlen/ZahlenSetupView.swift:44-100`). Android: `DieKartei/HoerenView.swift:16-35`. Android hard-codes `kinds:[kind]`, `.bare`, `count: 10` (`HoerenView.swift:120`).
  - There's no carrier sentence ("In a sentence") mode, no Single-pass/Study choice, and replays aren't counted. Android shows separate "Anhören" and "Langsam" buttons (`HoerenView.swift:58-69`). iOS has one replay circle, the caption "Heard once. Replaying is allowed, and counted.", and a "Langsam · Slow" toggle (`ZahlenDiktatView.swift:122`).
  - Wrong-answer feedback: Android shows "Gehört: 46" in red with the spelling (`HoerenView.swift:77-80`). iOS shows "Nicht ganz" and "You typed X" struck through, with the number big and the spelling in italics (`ZahlenDiktatView.swift:176-195`) *(Pixel 12 vs hoeren-02)*.
  - Android's end is "N von 10 richtig" plus "Neue Runde" (`HoerenView.swift:90-91`). iOS adds first-pass and replay counts, the mix-ups list, the units-before-tens tip and an all-items list (`ZahlenDiktatView.swift:337-392`).
  - The round isn't saved as a `HoerenRound`. Only study time is logged (`StudyRound`, `HoerenView.swift:50`).
  - Labels: Android "Prüfen" / "Weiter". iOS "Prüfen · Check" / "Weiter · Next". The title is the kind name, not "Zahlen-Diktat".
- Blocker: none for the setup and feedback. Saving rounds needs SwiftData model `HoerenRound` as a record (`Services/Sync/Codecs/HoerenCodecs.swift` spec into `Sync/Core/Records`). Counting replays needs `GermanVoice` to report when speech ends (`GermanVoice/GermanVoice.swift:52`, no listener).
- Next step: port `ZahlenSetupView` (SwiftUI only) and the feedback/summary layout, with carrier mode (the generator is in the core). **S.** Rounds as records: **S–M.**

### Hören › Diktat · Write what you hear
- Android: **Missing**
- iOS: hear a Goethe, Perfekt or Kasus-story sentence (or one from a Deutschkurs course), type it, and see word by word what you caught, with ending/umlaut/capital slips marked. Missed words can go to the Hören deck. Case endings go to Coach's Notes.
- Blocker: core split needed. `Services/Hoeren/DiktatSentenceBank.swift` imports SwiftData only for `sentences(for: ClassCourse…)` (`:168-200`). Move that into an iOS extension and the bundled bank ports; its JSON is already in Android `Resources/`. `DiktatScorer` is already in the core. `HoerenDeckStore` is SwiftData, but Android now has decks (`DeckLibrary`). The coach fill-in cards go through `CoachMemory`.
- Next step: split the bank, then port `Features/Hoeren/Diktat/DiktatView.swift` (498 lines) and `DiktatSetupView` with `GermanVoice`. **M.**

### Hören › Worum geht's? · The gist in your own words
- Android: **Missing**
- iOS: predict words ("Erst raten"), listen with the text hidden, write the gist in English, then "Vergleichen" against the key points, ticking Ja/Teilweise/Nein (`Features/Hoeren/Gist/StoryGistFlow.swift:108,233`).
- Blocker: needs the tutor, and needs stories (SwiftData model `StudyStory`). `GistPrompts` is already in the core.
- Next step: after Stories land on Android. **M** on top of Stories.

### Hören › Statistik · What you hear well (+ Hör-Check)
- Android: **Missing**
- iOS: Zahlen % right and % first pass by kind, alone vs. in a sentence, Verwechslungen, Diktat words and endings, Hörprofil by level, Hör-Checks, gist counts and Verlauf (`Features/Hoeren/HoerenHubView.swift:170-307`). Today offers the Hör-Check every 4 weeks (`HoerenCheckView.swift`). The hub also has "Zuletzt · Recent" rows (`HoerenHubView.swift:52`).
- Blocker: SwiftData model `HoerenRound`. `Services/Hoeren/HoerenScoringService.swift` is SwiftData.
- Next step: a HoerenRound record and a pure stats fold in the core, then the hub's Recent/Statistik rows. **M.** Hör-Check needs Diktat first: **S** after that.

> Hub layout (no ## section): Android "Hören" is a level picker over Zahlen kinds (`HoerenView.swift:14-37`). iOS shows three exercise rows with icons and two-line blurbs, an intro footer, Zuletzt and Statistik *(Pixel 10 vs hoeren-01)*.

## Spiele (features/spiele.mdx)

### Spiele › Galgenmännchen · Hangman
- Android: **Partial**
- iOS: setup (Motiv: Turm / Ballon / Gerüst, Hinweis: Bild sonst Englisch / Immer Englisch, Tipp vom Tutor, sources: Goethe lists / Deine Stapel / Deutschkurs). The play screen has ✕, "Goethe A1 · Wort 1 von 20" and six miss dots, a picture or English clue, a tower or balloon instead of gallows, and three rows of ten keys. The summary marks clean words with a filled dot. A shortfall sheet tops up small decks.
- Differences:
  - There's no setup. The source is a Goethe-level picker on the Spiele list ("Wörter aus", `SpieleView.swift:12-16`). Missing: Motiv, Hinweis, Tipp vom Tutor and source sections (`Features/Spiele/Hangman/HangmanSetupView.swift:29-46`, `Setup/GameSetupView.swift:58-65`). User decks exist on Android now (`DeckLibrary`) but aren't offered.
  - Drawing: Android draws a stick figure that gains parts (`SpieleView.swift:141-157`), which is a hangman. iOS rule: "No gallows", a tower, balloon or scaffold losing a block per miss (`HangmanFlatView.swift`, `Canvas` at `:28`).
  - Keyboard: Android has 8 columns, and tried keys turn **green** (hit) or grey (`SpieleView.swift:68,134`). iOS has three rows of ten and never uses green or red: a hit fills with the tint and a miss greys out (`HangmanKeyboardView.swift:11,23`). The keys have no accessibility labels. iOS sets `.accessibilityLabel(String(letter))` (`HangmanKeyboardView.swift:66`) *(Pixel)*.
  - Header: Android "Wort 1 von 20 · gelöst: 0" plus "Noch N Fehler frei". iOS shows the source title and "Wort x von y" in the nav bar, plus six dots with "N Versuche übrig" for VoiceOver (`HangmanPlayView.swift:118-126`).
  - The clue is always English (`SpieleView.swift:78`). iOS shows the card picture first via `HangmanClue` (in the core).
  - Android has an "Aufgeben" button (`SpieleView.swift:96`). I found none in iOS `HangmanPlayView`.
  - No summary screen: Android goes straight to "Neue Runde" (`SpieleView.swift:88,175`). iOS has "Ergebnis · Results" and "Wörter · Words" with dots (`HangmanSummaryView.swift:32-66`). No shortfall sheet (`GameShortfallSheet.swift`).
  - Android-only: the Wortsuche row (`SpieleView.swift:22`). The iOS docs list Wortsuche as "next".
- Blocker: none (`HangmanMotif`, `HangmanClue`, `GameWordFitter` are in the core). The motif art is `Canvas`, which SkipUI lacks, so it needs redrawing with shapes. The setup view imports SwiftData for decks: swap in `DeckLibrary`.
- Next step: keyboard colours, 10-column layout and a11y labels (S). Then the summary (S), motifs drawn with shapes (S–M), and the setup with Goethe and deck sources plus shortfall (M).

### Spiele › Card Matching
- Android: **Missing**
- iOS: a timed German↔English pairs game under Vocabulary, linked from Spiele (`Features/Home/ActivityCategoryView.swift:246`). Tricky Pairs lists repeat misses (`Features/Matching/TrickyPairsView.swift`).
- Blocker: `MatchingGameView.swift` imports Combine (timer), so use a `Task` loop. Stats need SwiftData model `MatchingPairStat` / `MatchingRound` (`StatsCodecs.swift`) as records.
- Next step: port the game over the Goethe lists and Android decks (S–M), then Tricky Pairs once the stats records exist (S).

### Spiele › Der · Die · Das
- Android: **Partial**
- iOS: the Spiele room links the Grammatik article game, "Every noun's gender, against the clock" (`ActivityCategoryView.swift:252`).
- Differences: Android's der/die/das lives only under Grammar (`GrammatikView.swift:83-119`) and has no row in Spiele (`SpieleView.swift:18-25`). It is untimed (no timer in `ArtikelView`). iOS times it (`ArticleGameView.swift:571`). The Spiele room on Android lists Galgenmännchen and Wortsuche. iOS lists Galgenmännchen, Card Matching and Der·Die·Das, with a footer *(Pixel 13 vs spiele-01)*.
- Blocker: none.
- Next step: add the Der·Die·Das link row to Spiele now (S). The timed game is grammar-area work.

## Sprechen (features/sprechen.mdx)

> Page intro, the chat screen *(Pixel 24 vs sprechen-01)*. Android's chat is a plain list.
> - Replies have text links "Übersetzen" and "Vorlesen" (`TutorViews.swift:463-464`). iOS has icon buttons for play/stop, slow (tortoise), translate and copy (`Features/Conversation/ConversationView.swift:780-795`).
> - The correction is an orange "✎ fixed" line under the learner's bubble, plus the note (`TutorViews.swift:479-482`). iOS puts a "Fast richtig! One small fix" card above the bubble with Hear it, Slow and Ask why (`ConversationView.swift:940-966`). It also shows the correction's English when "Show English meaning" is on (`:940`). Android never shows it, although the setting exists.
> - Help: Android has only a "Tipp" text button. iOS has "Hint" and "Say it in German" pills (`ConversationView.swift:486-495`, `SayItView.swift`). Say-it logic is in the shared session (`ConversationSession.swift:1008`) with no Android UI.
> - No umlaut key row (`ChatComposer.swift:402`), no gender-coloured nouns, no tap-a-word (`WordInspection.swift` and `WordTokenizer.swift` are in the core but unused). "Ende" / "Neu" are toolbar text where iOS has a flag button and an "End & get my report" confirm (`ConversationView.swift:244`). The title is "Gespräch" where iOS shows the scenario plus a running timer.
> - **Bug: Auto-play replies never fires on Android.** `MemoryConversationHost(conversation:)` defaults `autoPlayReplies = false` (`DieKarteiCore/…/Tutor/InMemoryConversation.swift:106`). Android never passes the setting (`TutorViews.swift:284`), and the session reads the host, not `config.autoPlay` (`ConversationSession.swift:357`).
> - `AndroidSpeechOutput` calls `onFinish` as soon as speech starts (`TutorViews.swift:172-175`), so "speaking" state, play/stop toggles and Stammtisch noise timing can't work.
> - Due-word review isn't wired: no `reviewer:` is passed (`TutorViews.swift:299-305`, compare `Services/ConversationEngine.swift:33,52`), so "due words used correctly count as a review" doesn't happen on Android.

### Sprechen › Gespräch einrichten · Set up a conversation
- Android: **Partial**
- iOS: Home ▸ Speaking ▸ New Conversation. Pick the type (Freestyle / From Decks / Scenario / Interview), the scenario (Surprise me, Browse all, or write your own), grammar focus, level and "Address me as", Speak or type, Hint every turn, and the model (`Features/Conversation/ConversationSetupView.swift:132-163,254-620`).
- Differences:
  - Android's setup is one "Szenario" picker (Freies Gespräch or a flat list of scenarios) and "Gespräch beginnen" (`TutorViews.swift:220-236`) *(Pixel 16)*. Everything else comes silently from Settings defaults (`ChatPrefs.applyDefaults`, `TutorViews.swift:242`).
  - Missing in the setup: type picker, From Decks (Android has decks now), Interview, custom scenario, Surprise me / Browse all (grouped list, `ScenarioPickerView.swift`), grammar focus, per-chat level and formality, Speak/Type, Hint every turn, model picker.
  - There's no "Speaking" page. Saved chats live in Library (`LibraryView.swift:26-57`). Home ▸ Tutor ▸ Gespräch opens the setup directly (`HomeView.swift:54`). iOS "Conversation Practice" holds New Conversation, Phrase library, intro text, Filter and Saved conversations together (`ConversationListView.swift:36-116`).
  - The scenario phrase preview matches iOS: `PhrasePreviewView` (`PhraseViews.swift:298-341`).
- Blocker: none. `ConversationConfig`, `ChatPrefs`, `GrammarFocus` and `ConversationScenario` are in the core. Interview needs Job prep (WebKit clipper, SwiftData model `JobPosting`).
- Next step: port `ConversationSetupView` minus Interview and the model picker, as a SwiftUI form over the shared config (S–M). Add a Speaking page that wraps the chat list (S).

### Sprechen › Stammtisch
- Android: **Missing** (the logic is shared)
- iOS: a Freestyle-only toggle with a reply timer (10–60 s stepper) and background noise (`ConversationSetupView.swift:529-554`). In the chat, `StammtischBar` shows a countdown and listener chips like "Ach so!" (`StammtischBar.swift:12-40`).
- Blocker: none for the topic jumps, timer and chips: `Models/Stammtisch.swift` and the session's `tutorMovesOn` / `stammtischNote` are shared (`ConversationSession.swift:560-640`). Noise needs `AndroidSpeechOutput.startBackgroundNoise` (an empty stub, `TutorViews.swift:177`) plus a noise asset. The timer needs a real `onFinish` from TTS (Apple framework counterpart: an `UtteranceProgressListener` in `GermanVoice`).
- Next step: the setup toggles and a port of `StammtischBar` (S). `GermanVoice` with a completion listener (S). Noise via MediaPlayer (S).

### Sprechen › Dein Bericht · Your report
- Android: **Partial**
- iOS: the report has stats with the unaided streak, Pattern noticed, Coach's notes, Reviewed in conversation, Vocabulary you used, Words you saved, and "Build a flashcard deck from this chat" (`ConversationSummaryView.swift:19-176`). The Speaking list shows saved chats with scenario icons, duration, a report badge and the model glyph *(sprechen-07)*.
- Differences:
  - Android's `SummaryCard` (`TutorViews.swift:542-555`) shows 👍 strengths, → improvements, the pattern note and "N turns · N corrections". Missing: Coach's notes, the Reviewed / Vocabulary used / Words saved sections, and the deck builder (`ReviewDeckView.swift`). Android has a deck store now, so the builder is unblocked.
  - Saved chats: the list, filter pills, swipe Delete/Report and "Bericht ✓" are present (`LibraryView.swift:26-57,129-162`). The rows have no icon or model glyph, and there's no "n of m" count.
  - The best unaided streak isn't persisted (`MemoryConversationHost` `bestUnaidedStreak` defaults to 0).
- Blocker: none.
- Next step: port `ConversationSummaryView` sections and `ReviewDeckView` onto `DeckLibrary` (S–M). Wire the `ConversationReviewing` reviewer for due words (S).

### Sprechen › Phrasen · Phrases
- Android: **Present** (small differences)
- iOS: a library with an intro card, rows showing place chips and an Active toggle, a floating + button and a deck button. The editor checks the phrase with a model and suggests places (required). There's a phrase preview before scenario chats, Save phrase from stories and chats, and Add to flashcards.
- Differences:
  - Places show as one caption line joined by "·" (`PhraseViews.swift:84,113`). iOS uses chips. Android's + is a toolbar push, where iOS uses a FAB and a sheet *(sprechen-08)*.
  - The check needs the downloaded tutor (`PhraseViews.swift:156`). iOS accepts Apple Intelligence.
  - There's no "Save phrase" source on Android (no stories, no text selection in chat).
  - Add to flashcards is present (`DeckViews.swift:363`, `PhraseViews.swift:105`).
- Blocker: none.
- Next step: chips layout (S). Save phrase from chat bubbles comes with tap/select-a-word (M).

### Sprechen › Coach's Notes
- Android: **Partial**
- iOS: grammar areas with an English label, a confidence bar and the status "Solid", "Getting there" or "Needs work", plus a sample slip and a mini-lesson. Self-reports, words, slip-ups and the archive. "Build a drill deck", "Fix your sentences", and Reset (`Features/Settings/CoachNotesView.swift:107-126,405-433`). Settings also has "Use my class notes" (`ConversationSettingsView.swift:162`).
- Differences:
  - Grammar rows are one line with lowercase status text "needs work / getting there / solid" (`CoachNotesView.swift:60-70`). There's no English label, bar, sample or lesson.
  - **The thresholds differ.** Android uses `shakyThreshold` 0.2 and `solidThreshold` 0.1. iOS's view uses 0.15 and 0.4. A struggle of 0.3 reads "needs work" on Android and "Getting there" on iOS.
  - No Build a drill deck (`DrillDeckView.swift`) and no Fix your sentences. No "Use my class notes" (there's no Deutschkurs on Android).
  - Memory sources are only chats. iOS also feeds it from stories, missed flashcards, Diktat and the journal.
- Blocker: none for the view. The drill deck needs `DeckLibrary`, which exists now.
- Next step: move iOS's status/colour function into the core and use it on both (S). Port the grammar row and the drill deck (S–M).

> Settings ▸ Conversation (Android `ConversationSettingsView.swift`) mirrors iOS keys. It is missing "Color noun genders", "Use my class notes" and "Spaced review in conversation" + "Where" (iOS `Features/Settings/ConversationSettingsView.swift:145,162,177-179`).

## Lesen (features/lesen.mdx)

Android has no Reading entry. The Library footer says "Reading comes later." (`LibraryView.swift:63`).

### Lesen › Eine Geschichte · A story
- Android: **Missing**
- iOS: a reader with a picture, dotted glossary words, Lesen/Hören and Deutsch/Englisch switches, and Start Questions (`Features/Stories/StoryDetailView.swift`).
- Blocker: SwiftData models `StudyStory`, `StoryQuizAttempt`, `StoryReadingSession` (codecs in `StoryCodecs.swift`). It needs the tutor.
- Next step: Story records into the core, then a read-only reader (M).

### Lesen › Kurzgeschichten · Short stories
- Android: **Missing**
- iOS: the New Story form: topic, Browse 100 ideas or Surprise me, 12 styles, A1–C1, Leicht lesen, question types, up to 4 pictures (`StorySetupView.swift:226,233,276`). A "Model Needed" card appears without a tutor.
- Blocker: core split needed. `Services/StoryStudyService.swift` (949 lines, SwiftData + CoreGraphics, 10 model calls) needs its prompts and parsing moved into the core behind `TutorGenerating`. `StoryStarterService` and `story_starters.json` are already on Android. Long generation needs a foreground service.
- Next step: split StoryStudyService (M), then the setup form and generation (M). **L total.**

### Lesen › Lesen, hören, prüfen · Read, listen, check
- Android: **Missing**
- iOS: Vorlesen & mitlesen with sentence highlight, tap-to-start, Langsam, a voice picker and per-speaker voices (`StoryReadAloudView.swift:266`). A quiz with 4 types; free answers are graded by the tutor (`StoryQuizView.swift:184,297`).
- Blocker: Apple framework NaturalLanguage (`StorySpeechSegmenter.swift`) needs a pure-Swift splitter. TTS needs range callbacks and a queue (`GermanVoice` has neither). Lock-screen playback needs a MediaSession. It needs the tutor for free answers.
- Next step: after the reader. The quiz is SwiftUI with on-device grading for 3 types (S–M). Read-aloud (M).

### Lesen › Wörter und Wendungen · Words and phrases
- Android: **Missing**
- iOS: double-tap a word for a glossary or tutor lookup and Save. Select text to Translate or Save phrase. Works in stories, read-aloud and **chats** (`Features/Shared/GestureHelpSheet.swift:6,36`).
- Blocker: the selection menu is UIKit-based on iOS. `WordInspection.swift` and `WordTokenizer.swift` are already in the core. On Compose: tap-a-word via tokenized `Text` buttons; selection menus are harder.
- Next step: tap-a-word in Gespräch replies first (no stories needed), with `nounLookup` wired (`InMemoryConversation.swift:125`). **M.**

### Lesen › Bilder · Pictures
- Android: **Missing**
- iOS: Kompakt / Ganz / Umfluss layouts (`StoryReadingLayout.swift:13-30`). Pictures drawn on device (CoreML SD, 1.2 GB), by OpenRouter, or on the Mac.
- Blocker: Apple framework CoreML (StableDiffusion). The cloud route (`Services/Cloud`, Foundation only plus Keychain) is portable once a Keystore secret store exists.
- Next step: stories without pictures first. OpenRouter later (M). Kompakt/Ganz layouts are S once the reader exists. Umfluss is UNVERIFIED in Compose.

### Lesen › Texte und Fotos · Papers, links and photos
- Android: **Missing**
- iOS: Study a Paper or Link (PDF, an in-app browser with "Use this page", `WebClipperView.swift:102`) and Scan a Photo (camera or library, Vision OCR, AI cleanup, `PhotoScanListView.swift:99`). Then summary, key points and questions, Make flashcards / Discuss this paper (`PaperDetailView.swift:168-175`). Works with Apple Intelligence.
- Blocker: Apple frameworks Vision, PDFKit and WebKit. SwiftData model `StudyPaper` (no sync codec found). `PaperStudyService.swift` is SwiftData (core split). On Android: ML Kit text recognition, pdfium/PdfRenderer and a WebView in a Kotlin-bridged intake module. It needs the tutor.
- Next step: paste text and a URL fetch first, with `PaperStudyService` prompts into the core (M). Then the OCR/PDF intake module (M).

## Tastatur (features/tastatur.mdx)

### Tastatur › Die Tastatur · The keyboard
- Android: **Missing**
- iOS: a keyboard extension with "Auf Deutsch" / "Korrigieren", Sie/du and Undo. Spelling suggestions; long-press for umlauts. Apple Intelligence only (`KeyboardExtension/*`, `Services/GermanWriter.swift`).
- Blocker: Apple frameworks UIInputViewController and FoundationModels (`GermanWriter.swift` imports FoundationModels, NaturalLanguage, Combine). Android has no Apple Intelligence. A full IME would need llama.cpp inside the IME process (memory risk).
- Next step: an `ACTION_PROCESS_TEXT` activity, so the "Auf Deutsch / Korrigieren" item appears in Android's text-selection menu in any app. It runs the tutor (the `GermanWriter` prompts go into the core) and returns the text. **S–M.** IME: **L**, not recommended now.

### Tastatur › Einschalten · Turn it on
- Android: **Missing** (only applies once there's a keyboard or PROCESS_TEXT)
- iOS: Settings ▸ App ▸ Tastatur · Keyboard shows the steps and status (`Features/Settings/KeyboardSettingsView.swift`).
- Blocker: none. Platform-specific copy is needed.
- Next step: with PROCESS_TEXT, a one-screen "how to use it" pane (S).

### Tastatur › Schreibhilfe · Writing helper (Mac)
- Android: **Missing** (Mac only, so not applicable)
- iOS: Services menu items and a floating window (`App/MacWritingHelper.swift`).
- Blocker: Apple framework AppKit Services.
- Next step: none. PROCESS_TEXT covers the same need on Android.

## Tutor infrastructure

### Tutor infra › Model download & management
- Android: **Partial**
- iOS: Settings ▸ Model & Downloads. Apple Intelligence plus MLX tutors, a RAM check against the device (`ModelSettingsView.swift:763,1303-1386`), "Recommended" badges, background `URLSession` downloads that continue after the app leaves (`Services/ResumableModelDownloader.swift:6-42`), done notifications, delete.
- Differences:
  - Present: the 4 GGUF tutors from Hugging Face, ranged `.part` resume, SHA-256 and size check, free-space check, Use/Delete/Stop/"Resume download" (`TutorViews.swift:10-105`, `DieKarteiCore/…/Tutor/GGUFDownloader.swift`).
  - **The download dies when the screen locks** *(Pixel 19)*. It's an in-process `URLSession.shared` with no foreground service or WorkManager and no automatic retry (`GGUFDownloader.swift:38`, no retry path). Resume works.
  - No device-RAM check: the row only says "N GB RAM or more" (`TutorViews.swift:95`). No recommended model. No notification.
  - It exposes engine internals ("Load the model", thread count, token stats, `TutorViews.swift:22-39`; the stats caption also sits under Satz prüfen, `:138`). iOS doesn't show these to learners.
  - Title "Tutor Model". iOS calls it "Model & Downloads".
- Blocker: none (Android-only work). Background download: a Kotlin bridge (DownloadManager, or WorkManager with a foreground `dataSync` service).
- Next step: a foreground service around `GGUFDownloader` with an auto-retry on network loss (S–M). RAM gating from `ActivityManager.MemoryInfo.totalMem` with the iOS floors (S). Move the engine stats behind a debug flag (S).

### Tutor infra › Engine (llama.cpp)
- Android: **Present**
- iOS: MLX on GPU, evicted in the background.
- Differences: CPU only (`n_gpu_layers = 0`, `TutorEngine.swift:114`). Measured ~30 s per Gespräch turn and ~10 s for Satz prüfen *(Pixel)*. No background eviction: `wasEvicted` always returns false (`TutorStore.swift:217`). Two KV slots with prefix reuse (`TutorEngine.swift:22-31`).
- Blocker: none.
- Next step: test Vulkan/OpenCL GPU offload on the Pixel 9a. Lower `onTrimMemory` to unload (S). Faster turns are UNVERIFIED until measured.

### Tutor infra › Speech in (STT)
- Android: **Present**
- iOS: `SpeechRecognitionService`: on-device, partial results, level meter, "." / "?" marks, redo.
- Differences: Android `GermanEar` + `AndroidSpeechInput` (`GermanVoice/GermanEar.swift`, `DieKartei/AndroidSpeechInput.swift`) chain utterances across pauses, prefer offline, fall back online, and trigger the German pack download on API 33+. The mic UI is a plain circle with ".", "?", "Neu sagen" and a ProgressView meter (`TutorViews.swift:389-427`). iOS has a pulsing ring (`ConversationView.swift:1083`).
- Blocker: none.
- Next step: test on the Pixel (not covered by today's typed-only run, UNVERIFIED on device). Polish the mic visuals (S).

### Tutor infra › Speech out (TTS) and voices
- Android: **Partial**
- iOS: an in-app voice picker, Man/Woman/Boy/Girl dialogue voices (`Features/Settings/DialogueVoicePickerSection.swift:15-16`), word highlighting, slow mode, lock-screen playback, Stammtisch noise.
- Differences: `GermanVoice` is unchanged since v1 (92 lines): speak with QUEUE_FLUSH, stop, open the system TTS settings (`GermanVoice/GermanVoice.swift:36-90`). There's no voice list or picker, no range callbacks, no completion callback, no queue, no noise. Settings ▸ Voice has "Probehören", "Langsam" and "Android voice settings" (`SettingsView.swift:76-92`). The first `speak` after launch drops the slow flag (`GermanVoice.swift:69` passes `slow: false`).
- Blocker: none (Android TTS APIs). The voices plan is in v1 `voices.md`.
- Next step: an `UtteranceProgressListener` (onDone, onRangeStart) and `getVoices()` de-DE with a picker (S–M). This unlocks Stammtisch, autoplay timing, read-along and Zahlen replay counting.

### Tutor infra › Satz prüfen (Android-only screen)
- Android: **Present.** It's a standalone one-sentence check (`TutorViews.swift:111-165`). iOS has no screen with this name. The closest is Schreiben's sentence check. It shows "Richtig! Nothing to correct." and the engine stats caption. Keep it, or fold it into Schreiben when that lands.

---

## Changed since v1

Verified in source:
- **Model download:** done, partly. v1 said "adb only". Now there's an in-app HF download with resume, SHA-256, a space check and delete (`TutorStore.swift:70-104`, `GGUFDownloader.swift`). Still open: background survival, RAM gating, notification.
- **Speech-to-text:** done. v1 said "Missing". Now `GermanEar` + `AndroidSpeechInput` sit on the shared `SpeechInput`. Gespräch can be spoken (`TutorViews.swift:389`).
- **Saved chats:** done. v1 said "kept in memory". Now `ChatHistory` writes iOS-shaped `ChatConversationRecord`/`ChatMessageRecord`. Library lists them with filters, swipe Delete/Report and reopen (`ChatHistory.swift`, `LibraryView.swift:26-57`).
- **Phrase library:** done. Library, tutor check, place and grammar tags, Active toggle, scenario preview, add to flashcards (`PhraseViews.swift`, `DeckViews.swift:363`).
- **Coach's memory:** done, partly. Priming, summary fold, Notes with pin, archive, restore and reset (`CoachMemory.swift`, `CoachNotesView.swift`). Drill deck, Fix your sentences and the iOS row layout are missing, and the thresholds differ.
- **Conversation settings:** done. v1 said "hard-coded defaults". Now `ConversationSettingsView` writes the iOS `ChatPrefs` keys (3 toggles missing, see above). **Auto-play is ignored** (bug above).
- **Study logging:** new. Zahlen, Galgenmännchen and Wortsuche log study time via `StudyRound` (`HoerenView.swift:50`, `SpieleView.swift:65`). Chats log time (`TutorViews.swift:290`).
- **Not changed:** Hören beyond Zahlen, Galgenmännchen setup/motifs/summary, Matching, Stammtisch, Say-it, the report deck builder, all of Lesen, the keyboard, TTS (`GermanVoice` is the same).

## UI differences that are cheap to fix (ranked)

1. **Auto-play replies:** pass `autoPlayReplies: ChatPrefs…` to `MemoryConversationHost` (`TutorViews.swift:284`). One line; the setting is currently dead.
2. **Accessibility:** add `.accessibilityHidden(true)` on `ActivityRow`'s icon (`HomeView.swift:90`) and labels on icon-only buttons (mic/keyboard `TutorViews.swift:412-443`, pin/archive in `CoachNotesView.swift:187-193`). Android has **zero** `accessibilityLabel` calls in `DieKartei/`. The Hangman keys need `.accessibilityLabel(key)` (`SpieleView.swift:129`).
3. **Hangman keyboard:** no green for hits (iOS house rule), 10 columns, and drop or confirm "Aufgeben" (`SpieleView.swift:68,96,134`).
4. **Correction display in chat:** show the correction's English when `shouldShowCorrectionTranslation` (setting exists), and add Hear it / Slow buttons under the fix (`TutorViews.swift:475-489`).
5. **Reply actions:** add a slow-replay button next to "Vorlesen" and use icons (play, tortoise, translate, copy) like iOS (`TutorViews.swift:462-467`).
6. **Spiele room:** add a Der·Die·Das link row; move the level picker into a per-game setup (`SpieleView.swift:11-25`).
7. **Zahlen feedback:** "Nicht ganz", "You typed X" struck through, the big number, the spelling in italics, bilingual button labels (`HoerenView.swift:75-91`).
8. **Coach's Notes:** use iOS's status thresholds and labels ("Solid / Getting there / Needs work"), plus the English label and sample (`CoachNotesView.swift:60-70`).
9. **Chat title:** use the scenario name (+ timer) instead of "Gespräch". Make Ende a confirm ("End & get my report") (`TutorViews.swift:208,370`).
10. **Phrase rows:** chips for places instead of a "·"-joined caption (`PhraseViews.swift:84`).
11. **Hide engine stats** (threads, tokens/s) from learners on Tutor Model and Satz prüfen (`TutorViews.swift:30-39,138`).
12. **Umlaut key row** in the typed composer (iOS `ChatComposer.swift:402`).

## Top gaps by user impact (ranked)

1. **Model download dies on screen lock, and no RAM gating.** It's the gate to every tutor feature on Android, since there's no Apple Intelligence fallback. Fix: foreground service and auto-retry, RAM check. S–M.
2. **Stories (Lesen) are missing,** and with them Worum geht's? and read-aloud. They're the main reading and listening content. Blocked on the StudyStory records and the StoryStudyService core split. L.
3. **Conversation setup is a single scenario picker.** No level, formality, grammar focus, From Decks, Stammtisch or Hint every turn per chat, and no Speaking page. S–M.
4. **Speech out is thin:** no completion or range callbacks and no voice picker. This blocks Stammtisch, autoplay timing, read-along and Zahlen replay counting. Auto-play is broken outright (one line). S–M.
5. **Diktat is missing.** It's the second core listening drill, and the data is already on Android; only a SwiftData split blocks it. M.
6. **Report is thin:** no deck from the chat, no vocabulary sections, no due-word reviews in chat. S–M.
7. **Stammtisch is missing,** though its logic is shared. S after item 4.
8. **Papers, links and photo scan are missing.** They need a text-intake module (OCR/PDF/URL) and the PaperStudy split. M–L.
9. **Galgenmännchen is a basic version:** no setup, motifs, picture clue, deck sources or summary, and the keyboard breaks the colour rule. Card Matching is missing. S–M each.
10. **Hören stats, Hör-Check, and saved Zahlen rounds are missing** (HoerenRound record). M.

UNVERIFIED: spoken Gespräch on the Pixel 9a (today's run was typed). Whether iOS has any give-up control in Hangman (none found in `HangmanPlayView.swift`). Compose support for Umfluss layout. GPU offload speed on the Pixel.
