# web/ — diekartei.app

Static site for Die Kartei, built with [Astro](https://astro.build) (`astro build` → `dist/`,
served by nginx). Separate from the docs site (`docs-site/`, docs.diekartei.app).

```sh
npm ci
npm run dev      # http://localhost:4321
npm run build    # -> dist/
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
- `german_tutor.yml`, `kolibri_bakeoff.yml`, `gt_icons.yml`: the articles' chrome and icons (same files as the Jekyll `_data/`)

## Ported articles

Each Jekyll `{% include %}` is one Astro component under the same folder structure
(`text/`, `figures/`, `gallery/`, `gallery/figures/`). Their CSS and JS are kept as they were:
`<style is:inline>` / `<script is:inline>`, so Astro doesn't scope, bundle or rewrite them, and
`compressHTML` is off so the markup stays whitespace-identical. Literal `{` / `}` in prose are
written as `{'{'}` / `{'}'}`. `<Icon name="…" />` replaces `icon.html` (same parameters).
The rendered body markup matches the live github.io pages token for token.
No Google Analytics; particles.js on the privacy page is vendored in `public/vendor/`.
