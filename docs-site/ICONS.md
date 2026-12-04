# Docs icons: audit and proposal

Which icons the docs site (docs.diekartei.app) should use, and where, so a reader sees the same
picture for a feature in the app, in the docs and on diekartei.app. Nothing is wired in yet.

Picture of the proposal: `design/icons-preview.png` (regenerate with
`python3 docs-site/design/icons-preview.py docs-site/design/icons-preview.png`).

## 1. What exists today

| Surface | Icons | Source |
| --- | --- | --- |
| iOS / Mac app | SF Symbols, 463 names | `docs/android-parity/icons.md`, `icon-map.csv` |
| Android | Material Symbols Rounded, plus 16 Phosphor, 14 Lucide, 10 Tabler, as symbolsets under the SF names | branch `android-icons`, `scripts/android_symbols.py` |
| Drawn set (spike) | house, checklist, head, gear, index cards, open book; three looks (A · Klar, B · Grundform, C · Sanft) | branch `icons-spike`, `design/icons/` (A is wired in behind `-icons.custom 1` on iOS, replaces 11 symbolsets on Android) |
| Grundform theme | geometric glyphs per Home category: ■ ▲ ● ◐ ◔ ◧ ◆ | `ActivityCategory.glyph` |
| diekartei.app research pages | Lucide, 37 icons as inline path data (from kessenma.github.io) | `web/src/data/gt_icons.yml`, `web/src/components/german-tutor/Icon.astro` |
| diekartei.app landing | none (screenshots only) | `web/src/data/features.yml` |
| Docs site | none of its own. The chrome (search, theme toggle, callouts, sidebar arrows) is Fumadocs, which draws Lucide | `lucide-react` is already a dependency |

Findings:

- **SF Symbols can't go on the web.** Apple licenses them only for apps on Apple platforms
  (Xcode SDK agreement §2.10; see `docs/android-parity/icons.md` §2). Whatever the docs use, it's
  a stand-in for the iOS look, never the SF glyph itself.
- **The web is already Lucide**: the research pages and the docs chrome both draw it. A second
  library on the docs (Phosphor, Material) would put two styles on the same page.
- **Lucide's rules are the spike's candidate A · Klar**: 24 grid, stroke 2, round caps and joins,
  small round corners. The spike's drawings are plain 24×24 stroke SVGs, so they drop into a
  Lucide set unchanged (shown in section 2 of the preview).
- **Lucide is already on the Android allow-list** (ISC) and used for 14 Android symbols.
- The app gives every Home area a colour (`ActivityCategory.tint` and each room tile's `tint`)
  and shows its icon on a 12 % tinted chip (`ActivityRow`). The docs can copy that chip as is.

## 2. Recommendation

1. **Lucide for the whole web side** (docs, landing, research), stroke 2, at 16 px (sidebar,
   badges) and 20 px (cards). No new dependency on the docs.
2. **Our own drawings for the few identity icons** once a spike look is picked for the app:
   cards (deck), checklist (Grammatik), open book (Lesen), head (Library), house, gear. Same file
   in the app and on the web. Until then, the Lucide stand-ins in the table below.
3. **Colour by area, like the app's Home tiles**: icon on a tinted chip in the area's colour on
   cards; neutral grey icons in the sidebar (the active page takes the theme blue).
4. **Few places, not everywhere**: sidebar top-level entries, the home page cards, and the
   "needs" badges. Skill and level badges stay text.

Grundform glyphs (preview section 4) are the other option: the most Bauhaus, matching the docs
illustrations, but they only cover six areas and read as decoration, not as "this is Karten".
They'd suit the Grundform theme's own screenshots or a small accent, not navigation.

## 3. Mapping: docs place → app → docs icon

Lucide names (kebab-case; in Fumadocs frontmatter/meta.json they're PascalCase, e.g.
`GalleryVerticalEnd`). "Match" compares the Lucide pick with the iOS symbol.

### Sidebar and home cards

| Docs page | iOS symbol (where) | Android today | Docs icon | Match | Tint |
| --- | --- | --- | --- | --- | --- |
| Die Kartei (index) | `house` (tab) | `home` | `house` → Kartei house | exact | – |
| Finden | `magnifyingglass` | `search` | `search` | exact | – |
| Erste Schritte | – (onboarding has no glyph; the pyramid art has a Wegweiser) | – | `signpost` | new | – |
| Das Modell | `cpu` (Settings ▸ Model) | `memory` | `cpu` | exact | – |
| Karten | `rectangle.stack.fill` (Home tile) | Phosphor `cards-three` | `gallery-vertical-end` → Kartei cards | close | blue `#0a84ff` |
| Grammatik | `checklist` (tab, tile) | `checklist` | `list-checks` → Kartei checklist | exact | purple `#af52de` |
| Lesen | `book.pages` (tile) | `auto_stories` | `book-open` → Kartei book | close | pink `#ff2d55` |
| Sprechen | `bubble.left.and.bubble.right.fill` | `forum` | `messages-square` | exact | green `#34c759` |
| Schreiben & Zeichnen | `square.and.pencil` (`RoomSymbol.schreiben`) | `edit_square` | `square-pen` | exact | `#2f4fa0` |
| Tastatur | `keyboard` (Settings) | `keyboard` | `keyboard` | exact | neutral |
| Hören | `headphones` (`RoomSymbol.hoeren`) | `headphones` | `headphones` | exact | `#9a6a0c` |
| Spiele | `gamecontroller.fill` | `sports_esports` | `gamepad-2` | exact | teal `#30b0c7` |
| Beruf | `briefcase.fill` (JobPrepTile) | `work` | `briefcase` | exact | teal `#30b0c7` |
| Deutschkurs | `graduationcap.fill` (ClassNotesTile) | `school` | `graduation-cap` | exact | brown `#a2845e` |
| Fortschritt | `pyramid.fill` / `flame.fill` | `change_history` | `pyramid` (Kartei pyramid later) | close | theme blue |
| Einstellungen & Sync | `gearshape.2` (tab) | `manufacturing` | `settings` → Kartei gear | close (one gear, like the spike) | – |
| Mac | `laptopcomputer` | `laptop` | `laptop` | exact | – |
| Roadmap | – | – | `map` | new | – |
| Android | – | – | `smartphone` (Lucide has no brand logos) | new | – |

Sub-pages (Präpositionen, Schreibblatt, Android ▸ Build …) get no icon: the sidebar stays calm
and the section icon already says where you are. Home tiles not in the docs (Phrasen, Batch)
are left out. Tints are SwiftUI's system colours in light mode (`.blue`, `.purple` …) and the
room tiles' own hex values; dark mode uses the tiles' dark values.

### Tag badges

| Tag | Docs icon | Why |
| --- | --- | --- |
| No AI | `wifi-off` | "works offline, no model"; open question below |
| Apple Intelligence | `sparkles` | the app's AI symbol (`sparkles`, 22 uses). Apple's own Intelligence glyph is off limits |
| German tutor | `brain` | the research pages use `brain` for the tutor; open question below |
| Pictures | `image` | app `photo` |
| iPhone / iPad / Mac | `smartphone` / `tablet` / `laptop` | generic devices, as on Android |
| Apple Pencil | `pencil` | no Pencil replica (HIG) |
| Your own material | `file-up` | |
| Leaves your device | `cloud-upload` | |
| In progress | `construction` | |
| Skills, levels | none | six skill icons in one row would be noise |

Callouts keep Fumadocs' default Lucide icons (`info`, `triangle-alert`), which already match.

## 4. Kartei marks (shared drawings)

The spike's sources live on branch `icons-spike` in `design/icons/candidates/<look>/`. For the
web they need no conversion: `stroke="currentColor" stroke-width="2"` plus the look's caps and
joins. Plan once Kyle picks a look for the app:

- Copy the chosen look's `index-cards`, `checklist`, `book-open`, `house`, `gear` (and `head` if
  a Library page appears) into `docs-site/components/icons/` as small React components.
- Use them through one icon resolver (below) so a page names `kartei-cards` the same way it names
  a Lucide icon.
- If the look is B · Grundform (square ends, sharp corners), only these marks change; the Lucide
  icons around them stay round. That mix shows; with A · Klar it doesn't.
- Draw the missing ones later with the same rules: pyramid (Fortschritt), level stairs, the
  Grundform glyph marks. These are the §4 "custom Bauhaus" list in `docs/android-parity/icons.md`.

## 5. How to wire it (when the web/docs work in flight has landed)

1. `lib/source.ts`: add `lucideIconsPlugin()` from `fumadocs-core/source/lucide-icons` to the
   loader's `plugins` (or a 15-line own `iconPlugin` that checks the Kartei marks first, then
   Lucide's `icons`). Then `"icon": "ListChecks"` in each feature folder's `meta.json` and
   `icon: Signpost` in page frontmatter. The plugin warns at build time on an unknown name.
2. Home cards (`content/docs/index.mdx`): `<Card icon={…}>` takes a node; wrap it in a small
   `AreaChip` component (icon + tint, 34 px, radius 8, tint at 12 %) so pages don't repeat
   colours. Keep the tints in one map (`lib/areas.ts`) next to `lib/tags.ts`.
3. Tags (`components/tags.tsx`): add an optional `icon` to `TagDef` in `lib/tags.ts`; render it at
   13 px before the label for the needs, device and other groups.
4. Check: `npm run build`, screenshot the home page, a feature page and Finden in light and dark,
   at 1280 px and on a phone width (the sidebar becomes a drawer).
5. Landing and research (`web/`): `gt_icons.yml` is Lucide 1.26 path data. Add the same area
   icons there (same names) if the landing grid gets icons, so all three surfaces share one list.

## 6. Open questions for Kyle

1. Icons in the sidebar too, or only on the home cards and badges?
2. Area colours on the docs (as the app's Home tiles), or only the theme blue?
3. "No AI" badge: `wifi-off`, a plain check, or no icon (the green colour already says it)?
4. "German tutor" badge: `brain` (as the research pages) or `cpu` (as Settings ▸ Model)?
5. Which spike look ships in the app (A · Klar recommended for the web side, since it matches
   Lucide)? Until that's decided, the docs use Lucide stand-ins for the Kartei marks.
