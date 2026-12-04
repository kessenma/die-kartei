# brand/ — shared images for diekartei.app and docs.diekartei.app

One copy of the images both sites use. Each site's `npm run brand` (run automatically by
`npm run dev` / `npm run build`) copies what it needs into its `public/` folder; the copies are
gitignored, so **edit the files here**. What goes where is the table in `sync.mjs`.

| File | What | Used by |
| --- | --- | --- |
| `app-icon.png` | Die Kartei app icon, 256 px | web (`/icon.png`, the articles' `kartei-icon.png`), docs (`/icon.png`) |
| `app-store/download-on-the-app-store-{black,white}.svg` | Apple's US-English App Store badges | web hero, docs sidebar footer |
| `openrouter/horizontal-{grape,volt}.svg`, `openrouter/glyph-{grape,volt}.svg` | OpenRouter's lockup and glyph | docs (`<OpenRouterMark />` on the Models page, cloud pictures) |
| `model-logos/logo-*.png` | Model makers' logos (Gemma, Qwen, Mistral, Microsoft, Meta, IBM, Aleph Alpha) | the research articles |

## Provenance

| Files | Source | Retrieved |
| --- | --- | --- |
| `app-store/*-black.svg`, `*-white.svg` | Apple Marketing Tools: `https://toolbox.marketingtools.apple.com/api/v2/badges/download-on-the-app-store/{black,white}/en-us` (black is identical to `https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg`, linked from https://developer.apple.com/app-store/marketing/guidelines/) | 2026-12-04 |
| `openrouter/horizontal-*.svg`, `glyph-*.svg` | OpenRouter brand kit, https://openrouter.ai/brand: `https://openrouter.ai/brand/logos/transparent/{horizontal,glyph}/svg/{horizontal,glyph}-{grape,volt}.svg` | 2026-12-04 |
| `model-logos/logo-*.png` | Copied from the kessenma.github.io repo (`assets/img/article/`): Aleph Alpha added 2026-10-05 (commit 2da45e9), the rest 2026-09-01 (45eb16c). Where each was downloaded from wasn't recorded; replace with the maker's press-kit file if one exists | 2026-09-01 / 2026-10-05 |
| `app-icon.png` | The app's own icon (was `web/public/icon.png`, same file as `docs-site/public/icon.png`) | — |

## Rules

- **App Store badges:** Apple's artwork only, never edited; ≥ 40 px tall onscreen; clear space
  of ¼ the badge height; black by default, white in dark mode; Apple's trademark credit line on
  the page. Full rules: https://developer.apple.com/app-store/marketing/guidelines/ (summary
  in web/README.md).
- **No Apple logo or apple glyph** anywhere else (Apple's trademark guidelines forbid it outside
  its badges): for Apple Intelligence use text or a neutral icon.
- **OpenRouter:** "Please don't stretch, recolor, or remix the marks." Grape is for light
  backgrounds, Volt for dark. Use it only where OpenRouter is named and it helps the reader.
- **Model logos** belong to their makers; they're shown referentially next to model names.
- Icons are not here: both sites use Lucide from npm (`lucide-static` in web, `lucide-react` in
  docs-site).

Deploys: both Coolify apps watch `brand/**` as well as their own folder, so a change here
rebuilds both sites.
