# Die Kartei — repo orientation

SwiftUI iOS app for learning German with on-device AI tutors. Solo developer; in-app copy is
German for identity words and headings, plain English for explanation.

## Other instruction files

- `training/CLAUDE.md` — the ML fine-tune subproject (data rounds, eval suites, GPU-pod lessons).
  Its rules apply under `training/` only.
- `docs/DEPLOY_SETUP.md` — how builds reach TestFlight and the App Store (`scripts/deploy.py`).
- `AppStore/README.md` — the product page: description and keywords (`scripts/metadata.py`),
  screenshots (`scripts/screenshots.py`), and where What's New fits.
- `docs/GAMIFICATION.md` — XP, pyramid, placement quiz, streaks; debug launch arguments live here.
- `docs/LEARNER_MEMORY.md` — the persistent learner profile and coaching memory.
- `docs/SHORT_STORIES.md` — story mode and on-device illustrations.
- `docs/CLOUD_PICTURES.md` — cloud pictures on the learner's own OpenRouter account (Muse Image,
  Nano Banana): sign-in, the picture-source seam, error policy, invariants, a deck run in the
  background (the app-wide picture pill), the probe, debug args.
- `docs/JOB_PREP.md` — job-posting capture and interview prep; Sammeln (collect words in bulk: tap,
  select, or mark with the Pencil, then one save sheet) and Häufige Wörter (the word count across ads).
- `docs/CLASS_NOTES.md` — Deutschkurs: courses, class entries, handouts, homework, the per-course deck,
  the onboarding (setup intro + the self-ticking "Erste Schritte" checklist).
- `docs/WORKSHEETS.md` — Übungen: a lesson PDF's exercises as homework. The parser (and what iOS
  PDFKit does differently), answering in the app or on the slide with the Pencil, the export of her
  slides filled in, the optional check (key → article rules → tutor; handwriting confirmed first),
  her Lösungen pages read as that key (samples never grade) and shown on the slide on request, words to the deck, "Open in Die
  Kartei" for a PDF. Never commit a teacher's PDF.
- `docs/DOCUMENT_DECKS.md` — flashcards from a document: the vocab-sheet pairer (two, three or four
  columns, page by page), picking the pages, phrase picking, a document from a link, the kept
  original, decks on a course.
- `docs/PHRASES.md` — phrases as flashcards: the one-word-or-phrase rule (`CardKind`) every save
  path uses, `wordType "phrase"`, why a phrase never gets an article or a dictionary check, the
  gap face (which word hides, the four choices, grading per mode), where phrase cards come from
  (Save phrase → deck, the answer key's Wortgruppen, German-explanation tables, sentence cards).
- `docs/SCHREIBBLATT.md` — Schreibblatt: the handwriting sheet (Vorlage + writing tables), the one
  renderer behind the Pencil canvas and the printable PDF, the four-lens word picker, the
  PencilKit traps, formats (Hochformat, Querformat 2×2, endless grids, Einzeln), paper styles, the shared
  Pencil controls (the dock in place of the system tool picker, pens and colours, the wrist
  guard, circle to erase), the Spickzettel (the words floating over the sheet, following the pen),
  Weiter/Zurück on the dock and the nudge after a written table (wrist guard on), snapping to
  tables, the Einzeln format (one table at a time), the flashcard checkpoints, adding more of the
  deck after them, and the way on, Abschließen (die Figur cheering, the writing numbers),
  Schreib es (write a missed flashcard by hand, iPad only), and the reusable Pencil surface every drawing screen runs on
  (`PencilPaper`/`PencilSurface`/`PencilPad`, full-screen hand-off, drawing mode hiding the tab bar).
- `docs/WORTSCHATZ.md` — the Goethe word box: merged index, one SRS deck, sessions, status, debug args.
- `docs/KASUS.md` — the Grammatik case path: units, story format and targets, validator, exercises and right/wrong feedback, rich-text markup, the 3D ending blocks (Endungs-Werkstatt, Bau das Wort), Verlauf, GrammarRoute, coach rules, adding a story, tutor-written stories (planner, gate, fallback, Kasus Lab, Mac probe), tests, debug args.
- `docs/GRAMMAR_EXERCISES.md` — the exercise framework every grammar drill shares: the registry
  (`KasusRoundStep` + meta + `KasusDrillKind`), one shell + modules, `GrammarTopic` (the case path and
  Reflexive Verben), bundled content packs with their gate and golden numbers, adding a kind / a
  topic / a pack, the debug launch arguments.
- `docs/PREPOSITION_3D.md` — the 3D preposition scenes and die Figur.
- `docs/VERB_PREPOSITIONS.md` — Verben mit Präpositionen: 42 verb pairs in the preposition hub's
  second track (cards, drills, Die Falle), their data, the baked 3D scenes, and what is still open.
- `docs/theme-upgrade.md` — the AppTheme system and its invariants.
- `docs/MEMORY.md` — the memory budget, the one-heavy-resident invariant, Settings ▸ Speicher
  (crash/memory log), and how to measure on a device.
- `docs/ICLOUD_SYNC.md` — iCloud Sync on CKSyncEngine: why not SwiftData mirroring, the invariants
  (per-device counters, canonical ids, `cloudKitDatabase: .none`), merge rules, Development vs
  Production, the one-time schema deploy, and models being per device (`ModelHandoff`). Adding a field to a
  synced model means adding it to its codec.
- `docs/MACOS.md` — the Mac app: the same target compiled for macOS, `App/MacCompat.swift` stand-ins,
  Mac twins of the UIKit-wrapped views, what's hidden or different on the Mac, and the Schreibhilfe
  (the keyboard's Mac stand-in: Services menu items + a floating panel). Wrap every
  `import UIKit` in `#if canImport(UIKit)`, and keep the iOS build green.
- `docs/MAC_PICTURES.md` — Mac-only picture models (Z-Image Turbo, FLUX.2 klein via the vendored
  `KarteiDiffusion` package; keep mlx-swift on the tutors' 0.31 pin) and "Draw on my Mac" (a phone
  orders pictures through iCloud sync, the Mac draws them). Has the merge map for cloud pictures.
- `docs/SPIELE.md` — the Spiele room: Galgenmännchen, Wortsuche and the Einsetz-Kreuzworträtsel,
  the shared word layer and setup screen, the umlaut/ß rule, the two grid generators, scoring,
  the three motifs, debug args.
- `docs/ZEICHNEN.md` — the Zeichnen room: pictures per word (Bildermappe, `WordArtwork` keyed by
  word, not card), styled cloud pictures (`WordArtStyle`), Schnellskizze (timed recall/copy runs,
  keep-or-let-go review, sets, coach-picked weak words), Atelier (PencilKit studio brush, tracing
  layer, halftone finishes; the Metal brush engine is phase 2), Malen nach Zahlen (the on-device
  numbering), drawing stats, sync, debug args.
- `docs/SCHREIBEN.md` — the Schreiben room: Tagebuch (any language, opt-in coach hand-off) and
  Aufsatz (prompt bank, tutor check sentence by sentence with its gates, app-computed score), the
  keyboard editor and the Pencil page with "Read my handwriting", self-report notes on the profile,
  lookups to the writing deck, the Today nudge, debug args.
- `docs/HOEREN.md` — the Hören room: Zahlen-Diktat (the hand-written German number speller, never
  `.spellOut`; the answer parser; confusion classes), Diktat (bundled or course sentences only, the
  word-by-word scorer with ending vs word misses, slips via `noteSlips` and never `applyDrillResult`),
  Stories ▸ Hören as predict → listen with the text hidden → summary → compare with key points
  (self-ticked; the tutor judge is DEBUG-only until `training/GIST_PROBE.md` is read), `HoerenRound`
  + sync, the day counter, debug args.
- `docs/STAMMTISCH.md` — Stammtisch chats: app-injected topic changes every third turn, the reply
  timer and the silent turn (`tutorMovesOn`, a hidden `(…)` line), generated background noise
  under the tutor's voice only, one-tap listener phrases, `stammtischData` on the chat.
- `docs/FSI_DLI_ROADMAP.md` — the checklist of features borrowed from the US government language
  schools (Hören room: Zahlen-Diktat, Diktat, gist; answer time; Stammtisch; Förderplan; the
  loop around a class or tutor session), plus the queue of sources still to read. Every item
  has a source mark; a shipped item is ticked there and adds its clause and citation to
  Settings ▸ Sources.
- `docs/FUTURE_FEATURES.md` — ideas not yet built.
- `docs/ON_DEVICE_AI.md` — planned features that use the models as instruments (the tutor as a
  scorer, read-aloud, Lautpaare, Nacherzählen, Bild beschreiben): status table, where each one's
  docs go when it ships. Audit, wireframes and probes in `docs/on-device-ai/`.

## Android: one behaviour, two apps

The Android app (`DieKarteiAndroid/`, Skip Fuse) runs the iOS app's own Swift wherever it can:
`DieKarteiCore` symlinks ~100 Foundation-only files from `german-ai-flashcards/`
(`DieKarteiCore/core_files.txt`). Rules, so the two apps keep behaving the same:

- **Logic goes in a shared file, screens only show it.** Scheduling, scoring, what a round logs,
  merge rules, ids and prompts belong in a Foundation-only file (no SwiftUI, SwiftData, UIKit,
  `@Model`), with the platform part behind a small protocol or host the way
  `ConversationSession`/`ConversationHost` and `StudyDayCounts` work. Don't write the same rule
  twice, once per app.
- **Settings in shared code go through `SharedDefaults.store`**, never `UserDefaults.standard`:
  on Android the shared package's own `UserDefaults.standard` is a separate file the app never
  writes, so a setting would silently read its default. Keys are the iOS ones.
- **Never add an Apple-only import to a file in `core_files.txt`.** Split the Apple part into its
  own file instead. `python3 scripts/core_sync.py --check` names any listed file that broke.
- **Synced data has one format.** Adding a field to a synced model: the codec, the record in
  `Services/Sync/Core/Records/`, and `sync_golden.json` (docs/ICLOUD_SYNC.md says how). The study
  day: `StudyDayParityTests` on iOS. What Android's stores write is pinned too:
  `DieKarteiAndroid/Tests/KarteiStoreTests/android_golden.json`, which iOS's
  `AndroidGoldenTests` applies through the codecs. If the Android test says Android writes
  something else now, regenerate it (`ANDROID_GOLDEN_WRITE=1`, see the test's header), review the
  diff, and run the iOS test before pushing.
- **Settings use the iOS keys and defaults** (`wortschatz.newPerDay`, …); put them in a
  Foundation-only file when Android needs them.
- **Check before pushing:** `scripts/check_android.sh` (about 20 s; `--full` adds the Android
  store tests). The pre-push hook runs it when a push touches shared code; enable it per clone
  with `git config core.hooksPath .githooks`. Skip once with `SKIP_ANDROID_CHECK=1 git push`.
- What Android has and lacks, and the plan: `docs/ANDROID_PARITY_AUDIT.md`,
  `docs/android-parity/`, `ANDROID_PORT.md`.

## Docs site maintenance

Do this whenever you add a feature or change one a learner would notice, in the same change as the
code, like What's New. The docs site (`docs-site/`, rules in `docs-site/CLAUDE.md`) shows every
feature with screenshots; a feature missing from it, or a page that no longer matches the app, is a
bug.

1. Find the page: `grep -rn "<the screen's on-screen label>" docs-site/content/docs`. Page per
   area is in the page-code table in `docs-site/CLAUDE.md`. A new room or area gets a new page
   (and its entry in that folder's `meta.json`).
2. Update the copy: what it does, with the app's own labels. What it needs (no AI, Apple
   Intelligence, the German tutor, pictures, iPad + Pencil) goes in the tags (step 3), not in the
   text; write a need only when the badge can't say it. Remove what's gone; say what isn't built.
3. Update the section's `<Tags of="…" />` (needs, skill, level, device, own, leaves, wip), checked
   against the code. A new `##` section gets a tags line.
4. Screenshots: if a screen a shot shows changed visibly (layout, labels, new controls), retake it.
   For a new screen, add a `<Shot>` slot with the next free number on that page and a capture
   note. Take the shot when you can (simulator recipe on this Mac:
   `~/.hermes/skills/software-development/product-docs-site/references/app-screenshots.md`;
   600px-wide JPEG at `docs-site/public/screens/<id>.jpg`, status bar 9:41,
   `-screenshots.debugFill 1`); otherwise leave the slot as a placeholder, and say so.
   A slot whose old image is outdated gets `retake`. Never renumber ids.
5. If a debug launch argument or seeder is needed to reach the screen, add it and name it in the
   capture note.
6. Check from `docs-site/`: `npm run tags && npm run shots && npm run build` (Node: prefix
   `~/.hermes/tools/node-*/bin` on this Mac). Regenerate the capture list with
   `npm run shots -- --md`.

If the feature was planned in a plan doc (`docs/ON_DEVICE_AI.md`, `docs/FUTURE_FEATURES.md`,
`docs/FSI_DLI_ROADMAP.md`), set its status there and take it off the docs site roadmap
(`docs-site/content/docs/roadmap.mdx`) in the same change.

Tell the user which pages changed and which screenshots still need taking, and where (simulator,
Mac, or a device with the German tutor or Pencil).

## What's New maintenance

Do this whenever you ship a change a learner would notice. The app shows release notes from
`german-ai-flashcards/Resources/whats_new.json` (Settings ▸ About ▸ What's New, and once at launch
after an update). Deploy stamps the file; you only ever add bullets.

**Hard cap: 4000 characters per version.** App Store Connect rejects more, and deploy stops.
Until a version is live on the App Store, every TestFlight build's `unreleased` bullets merge into
it, so all of them share one 4000-char budget. Keep a version to about 15 bullets (~2500 chars)
so later builds still fit. `python3 scripts/whats_new.py render <version>` prints the shipped text.

1. Open `german-ai-flashcards/Resources/whats_new.json`. If the first entry is not
   `"version": "unreleased"`, add one at the top: `{ "version": "unreleased", "highlights": [] }`.
2. One highlight per feature, not per change:
   `{ "title": "…", "detail": "…", "symbol": "<sf symbol>" }`
   - First look for a bullet on the same feature in `unreleased` and the newest version. A
     follow-up, fix or polish is not a new bullet: fold it into the `unreleased` bullet's
     `detail`, or skip it if the feature's bullet already has a version.
   - Learner-facing, one sentence of at most ~30 words, no jargon and no file names. Say what
     they can do now.
   - Titles read like the app's headings: a German identity word with its English, e.g.
     `"Lernpyramide · Learner pyramid"`, then plain English `detail`.
   - `detail` and `symbol` are optional. A symbol must be a real SF Symbol name.
3. Never write `version` or `date`, and never edit an entry that already has a version unless
   the user asks you to trim one that isn't on the App Store yet. `scripts/deploy.py` renames
   `unreleased` to the shipping version, merges later bullets into it across TestFlight builds,
   and sends the same text to TestFlight and the App Store.
4. Run `python3 scripts/whats_new.py check` before you finish. It fails when a version is over
   the cap, and warns when `unreleased` plus the newest version would be. Either one means
   consolidate, not add; tell the user if trimming needs an already-versioned entry.

Simulator: `-whatsNew.debugForce 1` raises the launch sheet (DEBUG only; one presenting launch
argument per launch).
