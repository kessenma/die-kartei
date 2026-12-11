# docs-site: Die Kartei docs

Static docs site for Die Kartei: what each feature does (with app screenshots), plus the work in
progress for builders (the Android port, sync, the roadmap). Fumadocs on Next.js, exported with `output: 'export'`, served by
nginx. Copied from the Firstline docs (`firstline-emr/apps/docs`), with the PocketDev docs'
illustration style.

## Layout

| Path | What |
| --- | --- |
| `content/docs/**.mdx` | Pages. Frontmatter: `title`, `description` |
| `content/docs/**/meta.json` | Sidebar order; the root uses `---Label---` separators and `...folder` |
| `components/illustrations/` | One Bauhaus picture per page, in the app's gender colours (`shared.tsx`) |
| `components/mdx.tsx` | Components available in MDX without imports (Callout, Steps, Cards, the illustrations) |
| `components/shot.tsx` | `<Shot>` / `<Shots>`: screenshot slots, a placeholder until the image exists |
| `lib/tags.ts` | Tag ids, labels and rules; `scripts/tags.mjs` (`npm run tags`) checks the pages |
| `scripts/shots.mjs` | `npm run shots`: every slot and whether its image is in (`-- --md` writes `SHOTS.md`) |
| `app/global.css` | Theme: the app icon's blue, Geist, DM Serif headings |
| `lib/shared.ts` | Site name, URL, GitHub repo for "Edit on GitHub" |
| `components/app-store-badge.tsx` | Apple's official App Store badge (sidebar footer, with Apple's credit line) |

Shared images (app icon, App Store badges) come from the repo-root `brand/` folder: `npm run
brand` (run by `dev`/`build`) copies them into `public/`, gitignored, so edit them in `brand/`
(see `brand/README.md`). Icons are Lucide (`lucide-react`), like the website's articles.
Never use an Apple logo or apple glyph outside Apple's badge.

## Run

```bash
npm install
npm run dev          # http://localhost:3200
npm run build        # static site in out/
docker build -f docs-site/Dockerfile -t kartei-docs .   # from the repo root
```

## Rules

- **Static only**: every route prerenders; no server features.
- **Internal links end with a slash** (`/android/sync/`), because `trailingSlash: true`.
- **Feature pages are screenshots first.** A sentence or two, then shots. Bullets over
  paragraphs; a page should read in a minute. Each ends with a "For builders" callout linking
  `../docs/*.md`.
- **Screenshots are `<Shot>` slots** (`components/shot.tsx`). A page is written first with
  placeholders; the slot renders its image once `public/screens/<id>.jpg` exists, with no edit.
  Group 2–3 with `<Shots>`. Don't use the older `Screen` / `Screens` / `Annotated` in new copy.

  ```mdx
  <Shot id="karten-03-review-front" where="sim" alt="A German card front asking der, die or das"
    caption="One line, optional." marks={[{ title: 'Rate it', text: 'Only Nicht gewusst counts as a miss.' }]}>
    What the screen must show and how to get there, for the capture pass.
  </Shot>
  ```

  - **id** = `<page code>-<NN>-<slug>`. Page codes below. `NN` numbers the page's shots in
    reading order, from 01. Numbers are IDs: never renumber; a shot added later takes the next
    free number. The slug says what's on it (`wortschatz`, `review-front`). Each id is used once:
    one image per slot, no image on two pages (link to the other page instead).
  - **where** = where it can be captured: `sim` (iPhone simulator), `sim-ipad`, `sim-ai` (iPhone
    simulator generating with Apple Intelligence, which works there), `mac` (the Mac app),
    `phone-tutor` (a real device with the MLX German tutor), `ipad-pencil` (real iPad + Pencil
    ink), `device` (iCloud, keyboard extension, mic, camera).
  - **children** = the capture note: what must be on screen, demo data or launch arguments.
  - **marks** = numbered notes, plain strings (`title`, `text`). Add `x`/`y` once the image is in
    (iPhone points 402 × 874, iPad 834 × 1210); place a mark beside what it labels, not on it.
  - **was** = an older image to show until the new one exists; add `retake` if that image is
    outdated (then the placeholder shows).
  - Images: 600px-wide JPEG (Mac up to 1280px), status bar 9:41, demo data
    (`-screenshots.debugFill 1`), no "[debug]" names on screen.

| Code | Page | Code | Page |
| --- | --- | --- | --- |
| `home` | index | `zeichnen` | features/schreiben/zeichnen |
| `start` | start | `tastatur` | features/tastatur |
| `modell` | modelle | `hoeren` | features/hoeren |
| `karten` | features/karten/ (index, schreiben, decks) | `spiele` | features/spiele |
| `faelle` | features/grammatik/index | `beruf` | features/beruf |
| `praep` | features/grammatik/praepositionen | `kurs` | features/deutschkurs/index |
| `artikel` | features/grammatik/artikel-verben | `uebung` | features/deutschkurs/uebungen |
| `lesen` | features/lesen | `fortschritt` | features/fortschritt |
| `sprechen` | features/sprechen | `settings` | einstellungen |
| `schreib` | features/schreiben/index | `mac` | mac |
| `journal` | features/schreiben/schreiben | `blatt` | features/schreiben/schreibblatt |

- **Illustrations** (`components/illustrations/`, registered in `components/mdx.tsx`): flat Bauhaus
  shapes in the app's colours (gender colours, case colours in `shared.tsx`), slow motion, no
  caption. Prefix CSS classes `dk-<page>-` and keep the reduced-motion off switch. Builder pages
  (Android, roadmap) get one each. A feature page gets one only where it shows an idea a
  screenshot can't (how the Leitner boxes work, Wohin? vs Wo?), never as decoration, and after
  the text it explains. Words in a picture are the app's own German labels, in `currentColor`
  so they read in dark mode. Handwriting is drawn with `handwriting.tsx` (`<Written>`, single
  lines that write themselves). `<NeedsIllustration />` counts the pages' own tags at build time.
- **Tags** (`lib/tags.ts`, `components/tags.tsx`): every `##` section of a feature page (`features/**`,
  `start.mdx`) gets `<Tags of="…" />` on the line after the heading, blank line between. The page
  header and the Finden page (`finden.mdx`, `<TagFinder />`) are built from them. `npm run tags`
  checks them (`-- --list` prints all).
  - **Needs:** one of `no-ai`, `ai-model` (label "AI model": a German tutor, or Apple Intelligence), `apple-only`
    (only Apple Intelligence can run it: the keyboard, the Mac's Schreibhilfe), `tutor` (a
    German tutor only): the least the section needs to work. `pictures` when it needs a picture
    source (picture model, your Mac, OpenRouter): alone, or with `ai-model`/`tutor`, never with
    `no-ai`. A section that's mostly no-AI with one optional AI extra stays `no-ai` (say the extra
    in the text).
  - **Skill, any:** `lesen hoeren sprechen schreiben wortschatz grammatik`.
  - **Level:** the fixed levels of built-in content (`a1 a2 b1`), or `your-level` when it's made at
    the level you set. No level tag when it isn't tied to one (tools, settings, your own material).
  - **Device:** only when not on iPhone, iPad and Mac (`ipad` alone = iPad only; `iphone ipad` = not
    on Mac). `pencil` when it's made for Apple Pencil.
  - **Other:** `own` (works on material you bring: PDF, photo, link, job ad, résumé), `leaves`
    (sends something to a service other than your own iCloud, e.g. OpenRouter, fetching a link;
    also when that's one of several options),
    `wip` (not finished; say so in the text too).
  - Verify each tag in code, like any other claim.
- **Voice**: short and humble. No hype, no dates on plans, no "beta" or "free for now".
- **The German tutor first, Apple Intelligence second.** Apple Intelligence is how you try the app
  before downloading a tutor, not a feature to sell: weaker at German, and not on every device.
  Where both work, name the tutor first ("the German tutor or Apple Intelligence"); the badge is
  "AI model", not either name.
- **One home per fact; other pages link to it.** Runs on your device / no account: one sentence on
  the home page, the detail on Das Modell. iCloud and "no server of ours": Einstellungen ▸ iCloud
  Sync. Picture sources, speed and prices: Das Modell ▸ Bilder (`/modelle/#bilder--pictures`).
  A feature page says where data goes only when it differs from that default: something that
  doesn't sync, or something sent to a service (tag `leaves`). No "on the device" asides.
- **The badges say what a section needs; the text doesn't say it again.** No "needs no AI",
  "works with the tutor or Apple Intelligence", "needs the German tutor" or "on iPad" sentence
  when the section's tag already says it, and no page intro that sums up its sections' needs (the
  page header shows the combined badges). Write a need only when the badge can't carry it: one
  extra in a section that needs more than its tag (a tutor button in a no-AI section), a
  difference in quality (the tutor corrects better than Apple Intelligence), or what another
  device does instead. If a need has no badge, add the tag rather than a sentence.
- Describe what's built as built and what's planned as planned; say what's not done.
- The developer notes in `../docs/*.md` stay the source of truth for each subsystem; pages here
  summarise and link to them rather than copying them.
