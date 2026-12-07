# Lieder · Songs — reading a German song along

**What:** a list of songs under **Hören ▸ Lieder · Songs** (also Library ▸ Reading ▸ Songs). A song
comes in from a Spotify, YouTube, Apple Music or SoundCloud link, from a search by title, or as pasted
lyrics. Its reader shows the lyrics stanza by stanza with the same reading toolkit as the job ads
and stories, plus two things of its own:

1. **Zeile für Zeile · Line by line**: the tutor puts each line's English under it (a chorus is
   translated once), and the bubble beside a line opens it up close: its English (hidden until
   asked for, so the learner guesses first), the spoken forms in it, and the tutor's explanation.
2. **Wie viel verstehst du? · What you know**: „Your cards cover 64% of this song“, and the words
   in no deck yet, the most sung first, each with its Goethe level, to tap for the meaning or pick
   for the deck.

**Why:** Kyle listens to German music a lot and doesn't know all the words. Songs are spoken
German (dropped letters, words run together), repeat their chorus, and are listened to over and
over anyway, which makes them good input if the words are within reach.

**What isn't possible:** Spotify and Apple Music don't give apps their lyrics (Spotify's come from
Musixmatch under licence), and Spotify's Web API is closed to small apps now. Their share links
still say which song it is, without a sign-in, and that is all this needs.

## Files

| What | Where |
|---|---|
| Model (synced) | `Models/Song.swift` (`Song`, `SongLineGloss`) |
| Stanzas, line keys, LRC, LRCLIB client and ranking | `Services/Songs/SongLyrics.swift` |
| Which song a link is | `Services/Songs/SongLinkResolver.swift` |
| Spoken forms („hab'“ → habe) | `Services/Songs/SongSpeech.swift` |
| Coverage and the missing words | `Services/Songs/SongVocab.swift` |
| Tutor prompts and parsing (pure) | `Services/Songs/SongPrompts.swift` |
| Line translations and explanations (shared loop) | `Services/Songs/SongLineTranslator.swift` |
| … on iOS (MLX, SwiftData) | `Services/Songs/SongTranslationService.swift` |
| What the fields mean (shared with Android) | `Models/SongFacts.swift`, `Services/SongRecord+Facts.swift` |
| The song's deck, its inspector | `Services/Songs/SongDeckStore.swift` |
| List, add sheet, reader, line sheet, edit sheet | `Features/Songs/` |
| Sync | `Services/Sync/Codecs/SongCodecs.swift`, `SyncKinds.song`, `Core/Records/SongRecords.swift` |
| Debug | `Features/Songs/SongDebug.swift` |
| Tests | `german-ai-flashcardsTests/SongTests.swift` |

## Ein Lied holen · Bringing a song in

- **A link** (`SongLinkResolver.resolve`), pasted into the add sheet (a `PasteButton`, so no
  pasteboard prompt):
  - Spotify `open.spotify.com/track/<id>` (also `/intl-de/`, and `spotify.link` short links,
    followed): the track page's `og:title` is the title and `og:description` reads
    „Artist · Album · Song · Year“. The page is fetched with a browser user agent.
  - YouTube (`watch?v=`, `youtu.be`, `shorts`, `music.youtube.com`): the public oEmbed endpoint
    gives the video title and channel. „Artist - Title (Official Video)“ is split on the dash; the
    bracketed furniture (official, video, lyrics, 4K, live…) and „| …“ tails are dropped; with no
    dash the channel is the artist („… - Topic“, „…VEVO“ trimmed).
  - Apple Music (`?i=<id>` or `/song/<name>/<id>`): the public iTunes lookup API.
  - SoundCloud (`soundcloud.com`, `m.soundcloud.com`; `on.soundcloud.com` short links are followed):
    the public oEmbed endpoint (`soundcloud.com/oembed?format=json&url=…`, no key) gives „Title by
    Artist“ and the uploader. The „ by <uploader>“ tail goes; otherwise the uploader is the artist,
    and a label's „Artist - Title“ is split like a video title (furniture dropped the same way).
    Profiles and `/sets/` say they aren't a song.
  - An album or playlist link says so (`SongLinkError.notATrack`).
- **The lyrics** come from [LRCLIB](https://lrclib.net): free, no key, run by its listeners.
  `LRCLIBClient.search(artist:title:duration:)` asks by track and artist first, then free text.
  `rank` keeps records with words (no instrumentals), shows identical lyrics once, and puts the
  asked-for title and artist, a length within a few seconds of the song's, and timed lyrics first;
  live versions and remixes drop. The search sends only the title and artist, with a user agent
  naming the app (LRCLIB asks for one). Plain lyrics are read (they keep stanza breaks); timed
  ones are kept too (`syncedLyrics`) for a read-along later.
- **Save or Save & translate** (`SongSaveBar`, under a result's lyrics and the paste form): the
  second opens the reader with `startTranslating`, which starts the line translation on appear.
  Shown only with a German tutor on the device (iOS `StoryStudyService.readyModel`, Android
  `TutorStore.available`); without one, Save stands alone with a line on where to get a tutor.
- **Pasted** lyrics are tidied (`SongText.cleaned`): labels like „[Refrain]“ on their own line go,
  blank-line runs collapse. A blank line starts a stanza.
- The same LRCLIB record (or the same title and artist) opens the saved song instead of saving
  it twice. ⋯ ▸ Edit the lyrics fixes a wrong line; a changed line loses its English (translations
  are keyed by the line) and the timed copy is dropped.
- **Copyright:** lyrics are fetched only when the learner asks, kept in their own store and
  iCloud, and never shared from the app. Whether App Review accepts lyrics from LRCLIB is
  untested; the paste path works without it.

### Saved already: no lookup

Before anything is fetched, `SongMatch.existing(link:)` compares the link with every saved song's
`sourceURL` by track (`SongMatch.linkKey`: Spotify/YouTube/Apple Music track id, SoundCloud track
page; share junk like `?si=` ignored). After a link is read (oEmbed, iTunes lookup) and before
LRCLIB, `existing(reference:)` checks title and artist. A search naming both title and artist
(`existing(query:)`) opens the saved song too; a title alone still searches. A saved song opens
straight away. A link's best match is pushed open as soon as LRCLIB answers (`previewMatch`); the
bar at the bottom has Back (to the other matches) on the left and Save / Save & translate on the
right, or one „Open the song“ for a song saved already.

### The list

A filter field (title, artist, album; word starts, ä = a), an order menu (Recently opened by
`lastOpenedAt`, Date added, Title) and „Show when added“ („Added today“, „Added 3 Dec“), all
`SongShelf` in SongFacts.swift. The order and the dates toggle are `@AppStorage`
(`songs.order`, `songs.showAdded`).

## Umgangssprache · Spoken forms

`SongSpeech` knows about 85 forms in four kinds: a letter left off („hab'“, „nich'“, „nix“, „grad“,
„'ne“, „grade“, „rum“, „drauf“), two words run together („gibt's“, „auf'm“, „haste“), regional („net“, „icke“, „wat“), and
contractions also written („aufs“, „unterm“). Two generic rules catch the rest: „X'“ is „Xe“
(„geh'“ → gehe), „X'n“ is „Xen“ („fahr'n“ → fahren), „X's“ is „X es“ („find's“). Forms that are
ordinary German without their apostrophe (the imperative „geh!“, „ihr könnt“) are only matched
with it.

- In the text they get the glossary's dotted underline. A form the text view sees as one word
  („nix“, „gibt's“) is marked as a word; one that only counts with an apostrophe at its edge
  („hab'“, „'ne“) is marked as a literal span, so „Geh!“ stays unmarked.
- A double-tap on one answers without the tutor (`knownTranslations`, only forms with English
  and unambiguous without their apostrophe: „hab“ → habe, never „geh“ → gehe).
- Listed under the lyrics with their written form and a one-line explanation.
- Counted written out (`SongSpeech.written`), so a „habe“ card covers „hab'“.

## Wie viel verstehst du? · Coverage

`SongVocab.report` runs the job ads' counter (`JobVocabAnalyzer.words`, CISTEM stems) over the
written-out lyrics. Left out: basic words (`GermanBasicWords`), phrases, and sung fillers
(`SongVocab.isFiller`: „oh“, „yeah“, „lalala“, one letter held; „Mama“, „Papa“ and „da“ are words),
and names (`SongVocab.names`: the artist's words, and a one-word capitalised title no Goethe list
knows, so „Pocahontas“ sung ten times isn't the top word to learn; „Haltestelle“ as a title still
counts).
**Known** (`SongVocab.knownWords`) = every card of every browsable deck plus each Goethe word
studied at least once in the Wortschatz box (`totalReviews > 0`; the box holds the whole list, so
unstudied words don't count). The share is of word uses, like the job ads'; the missing words are
sorted by how often they are sung. Recounted off the main actor after every save.

## Zeile für Zeile · Lines

- The section sits at the top of the reader, under the header: translating is what most songs
  are opened for. It hides once every line has its English.
- `SongTranslationService.translate`: distinct lines without English, eight at a time, numbered
  (`SongPrompts.translateUser`); a batch whose numbering doesn't all come back is asked again line
  by line. Saved after each batch; Stop keeps what came back. The line sheet translates its line
  alone (`only:`).
- `explain`: the line with the one before and after, at most three sentences (meaning, spoken
  forms, one point worth noticing). Kept per line (`lineNotes`); the footer says tutors can be
  wrong about songs.
- „with: <tutor> ▾“ under „Put the English under every line“ and „Translate again“ picks the
  tutor that translates this song: the shared `ModelPickerSheet` with `only:` the German tutors
  and Apple Intelligence (`SongTutorRule.offers`). Kept in `translationModelRaw`, so it syncs. On Android a menu of the tutors on the
  phone (`SongTutorMenu`); translating with one also makes it the phone's tutor (one llama.cpp
  model at a time).
- The tutor (`SongTutorRule.model`, SongTutor.swift): Apple Intelligence when it was chosen for
  this song and is on; else the song's or the story tutor if on disk
  (`StoryStudyService.followUpModel`); else Apple Intelligence when it's on (the no-download
  stand-in); else the tutor to download. Nothing starts a download. MLX tutors don't run in the
  simulator; Apple Intelligence does, so every tutor screen can be tried there.

### Apple Intelligence

Its default guardrails refuse ordinary lyrics („May contain unsafe content“). `SongTutor` (the
song features' `TutorGenerating`) asks it with `.permissiveContentTransformations`, Apple's
setting for transforming text the user brought in (`AppleIntelligenceService.generateText(…,
permissive: true)`); nothing else in the app changes. Probe (Dec 2026, macOS 27, 15 German songs
from LRCLIB, the shipped prompts, 8 lines a batch, `~/.hermes/cache/scratch/lyrics/fm3`):

| | default | permissive |
|---|---|---|
| Batches refused | 22 of 67 | 0 of 67 |
| Songs with a refusal | 7 of 15 (Leider geil, Schrei nach Liebe: every batch) | 0 |
| Lines translated | 321 of 489 | 481 of 489 (one batch lost its numbering) |
| Explain 4 lines / „What is this song about?“ (6 songs) | 2 of 12 refused | 0 of 12 |

Quality is the open question: its grammar notes can be wrong („Springerstiefel“ called a
shortened „Springerstöcken“, „verstrahlt“ translated „shining“). The footer's „tutors can be
wrong“ covers it; the German tutors stay first whenever one is on disk.
- English under the lines is on by default and toggled in the Songtext header
  (`songs.showEnglish`).

## Erklärungen · Several lines, and questions

- **Pick lines** (Songtext header, or ⋯ ▸ Explain several lines): each line becomes a tick row;
  a chorus sung twice is two places, picked by position (`SongFacts.lines(at:)`,
  `stanzaStarts`). The bar at the bottom shows the count and Explain (up to
  `SongPrompts.passageLimit` = 8). `SongPassageSheet` shows the lines with their English and
  asks `explainPassageUser` (the lines, their English, the line before and after; at most five
  sentences) on appear when they haven't been explained before; Explain again replaces it.
  Explained passages are listed under the lyrics („Erklärungen · Lines explained“).
- **Frag zum Lied** (a section under the lyrics, or ⋯ ▸ Ask about the song): `SongAskSheet`, a
  question field, four suggested questions, and every question asked, newest first.
  `askUser` sends each distinct line once (≤ 2,400 characters) and the last two questions and
  answers; the answer comes from the lyrics, and the prompt forbids invented facts about the band.
- Both are kept in `lineNotes` (`SongNoteKey`): a passage under its lines joined by a line break,
  a question under „? “ + the question. No model, codec or sync change; older builds look notes up
  by one line and never see them. Asking a question again replaces its answer (`upsert`).
- `SongLineTranslator.isTranslatingSong` keeps the top translate section's progress bar to whole-
  song runs, not a passage or a question.

## The deck

`SongDeckStore` (the `JobDeckStore` twin): „Lied: <title>“, `generatorRaw = "song"`
(`DeckKind.song`, browsable, `music.note` in the Library), id derived from the song's
(`SyncSingletonDecks.linkedDeckID`, kind "song"). A saved word gets the line it was sung in as its
example. Collect mode, the Pencil and the save sheet are the job ads' (docs/JOB_PREP.md ▸
Sammeln): `JobVocabSaveSheet` takes a `VocabOwnDeck` for a source other than a posting (title,
footer, „In the song:“, song decks first, a new deck is a song deck, the coach hand-off tagged
`song`, the song's lookups fill the English).

## Sync

`Song` is in `SyncRegistry` (`SongCodec`, `SyncKinds.song`): `readingSeconds` a counter,
`updatedAt`/`lastOpenedAt` max, `lookups` / `lineTranslations` / `lineNotes` merged entry by entry
on the German, the rest last-writer-wins. Android's `SongRecord` (`Core/Records/SongRecords.swift`)
writes the same payload: golden rows `Song full` / `Song paste` in `sync_golden.json`, checked by
iOS `SyncGoldenTests` and core `SyncRecordTests.songsMatchIOS`. Not yet in `android_golden.json`
(`AndroidGoldenTests.notYetInGolden`).

## Android

Hören ▸ Lieder · Songs and Library ▸ Reading ▸ Songs, the same screens and labels as iOS.

**Shared (DieKarteiCore, one copy for both apps):** `SongLyrics`, `SongLinkResolver` (URLSession
through FoundationNetworking; Android finds a link inside shared text with a regex, Foundation
there has no `NSDataDetector`), `SongSpeech`, `SongVocab` (its SwiftData `knownWords` is iOS's
`SongVocab+Platform.swift`), `SongPrompts`, `Models/SongFacts.swift` (`SongSourceKind`,
`SongLineGloss`, the derived members `Song` and `SongRecord` both get: stanzas, untranslated
lines with the echo check, `english(for:)`, `knownTranslations`; `SongMatch.existing`), and
**`SongLineTranslator`**: the line-by-line loop (batches of 8, numbered parse, echo check,
one-line retry, Translate again, Explain) on `TutorGenerating`. iOS's `SongTranslationService` is
now a thin wrapper that runs it on MLX with a SwiftData host (`SongModelHost`); Android runs it on
llama.cpp (`TutorStore`) with `SongRecordHost`. Tests on a scripted tutor:
`DieKarteiCore/Tests/.../SongLineTranslatorTests.swift`.

**Android files:** `DieKarteiAndroid/Sources/DieKartei/SongLibrary.swift` (records, the song's
deck with iOS's linked id, saves, known words, `SongWordInspector`, `SongRecordHost`) and
`SongViews.swift` (list, add sheet, preview, paste form, reader, line sheet, edit sheet). The save
sheet is the job ads' (`JobVocabSaveSheet(picks:songID:)`).

**Differs from iOS:**
- The iOS view files read SwiftData and MLX, so Android has its own copies of the screens.
- The reader is word by word (`TappableGermanText`): no phrase selection, no Pencil, no „save
  phrase“ sheet; Collect taps single words, and the line sheet picks a whole line. Spoken forms
  are underlined (no dotted underline in SkipUI).
- Add sheet: a paste button reads the clipboard (no `PasteButton`); the keyboard closes with
  its Search key, a scroll, or Done in the title bar while typing (Android keyboards have no
  accessory bar).
- No „How to read along“ help (its gestures are iOS's).
- The tutor is the phone's chosen GGUF tutor (`TutorStore.available`); without one the sections
  say to download it under Settings ▸ Model & Downloads. Nothing starts a download.

## Debug

`-songs.debugOpen list|song|collect|line|save|import|select|passage|ask` seeds „[debug] Haltestelle“ (lyrics written
for it, with spoken forms; every line's English and one note canned; two words in its deck; one
lookup; refused while iCloud Sync runs) and opens: the list, the reader, the reader in Collect
mode with three words picked, the reader with a line's sheet up, the save sheet for the picks, or
the add sheet with an Apple Music link that it resolves and searches (network), the reader with
three lines picked, the canned passage's sheet, or the question sheet (one passage and two
questions canned). Add `-songs.debugTitle Haltestelle` to seed it without the „[debug]“ prefix (docs screenshots).

## Later

- A share extension, so Share ▸ Die Kartei in Spotify or YouTube opens the add sheet (the
  resolver already takes a shared text with a link in it).
- Read-along with the timed lyrics: the current line highlighted while the song plays. Needs the
  playback position, which only Apple Music gives an app (`MPMusicPlayerController`); Spotify and
  YouTube don't.
- A gap-fill (Lückenlied) in the Hören room: the lyrics with the learner's deck words blanked,
  filled in while the song plays in another app.
- Subtitles for shows and films (`.srt`/`.vtt`, ARD/ZDF Mediathek) through the same reader and
  coverage, with a deck to study before an episode.
- Android: a share target (Share ▸ Die Kartei from Spotify), and the song golden in
  `android_golden.json`.
