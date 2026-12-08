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
