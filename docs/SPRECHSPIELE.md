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

(Build notes: files, invariants, debug args, measured numbers. Owned by the games branch.)

## B. Conversation upgrades

Built on `sprechspiele-voice`. Three switches, all **off by default** (a new behaviour of the
chat goes in as a setting): the conversation setup screen's „Voice in the chat“ section
(`ConversationVoiceSection`, shared with Android) and Settings ▸ Conversation (the same section,
the same keys). Hands-free can also be switched in the chat's ••• menu.

| Setting | Key | What it does |
|---|---|---|
| Hands-free turns | `chatHandsFree` | The mic opens when the tutor's voice ends; a pause sends the turn. |
| Fillers while the tutor thinks | `chatThinkingFillers` | „Hmm, mal sehen …“ when a reply takes over a second. |
| German words in the German voice | `chatMixedLanguageVoice` | An English reply's German parts in the German voice, the English in an English voice. |

**Where the logic lives.** All three rules are pure and shared (DieKarteiCore, tests in
`DieKarteiCore/Tests/…/ConversationVoiceTests.swift`, 31 tests): `Services/Tutor/ConversationVoice.swift`
(`ConversationVoicePrefs`/`Options`, `ThinkingFillers`, the `HandsFreeLoop` state machine,
`ConversationVoiceTiming`, `SpeechActivityReporting`, `ScriptedSpeechInput`) and
`Services/MixedLanguageSpeech.swift` (`MixedLanguageSegmenter`, `SpokenSegment`, the
`MixedLanguageSpeaking` voice protocol). `ConversationSession` drives them, so iOS and Android
behave the same. Platform glue: iOS `AppSpeechOutput` (ConversationEngine.swift) + `EnglishVoice.swift`;
Android `GermanVoicePlayer` (SpeechPlayer+Platform.swift) + `GermanVoice.speakEnglish/hasEnglishVoice`.
UI: `HandsFreeBar` (shared view, above the mic), the filler line under the typing dots, the menu
switch (iOS `ConversationView`, Android `GespraechChat`).

**Fillers.** `ThinkingFillers`: seven general ones („Hmm, mal sehen …“, „Moment …“, „Also …“,
„Lass mich überlegen …“, „Na ja …“, „Einen Moment …“, „Hm, warte …“) plus „Gute Frage …“ / „Hm,
gute Frage …“ only after a question. Never the same one twice in a row. Said only when the tutor's
voice is on (auto-play, not typing), after 1 s of waiting, once a turn. The reply never cuts into
it: a reply that lands mid-filler waits (`pendingPlay`) and plays when the filler ends.

**Hands-free.** `HandsFreeLoop` stages: off → waiting → tutorSpeaking → settling (0.5 s for the
speaker's tail) → listening → waiting … The invariant: the mic never opens while the tutor or a
filler speaks (`mayOpenMic` only from `settling`; any playback closes an open hands-free mic
first). The learner's turn ends after 1.6 s with nothing new heard (the transcript doesn't change
and the input doesn't report a voice coming in); 30 s with nothing heard rests the loop
(„Hands-free paused. Tap the mic to go on.“). Ways out: Pause on the bar (Go on to resume), a tap
on the mic (sends now), typing, or the menu switch. With the tutor's voice off the mic opens as
soon as the reply lands. A chat opened (or switched to speaking) on the tutor's line opens the mic.
- *Stammtisch's reply timer*: it used to stop whenever the mic was open, which hands-free would
  have made permanent. Now (`HandsFreeLoop.waitingOnLearner`, used by the shared `StammtischBar`) it
  counts while the hands-free mic has heard nothing and stops at the first word. At zero the mic
  closes and the tutor moves on (`tutorMovesOn`); the loop carries on after its line. In a chat
  with a timer the 30 s rest doesn't apply (the timer decides). Listener phrases stay tappable
  while the hands-free mic waits (they take the turn).
- Pub noise already plays only under the tutor's voice, so it never reaches the open mic.

**Mixed-language voice.** No new voices: the English voice is one already on the device (iOS
`EnglishVoice`: the best-quality voice of the learner's own English, else en-US, en-GB; never a
novelty or Personal Voice; Android: the engine's `Locale.US`). Without one, replies are read as
before. `MixedLanguageSegmenter` only decides which stretch is which language; it never changes
text, and the tutor's prompt is unchanged (no marker asked for, see B2). A reply without an
English clause stays one German segment (today's reading). In an English reply: quoted or
emphasised stretches („…“, “…”, "…", «…», *…*, **…**, _…_) are German unless they read as English
(a gloss after „means“/„or“); a clause of its own that reads German (after a colon) is German;
single words with ä ö ü ß, or a capitalised mid-sentence word with a German ending, are German.
iOS reads the segments through `SpeechService`'s queue (each its own `voiceIdentifier`, offsets
kept for the read-along highlight); Android chains them through `GermanVoice`. Applied where tutor
replies are read aloud: the conversation (auto-play and the bubbles' play buttons). The app's other
read-alouds speak German only (cards, stories, songs, hints, corrections), so nothing else changed.

**Debug (simulator: no microphone, no MLX).** `-conversation.debugVoice listening|filler|paused|live`
opens a seeded chat on Apple Intelligence with `ScriptedSpeechInput` (canned German, word by word):
`listening` holds the hands-free mic open with a line coming in, `filler` holds the thinking state
with a filler, `paused` holds the rest state, `live` runs the real loop. Add `-chatHandsFree 1`,
`-chatThinkingFillers 1`, `-chatMixedLanguageVoice 1` for the settings. Setup screen:
`-conversation.debugOpenSetup 1`. Android (no launch arguments): put
`<string name="conversation.debugVoice">live</string>` in `shared_prefs/defaults.xml`; every chat
then gets the scripted mic.

**Verified.** Core tests (fillers, the loop incl. never listening during playback, the Stammtisch
timer, a session going round hands-free with a scripted mic and voice that log any overlap, the
segmenter on tutor-shaped replies). iOS `ConversationVoiceIOSTests`, `StammtischTests`. Simulator
screenshots of the setup, listening, filler and paused states. Android emulator: the setup section,
a chat going round hands-free with the scripted mic and the E2B tutor (see C for the run).
**Needs Kyle's phone:** the real mic reopening after the voice with the speaker on (no echo of the
tutor heard), the 1.6 s pause feeling right, the two voices in a real English explanation, and the filler
on Android (not seen on the emulator run; iOS shows it).

## C. Parakeet on Android

**Runtime: sherpa-onnx** (k2-fsa, Apache-2.0), `com.github.k2-fsa:sherpa-onnx:v1.13.0` from
JitPack (added in GermanVoice's `skip.yml`, with the JitPack repository in its `settings:` block).
Chosen after a short spike: its int8 ONNX export of Parakeet is public on Hugging Face, the Android
AAR has a plain Kotlin API (`OfflineRecognizer`, `Vad`) the transpiled GermanVoice module calls
directly, and the same files run in Python on the Mac for the comparison below. The Gallery route
(MediaPipe `AudioTranscriber` / LiteRT-LM with `parakeet_tdt_0.6b_v3_5s_i8_stateful.litertlm`) is
public too (litert-community/parakeet-tdt-0.6b-v3, 614 MB), but needs the LiteRT-LM runtime, which
the Android port had already ruled out for the tutors. The AAR adds 33 MB of arm64 libraries
(onnxruntime 26 MB); the APK went from ~255 to 259 MB.

**Model** (an optional download on Settings ▸ Model & Downloads ▸ Speech recognition, with size,
Download / Stop / Resume, Delete and „Listen with Parakeet“, on by default once downloaded):

| File | Repo @ revision | Bytes |
|---|---|---|
| encoder.int8.onnx, decoder.int8.onnx, joiner.int8.onnx, tokens.txt | `csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8` @ `ed5d745` | 652,282,294 + 11,845,274 + 6,355,277 + 93,939 |
| silero_vad.onnx (voice detector) | `csukuangfj/vad` @ `fba88cd` | 1,807,522 |

672 MB in all, pinned revisions, each file checked by size and SHA-256 (`ParakeetCatalog`, core,
tested), downloaded by the tutors' `GGUFDownloader` (resumable, a user-initiated transfer) into
`files/models/parakeet-tdt-0.6b-v3-int8/`.

**Licence and credit.** Parakeet TDT 0.6B v3 is NVIDIA's, **CC BY 4.0** (attribution required);
the ONNX conversion is the sherpa-onnx project's; Silero VAD is MIT; sherpa-onnx is Apache-2.0.
Credit line for Settings ▸ Sources & Credits and the Quellen page (`ParakeetCatalog.attribution`):
„Speech recognition on Android: Parakeet TDT 0.6B v3 by NVIDIA
(huggingface.co/nvidia/parakeet-tdt-0.6b-v3), licensed CC BY 4.0, converted to ONNX (int8) by the
sherpa-onnx project (k2-fsa, Apache 2.0). Voice detection: Silero VAD (MIT).“ Not added to the
credits screen here (part D owns it).

**How it listens** (`GermanVoice/ParakeetEar.swift`, transpiled): `AudioRecord` (16 kHz mono,
`VOICE_RECOGNITION`, gain up to 8× for quiet input) → Silero VAD (threshold 0.45, 0.3 s of silence
closes a stretch, stretches over 12 s split) → each stretch, with 0.3 s of lead-in from the turn's
tape, transcribed on a worker thread → final text per stretch, folded by the shared
`SpeechTranscript`. While a voice is coming in the transcript ends in „…“ and the input reports
`hearsSpeech`, so the hands-free pause never ends a turn mid-sentence. `transcribeFile` runs a WAV
through the same detector and recognizer.

**The shared entry point** (`DieKartei/GermanListener.swift`): every Android screen that listens
asks `GermanListener.makeInput()` for its `SpeechInput`: `ParakeetSpeechInput` when Parakeet is on
the phone and switched on, else `AndroidSpeechInput` (Android's SpeechRecognizer); when Parakeet
can't load for a turn, `ParakeetSpeechInput` hands that turn to Android's recognizer by itself.
`GermanListener.prepare()` loads it ahead of the first turn (a listening screen calls it when it
opens), `release()` lets it go when the screen closes, `transcribeFile(path:)` turns a recorded WAV
into text (nil → the caller keeps `GermanEar.recognizeFile`). The conversation uses it now. **At
integration:** the games' Speak modes swap their one-line seam for `GermanListener.makeInput()`
(+ `prepare()` on the game's start, `release()` when it ends); Verstanden? (branch on-device-ai)
calls `GermanListener.transcribeFile(path:)` first in its `ReadAloudRecognizer` and falls back to
`GermanEar.recognizeFile` on nil. `GermanEar.swift` and `GermanMic.swift` here are byte-identical
to on-device-ai's (for the comparison), so that merge doesn't conflict on them.

**Measured on the emulator** (Medium_Phone_API_37.0, arm64, 8 GB, CPU, 4 threads; the WAV probe:
the same detector and recognizer as the mic; 24 clips of the same 12 learner-style sentences, 99
words a set, `say -v Anna` (natural voice) and `say -v Flo` (Eloquence, robotic), 16 kHz WAV):

| | Anna, WER | Flo, WER | Speed |
|---|---|---|---|
| Parakeet | **1 / 99 (1.0 %)**: only „20“ for *zwanzig* | 112 / 99: heard as English | 3.7 s for 78.9 s of audio (RTF 0.047); load 6–9 s |
| Android's recognizer (file, on device → online) | 5 / 99 (5.1 %): lost „Ich“, „7:30 Uhr“ | 86 / 99 | — |

Mac (Python sherpa-onnx, same files, no VAD): Anna 3/99, Flo 120/198 words as English, RTF 0.03.
**Parakeet detects the language itself and can't be told „German“**: speech it finds un-German
(the robotic voice; on the Mac an English voice reading German, 83 % WER) comes back as English
words. Learners with a strong accent may meet this (C1). The first probe lost the first word of
two clips („Am“, „Im“) to the voice detector; the 0.3 s lead-in fixed it.

**Memory** (emulator, `VmRSS` / `dumpsys meminfo`): app 336 MB → E2B tutor loaded 3,321 MB →
Parakeet loaded too 3,962 MB (+641 MB) → after 24 clips 4,078 MB (PSS 4.05 GB), 3.6 GB still
available of 8 GB. Parakeet alone: +700 MB loaded, +820 MB after use. **Rule** (in the spirit of
docs/MEMORY.md, where the one-heavy-resident invariant is about the tutor and the picture model):
Parakeet may sit beside the tutor, but only while a listening screen is open (`prepare` on open,
`release` on close; the chat releases it when it closes), and it won't load with less than 1 GB
free (`ParakeetStore.loadFloorBytes`): that turn uses Android's recognizer instead. Loading per
listen was ruled out: 6–9 s each time.

**Verified on the emulator:** the download from the models screen (all five files checked), the
switch, the WAV probe (`[asr-probe]` lines in logcat; `files/asr-probe/*.wav`, button under the
Parakeet row in debug builds or `<string name="parakeet.debugProbe">parakeet,ear</string>` in
defaults.xml, `tutor` in the list loads the tutor first for the memory reading), a conversation
with hands-free on. The emulator runs `-no-audio`, so the live microphone path (AudioRecord → VAD)
was not heard by a person here. **Needs Kyle's Pixel:** a real spoken turn through Parakeet, its
latency at the pause, and German with his accent (C1).

## D. Credits

(Build notes. Owned by the sources branch.)

## Open questions

Numbered, one line each, with today's behaviour and the choice. Prefix: A games, B conversation,
C Parakeet, D credits (A1, B2 …). Answered ones move to the decisions list above.

- B1. The three chat switches are off by default (hands-free, fillers, German words in the German
  voice). Keep, or turn „German words in the German voice“ on for everyone (it only changes replies
  that are mostly English)?
- B2. German inside an English reply is found from quotes, umlauts and German clauses; the tutor's
  prompt is unchanged. Keep, or ask the tutor to put German in „…“ whenever it writes English (more
  reliable, but one more line in every chat prompt)?
- B3. One filler a turn, after 1 s. Keep, or a second one when the reply takes over ~6 s (E4B on
  the phone)?
- B4. Hands-free sends the turn after a 1.6 s pause and rests after 30 s of silence. Keep, or make
  the pause adjustable (slower speakers)?
- C1. Parakeet guesses the language itself and writes English when German sounds too foreign (a
  robotic voice came back as English words; Android's recognizer, fixed to German, stayed German).
  Keep Parakeet as the default once downloaded, or check each stretch and, when it reads as English,
  hand it to Android's recognizer?
- C2. Parakeet stays loaded (~700 MB) while a chat or game is open and is let go when it closes. On
  a phone with little free memory, leave it out for that turn (today) or unload the tutor while
  listening?
- C3. „Listen with Parakeet“ is on as soon as it's downloaded. Keep, or ask once after the download?

