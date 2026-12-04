# brand/ — shared images for diekartei.app and docs.diekartei.app

One copy of the images both sites use. Each site's `npm run brand` (run automatically by
`npm run dev` / `npm run build`) copies what it needs into its `public/` folder; the copies are
gitignored, so **edit the files here**. What goes where is the table in `sync.mjs`.

| File | What | Used by |
| --- | --- | --- |
| `app-icon.png` | Die Kartei app icon, 256 px | web (`/icon.png`, the articles' `kartei-icon.png`), docs (`/icon.png`) |
| `app-store/download-on-the-app-store-{black,white}.svg` | Apple's official US-English badges, unmodified | web hero, docs sidebar |
| `model-logos/logo-*.png` | Model makers' logos (Gemma, Qwen, Mistral, Microsoft, Meta, IBM, Aleph Alpha) | the research articles |

Rules:

- **App Store badges:** Apple's artwork only, never edited; ≥ 40 px tall onscreen; clear space
  of ¼ the badge height; black by default, white in dark mode; the trademark credit line on the
  page. Source and full rules:
  https://developer.apple.com/app-store/marketing/guidelines/ (web/README.md has the summary).
- **No Apple logo or apple glyph** anywhere else (Apple's trademark guidelines forbid it outside
  its badges): for Apple Intelligence use text or a neutral icon.
- **Model logos** belong to their makers; they're shown referentially next to model names.
- Icons are not here: both sites use Lucide from npm (`lucide-static` in web, `lucide-react` in
  docs-site).

Deploys: both Coolify apps watch `brand/**` as well as their own folder, so a change here
rebuilds both sites.
