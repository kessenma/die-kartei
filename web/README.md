# web/ — diekartei.app

Static site for Die Kartei, built with [Astro](https://astro.build) (`astro build` → `dist/`,
served by nginx). Separate from the docs site (`docs-site/`, docs.diekartei.app).

```sh
npm ci
npm run dev      # http://localhost:4321  (runs `npm run brand` first)
npm run build    # -> dist/               (runs `npm run brand` first)
docker build -f web/Dockerfile -t kartei-web .   # from the repo root
```

## Routes

| Route | Source |
| --- | --- |
| `/` | `src/pages/index.astro`: landing page, one component per section in `src/components/site/` |
| `/research/` | `src/pages/research/index.astro`: list of posts (`PostList` / `PostCard`) |
| `/research/german-ai-tutor/` | `src/components/german-tutor/` (port of kessenma.github.io/fine-tuning-german-grammar-llm) |
| `/research/kolibri-bakeoff/` | `src/components/kolibri/KolibriBakeoff.astro` (port of /kolibri-bakeoff) |
| `/privacy/` | `src/components/privacy/KarteiPrivacy.astro` (port of /kartei-privacy) |
| `/openrouter-callback/`, `/kartei-openrouter-callback/` | `public/*/index.html`, byte-identical copies of `kartei-openrouter-callback.html` |

## Data (single source of truth)

`src/data/*.yml`, imported with `@rollup/plugin-yaml`:

- `site.yml`: name, subtitle, App Store / docs / GitHub links
- `features.yml`: landing page feature blurbs and screenshots (`public/screens/`, copied from `docs-site/public/screens/`)
- `german_tutor.yml`, `kolibri_bakeoff.yml`: the articles' chrome (same files as the Jekyll `_data/`, plus the dates below)

## Updating a research post

The posts are finished but maintained (a new model tested, a feature added). When you revise one:

1. Edit the post's components.
2. In its yml (`german_tutor.yml` / `kolibri_bakeoff.yml`) set `updated: "YYYY-MM-DD"` to that
   day. It shows as "Last updated …" in the article header and "Updated …" on the `/research/`
   and landing page cards, and as `article:modified_time`.
3. German tutor only: add a line at the top of `updates:` (newest first; `text` is raw HTML).
   It renders as the "Updates" list after "Where it stands" (`text/Updates.astro`), which the
   header's date links to.

`published` stays as it is. Dates are quoted strings, `"YYYY-MM-DD"` or `"YYYY-MM"` when only
the month is known (`src/lib/dates.ts` formats them).

## Ported articles

Each Jekyll `{% include %}` is one Astro component under the same folder structure
(`text/`, `figures/`, `gallery/`, `gallery/figures/`). Their CSS and JS are kept as they were:
`<style is:inline>` / `<script is:inline>`, so Astro doesn't scope, bundle or rewrite them, and
`compressHTML` is off so the markup stays whitespace-identical. Literal `{` / `}` in prose are
written as `{'{'}` / `{'}'}`. `<Icon name="…" />` replaces `icon.html` (same parameters).
The rendered body markup matched the github.io pages token for token at the port (those pages
are now redirects to here); changes since are the dates, the Updates list, and the draft
markers removed.
No Google Analytics; particles.js on the privacy page is vendored in `public/vendor/`.

## Icons and brand files

- **Icons are [Lucide](https://lucide.dev) on both sites.** The articles' `<Icon name="…" />`
  reads `lucide-static` at build time, pinned to **1.26.0** (the version the article was drawn
  with; the output is byte-identical to the old hand-copied `gt_icons.yml`). Any Lucide name
  works. Don't bump it casually: later releases redraw some icons (apple, brain, star, trophy…).
  The docs site uses `lucide-react` (a newer 1.x), so a few glyphs differ slightly between them.
- **Shared brand files live in `/brand/`** at the repo root: the app icon, Apple's App Store
  badges and the model makers' logos. `npm run brand` (run by `predev` / `prebuild`) copies them
  into `public/` (`icon.png`, `assets/img/article/kartei-icon.png` and `logo-*.png`,
  `brand/app-store/`); those copies are gitignored, so edit the files in `/brand/`. The Docker
  build copies `brand/` to `/brand`, beside `/site`. See `brand/README.md`.

### Apple's rules (checked December 2026)

From the [App Store marketing guidelines](https://developer.apple.com/app-store/marketing/guidelines/)
and Apple's [trademark guidelines](https://www.apple.com/legal/intellectual-property/guidelinesfor3rdparties.html):

- Use only Apple's badge artwork, unmodified (no recolouring, cropping, angling or animation),
  one badge per layout, in a subordinate position. Black is the preferred badge; the white
  alternative is for layouts where black looks heavy (here: dark mode, via
  `prefers-color-scheme`). `src/components/site/AppStoreButton.astro`, 48 px tall.
- Minimum 40 px tall onscreen; clear space of a quarter of the badge height on every side
  (the hero's gap provides it).
- The badge needs the credit line wherever legal notices go: it's in `SiteFooter.astro`.
- No Apple logo, and no "image of a real apple or other variation of the Apple logo", anywhere
  else. That's why "Apple Intelligence" in the article uses a neutral Lucide `cpu` chip, not an
  apple glyph. Apple names (iPhone, Apple Intelligence) are fine in text, referentially.
- Badge source: `https://toolbox.marketingtools.apple.com/api/v2/badges/download-on-the-app-store/{black,white}/en-us`
  (the old `tools.applemarketingtools.com` host no longer resolves).
