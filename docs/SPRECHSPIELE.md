# Sprechspiele and the voice upgrades (ideas from Google AI Edge Gallery)

Ideas taken from Google's AI Edge Gallery app (github.com/google-ai-edge/gallery, Apache 2.0),
its "XR Language Teacher": two vocabulary games over the learner's own picture cards, and how it
pairs a main model with speech recognition (ASR) and a voice (TTS). Any code ported from it keeps
Google's copyright line and the Apache 2.0 notice, and the app credits the repo in Settings ▸
Sources & Credits and on the docs site's Quellen page.

Integration branch: `sprechspiele` (from main). Work branches: `sprechspiele-games`
(worktree ~/ws/die-kartei-games), `sprechspiele-voice` (~/ws/die-kartei-voice),
`sprechspiele-sources` (~/ws/die-kartei-sources). Build first, docs after: the docs site's feature
pages, roadmap and What's New wait until Kyle has tried the build (the Quellen page is the
exception: it is credits, not a feature page).

## Decided with Kyle (2026-12-07)

- Build both games, **Popper** and **Runner**, each with a **Tap** mode and a **Speak** mode, in
  the Spiele room, using the learner's card pictures.
- **Article toggle**: the learner decides whether a noun must be said (or picked) with its
  article. Default **off**: „Apfel“ counts for „der Apfel“.
- **Parakeet** (Parakeet TDT 0.6B v3, ~640 MB, optional download) on **Android only**, used
  **everywhere the app listens** (games, conversation, Verstanden?, dictation), with Android's own
  recognizer when it isn't downloaded. iOS keeps Apple's speech recognition.
- **No new voices**: keep today's voice setup (system voices, Voice settings).
- Take all three conversation ideas: spoken fillers while the tutor thinks, hands-free turns, and
  German phrases inside an English reply read in the German voice.
- Build straight away (no mockups first); screenshots when done.
- Credit Google: a Sources & Credits entry (iOS, Android) and a Quellen page on the docs site that
  mirrors the Settings sources list.

## Status

| Part | Branch | Status |
|---|---|---|
| A. Popper + Runner (iOS, Android) | `sprechspiele-games` | building |
| B. Conversation: fillers, hands-free, mixed-language voice | `sprechspiele-voice` | building |
| C. Parakeet on Android | `sprechspiele-voice` | building |
| D. Credits: Settings entry + docs Quellen page | `sprechspiele-sources` (page), `sprechspiele-games` (Settings rows) | building |

When a status changes, change it here in the same commit (the parent session owns this table).

## A. The games

Two timed picture games in the Spiele room (iOS `ActivityCategoryView` ▸ `.spiele`, Android
`SpieleView`), each with **Tippen · Tap** and **Sprechen · Speak**. Ported from Gallery's
`XrLanguageTeacherVocabPopperEngine` / `…RunnerEngine` / `…SpeechMatcher` / `…ScoreTracker` /
`…GameRandom` / `…TranscriptCursor` (Apache 2.0; every ported file keeps Google's copyright line
and says "modified for Die Kartei").

- **Popper**: stickers fly up on arcs, bounce off walls and each other. Tap: the word to find is
  shown (and read aloud in the app's voice if *Vorlesen* is on); tap its picture among up to five;
  three wrong taps end the round. Speak: say any flying sticker's word to pop it; no lives.
  30/60/90 s, Leicht/Normal/Schwer.
- **Runner**: the runner (SF `figure.run`) runs, stickers scroll toward it. Speak: say the next
  sticker's word; a bump knocks the track back, the third bump breaks the sticker for no points.
  Tap: four German word buttons; a wrong tap or a sticker reaching the runner costs a life. 60 s.
- Score (Gallery's): 10 a clear, +20 the first clear of a word in the round, × streak (1× / 2× from
  3 / 3× from 6 / 4× from 10). Best score per game and mode in `spiele.<kind>.best.<mode>`.
- A round **never touches the review schedule**. It goes through `SpieleScoringService` (Android
  `SpieleScoring`) into the Spiele XP bucket: `.games(solved)` with solved = unique words cleared,
  plus the round's seconds; words missed and never cleared go to Coach's Notes as encounters
  (`spiel.popper` / `spiel.runner`). `clean` is never set.

### Matching (`VocabSpeechMatcher`, core)

Checks "the recognizer heard the word", not pronunciation; the UI says **Gehört**.
- Lowercase; ß = ss (a recognizer's spelling choice, the sounds are the same); other accents fold
  (Café = cafe); **umlauts stay**: no fuzzy edit may swap, drop or add an umlaut, so „Madchen“ never
  counts for „Mädchen“ and „Äpfel“ never for „Apfel“ (the same "Ä is not A" rule as `GameLetters`).
- Fuzzy, Gallery's scale: 0 edits under 4 letters, 1 from 4, 2 from 7 (Kyle's "check leniently").
  An exact hit beats fuzzy ones (in Popper „Hund“ pops Hund, not Mund).
- **Article toggle** (`spiele.vocab.requiresArticle`, both games, default off). Off: „Apfel“, „der
  Apfel“ and „die Apfel“ all count. On: the exact article must come right before the noun („den
  Apfel“ doesn't count; the noun itself may still be fuzzy). Words without a known article never
  ask for one. In Runner Tap the choices then show articles and the same noun under a wrong article
  is one of the four; in Popper Tap the prompt shows (and reads) the article.
- Transcript watermark (`VocabTranscriptCursor`): a word said once pops one sticker; words said
  before a pause (`VocabGameListening`, 0.95 s) are spent, so they can't clear a later sticker.

### Listening

- `VocabGameEar` (core protocol) + `VocabGameListening` (segment/pause rules, core) +
  `VocabGamePlayModel` (core, @Observable: countdown, engine, ear, voice, result).
- **iOS** `GameSpeechListener` (`Features/Spiele/Vocab/VocabGame+Platform.swift`): its own
  SFSpeechRecognizer de-DE (the conversation's `SpeechRecognitionService` is untouched), on-device
  when supported, partial results, **`contextualStrings` = the round's words** (with their article
  when the toggle is on). That bias makes the recognizer more willing to hear exactly those words,
  which is why the game claims "heard", never "pronounced right". A new recognition task after each
  final result/error, and after a pause once a segment is 15 s old (Gallery's rollover); any
  segment is replaced at 50 s (Apple stops tasks near a minute).
- **Android** `AndroidGameEar` (`DieKarteiAndroid/Sources/DieKartei/VocabGame+Android.swift`):
  consumes the app's `AndroidSpeechInput` through the shared `SpeechInput` protocol (no edits to the
  speech files); it folds pauses into one running transcript, the watermark reads it. No hint words
  (Android's recognizer takes none). **Parakeet swap point:** `let input: any SpeechInput =
  AndroidSpeechInput()` in `AndroidGameEar` is the one line to change to the voice branch's
  Parakeet `SpeechInput` when both branches land.
- Mic or speech permission refused, no German recognizer, or the Mac: the round **falls back to
  Tap** with a message (`VocabGameCopy`), decided before the countdown ends.

### Pictures

- From the cards (`GameWord.imageFileName` + `imageDeckID`, `CardImageStore`). Setup rows say
  „12 Wörter · 8 mit Bild“ (`GamePicturePolicy.count` on the requirements); the round takes
  pictured cards first. *Nur mit Bild* (`spiele.vocab.picturesOnly`) plays only pictured cards
  (`.require`, a new `noPicture` fitter reason). A card without a picture flies as its English
  meaning on a coloured tile (Gallery shows the meaning too). Minimum words: 3 Speak, 4 Tap
  (Gallery's), measured on pictured words when *Nur mit Bild* is on.
- **iOS stickers**: `StickerCutout` cuts the subject out with Vision
  (`VNGenerateForegroundInstanceMaskRequest`, no download), adds a 10 px white edge (dilated mask),
  caches the PNG in Caches/StickerCutouts; no subject (or Vision failing) → the plain picture in a
  rounded white sticker frame.
- **Android**: plain picture in the sticker frame, no cutout model. Android keeps no card pictures
  yet (`CardImageStore` stand-in in `Spiele+Android.swift`), so today every Android sticker is the
  meaning tile; pictures appear by themselves once Android stores them.

### Options (setup screen, collapsible „<Game>-Optionen“; no Spiele area in Settings exists, so
these keys are setup-only)

`spiele.popper.mode`, `spiele.runner.mode` (tap|speak) · `spiele.vocab.requiresArticle` (false) ·
`spiele.vocab.readAloud` (true; Tap only: Popper's prompt, Runner's cleared word) ·
`spiele.vocab.picturesOnly` (false) · `spiele.vocab.calm` (false; Reduce Motion turns it on by
itself: no spin, gravity × 0.6, no burst particles, banners don't rise, a steady runner at 0.75×
speed) · `spiele.popper.duration` (60) · `spiele.popper.difficulty` (normal) ·
`spiele.vocab.showOptions` (true: the options section starts open).

### Files

- Core (`DieKarteiCore/core_files.txt`): `Services/Spiele/Vocab/` `VocabGameRandom`,
  `VocabSpeechMatcher`, `VocabGameScoreTracker`, `VocabPopperEngine`, `VocabRunnerEngine`,
  `VocabGameEar`; `Models/Spiele/VocabGame.swift` (mode, options, item, session, rules,
  outcomes); `Features/Spiele/Vocab/VocabGamePlayModel.swift`. `SpielKind` gains `.popper`,
  `.runner`; `GameWordRequirements.picturePolicy`; `GameSetupView`/`GameShortfallSheet` take a
  `requirementsOverride` (both apps).
- Shared views (iOS files linked into Android, `shared_views.txt`): `VocabGameSetupView`,
  `VocabGamePlayView` (arena, track, listening bar, sticker view), `VocabGameSummaryView`.
- Platform: iOS `VocabGame+Platform.swift` (`VocabGameEars`, `VocabStickerImages`,
  `StickerCutout`, `GameSpeechListener`); Android `VocabGame+Android.swift`. iOS `Activity.vocabGame`,
  Android `GrammarLaunch.vocabGame`.
- Tests: `DieKarteiCore/Tests/DieKarteiCoreTests/VocabGameTests.swift` (matcher with/without the
  article, umlaut/ß, fuzzy thresholds, watermark, score, both engines under a seed, canned rounds,
  mic fallback).

### Debug launch arguments (iOS; also in docs/SPIELE.md)

- `-spiele.debugOpen room|sources` — the Spiele room's list; Settings ▸ Sources & Credits.
- `-spiele.debugOpen popper|runner` — the setup screen; seeds the deck „Bilder · Obst und Tiere“
  (8 emoji pictures + 2 without) once.
- `-spiele.debugOpen popperTap|popperSpeak|runnerTap|runnerSpeak` — straight into a round on that
  deck (seed 42). Speak on the simulator needs a canned ear: `-spiele.debugEar auto` (says the
  nearest sticker's word every 2.4 s, a Runner sticker once it's on screen), `-spiele.debugEar "Apfel,der Hund,Fenstr"` (those lines),
  `-spiele.debugEar denied|unavailable` (the Tap fallback and its message).
- `-spiele.debugOpen popperEnd|runnerEnd` — a Speak round played to its end at once (canned ear),
  on the score screen.
- `-spiele.debugAutoplay 1` — Tap rounds tap the right answer by themselves; `-spiele.debugNoCountdown 1`;
  `-spiele.debugArticle 1` — the debug round with the article toggle on.
- Android has no launch arguments: `spiele.debugEar` / `spiele.debugAutoplay` in
  `shared_prefs/defaults.xml` (swift-android-skip ▸ reach an app state) do the same on the emulator.

### Needs Kyle's phone

- Speak mode with a real microphone (iPhone: Apple's recognizer with the contextual words; Pixel:
  Android's recognizer, later Parakeet): does „Gehört“ come quickly enough at Normal pace, does
  the article toggle feel fair, do look-alike words (Hund/Mund) pop the wrong sticker?
- Vision cutouts on his real card pictures. The simulator's Vision can't run the request
  („Could not create inference context“, Code 9), so it shows framed pictures; the screenshots'
  cutouts were made by the same code on the Mac and put in the sim's cache. Device Vision untested, and how long the first cutout pass takes on a 30-word deck.
- The frame rate of the `.task` loop on the Pixel (Compose redraws every frame).

## B. Conversation upgrades

(Build notes. Owned by the voice branch.)

## C. Parakeet on Android

(Build notes. Owned by the voice branch.)

## D. Credits

(Build notes. Owned by the sources branch.)

- Docs page: `docs-site/content/docs/quellen.mdx` (Quellen · Sources, `/quellen/`), in the sidebar
  after Mac, with a card on the home page and a link from Einstellungen ▸ What's New, and feedback. It mirrors Settings ▸ Sources &
  Credits section by section in the app's order (iOS sections plus Android's Icons), with the
  Google entry after Picture Models on the Mac. When the app's list changes, change the page.
- Google entry wording (the app's SourcesView should say the same): title „Google AI Edge
  Gallery“; text „The Popper and Runner games, and the way they match spoken words, are adapted
  from the XR Language Teacher in Google AI Edge Gallery, released under the Apache License 2.0.“;
  link „Google AI Edge Gallery on GitHub“ → https://github.com/google-ai-edge/gallery.
- That entry is the only place the docs mention the games until they ship.
<!-- TODO (once part C lands): add a Parakeet entry (Parakeet TDT 0.6B v3 by NVIDIA, CC-BY-4.0)
     to the app's Sources & Credits (Android) and to quellen.mdx. Not added yet. -->

## Open questions

Numbered, one line each, with today's behaviour and the choice. Prefix: A games, B conversation,
C Parakeet, D credits (A1, B2 …). Answered ones move to the decisions list above.

- **A1** Cards without a picture: now they fly as their English meaning on a coloured tile, and
  *Nur mit Bild* (off) leaves them out. Keep, or play pictured cards only by default?
- **A2** Popper Tap with *Mit Artikel* on: nothing is picked with an article there, so the prompt
  just shows and reads „der Apfel“. Keep, or add wrong-article stickers (two Apfel pictures)?
- **A3** Phrases and multi-word cards („sich freuen“, „Guten Morgen“) are left out (one word per
  sticker, like the letter games). Allow them in Speak, where saying a phrase works?
- **A4** Popper Speak pops every sticker whose word was heard, and an exact hit beats a look-alike
  („Hund“ never pops Mund). Fuzzy is Gallery's 1 edit from 4 letters, 2 from 7. Stricter or looser?
- **A5** XP counts unique words cleared per round (a word cleared five times counts once), plus the
  minutes. Keep, or count every clear?
- **A6** The runner is the SF Symbol figure (Android: its Material twin). Use die Figur instead
  (a flat still, or her 3D running clip)?
- **A7** No Spiele area in Settings exists, so the options live only on the setup screens. Add a
  Settings ▸ Spiele pane bound to the same keys?
