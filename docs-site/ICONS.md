# Docs icons: audit and plan

Which icons the docs site (docs.diekartei.app) should use, and where, so a reader sees the same
picture for a feature in the app, in the docs and on diekartei.app. Nothing is wired in yet.

Picture of the plan: `design/icons-preview.png` (regenerate with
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
  Lucide set unchanged.
- **Lucide is already on the Android allow-list** (ISC) and used for 14 Android symbols.
- The app gives every Home area a colour (`ActivityCategory.tint` and each room tile's `tint`)
  and shows its icon on a 12 % tinted chip (`ActivityRow`). The docs copy the chip shape, in blue.

## 2. Decisions (Kyle, Dec 2026)

1. **Lucide only**, on the whole web side (docs, landing, research): stroke 2, 16 px in the
   sidebar, 13 px in badges, 20 px on cards. No new dependency on the docs. The drawn spike icons
   are parked; maybe later.
2. **Sidebar gets icons** on top-level entries. Inactive entries: icon, then label, left aligned.
   The **active entry flips**: right aligned, label first, icon on the right, in theme blue.
3. **Blue everywhere** for now: cards put the icon on a light blue chip (theme `--primary` at
   ~12 %), no per-area colours. The area tints stay in the table below for later.
4. **Needs badges**: No AI = `brain-off`, German tutor = `brain` (the pair reads "no model" /
   "the tutor model"), Apple Intelligence keeps `sparkles` (the app's AI symbol), Pictures `image`.
   Other picks Kyle offered, all in Lucide ≥ 1.79: `cpu-ai`, `bot-off`, `bot-check`, `bot-minus`
   (shown in the preview).
5. Skill and level badges stay text.

Grundform glyphs (■ ▲ ●) were the other option: the most Bauhaus, but they only cover six areas
and read as decoration, not as "this is Karten". Not used.

## 3. Mapping: docs place → app → docs icon

Lucide names (kebab-case; in Fumadocs frontmatter/meta.json they're PascalCase, e.g.
`GalleryVerticalEnd`). "Match" compares the Lucide pick with the iOS symbol.

### Sidebar and home cards

| Docs page | iOS symbol (where) | Android today | Docs icon | Match | App tint (later) |
| --- | --- | --- | --- | --- | --- |
| Die Kartei (index) | `house` (tab) | `home` | `house` | exact | – |
| Finden | `magnifyingglass` | `search` | `search` | exact | – |
| Erste Schritte | – (onboarding has no glyph; the pyramid art has a Wegweiser) | – | `signpost` | new | – |
| Das Modell | `cpu` (Settings ▸ Model) | `memory` | `cpu` | exact | – |
| Karten | `rectangle.stack.fill` (Home tile) | Phosphor `cards-three` | `gallery-vertical-end` | close | `#0a84ff` |
| Grammatik | `checklist` (tab, tile) | `checklist` | `list-checks` | exact | `#af52de` |
| Lesen | `book.pages` (tile) | `auto_stories` | `book-open` | close | `#ff2d55` |
| Sprechen | `bubble.left.and.bubble.right.fill` | `forum` | `messages-square` | exact | `#34c759` |
| Schreiben & Zeichnen | `square.and.pencil` (`RoomSymbol.schreiben`) | `edit_square` | `square-pen` | exact | `#2f4fa0` |
| Tastatur | `keyboard` (Settings) | `keyboard` | `keyboard` | exact | – |
| Hören | `headphones` (`RoomSymbol.hoeren`) | `headphones` | `headphones` | exact | `#9a6a0c` |
| Spiele | `gamecontroller.fill` | `sports_esports` | `gamepad-2` | exact | `#30b0c7` |
| Beruf | `briefcase.fill` (JobPrepTile) | `work` | `briefcase` | exact | `#30b0c7` |
| Deutschkurs | `graduationcap.fill` (ClassNotesTile) | `school` | `graduation-cap` | exact | `#a2845e` |
| Fortschritt | `pyramid.fill` / `flame.fill` | `change_history` | `pyramid` | close | – |
| Einstellungen & Sync | `gearshape.2` (tab) | `manufacturing` | `settings` | close (one gear) | – |
| Mac | `laptopcomputer` | `laptop` | `laptop` | exact | – |
| Roadmap | – | – | `map` | new | – |
| Android | – | – | `smartphone` (Lucide has no brand logos) | new | – |

Sub-pages (Präpositionen, Schreibblatt, Android ▸ Build …) get no icon: the sidebar stays calm
and the section icon already says where you are. Home tiles not in the docs (Phrasen, Batch)
are left out.

### Tag badges

| Tag | Docs icon | Why |
| --- | --- | --- |
| No AI | `brain-off` | no model; the crossed-out twin of the tutor's `brain` |
| Apple Intelligence | `sparkles` | the app's AI symbol (`sparkles`, 22 uses). Apple's own Intelligence glyph is off limits |
| German tutor | `brain` | the downloaded tutor model; the research pages use `brain` for it too |
| Pictures | `image` | app `photo` |
| iPhone / iPad / Mac | `smartphone` / `tablet` / `laptop` | generic devices, as on Android |
| Apple Pencil | `pencil` | no Pencil replica (HIG) |
| Your own material | `file-up` | |
| Leaves your device | `cloud-upload` | |
| In progress | `construction` | |
| Skills, levels | none | six skill icons in one row would be noise |

Callouts keep Fumadocs' default Lucide icons (`info`, `triangle-alert`), which already match.

## 4. Later: drawn icons

Parked. The spike's sources are on branch `icons-spike` (`design/icons/candidates/<look>/`), plain
24×24 stroke SVGs. Look A · Klar follows Lucide's rules, so its cards, checklist, book, house and
gear could replace the Lucide picks one for one without the set looking mixed. The icon resolver
in §5 is the one place to swap them in.

## 5. How to wire it (when the web/docs work in flight has landed)

1. `lib/source.ts`: add `lucideIconsPlugin()` from `fumadocs-core/source/lucide-icons` to the
   loader's `plugins`. Then `"icon": "ListChecks"` in each feature folder's `meta.json` and
   `icon: Signpost` in page frontmatter. The plugin warns at build time on an unknown name.
   Installed `lucide-react` is 1.79 (`^1.71.0` in package.json); `BrainOff` needs ≥ 1.79, so
   raise the range to `^1.79.0`.
2. Sidebar flip: one CSS rule on the active link in `app/global.css`, e.g.
   `#nd-sidebar a[data-active="true"] { flex-direction: row-reverse; justify-content: flex-start; }`
   (check the selector against the rendered Fumadocs markup; folder triggers with sub-pages may
   carry the active state differently). Inactive icons in the muted foreground, active in primary.
3. Home cards (`content/docs/index.mdx`): `<Card icon={…}>` takes a node; wrap it in a small
   `IconChip` component (34 px, radius 8, primary at ~12 %, icon in primary) so pages don't
   repeat styles.
4. Tags (`components/tags.tsx`): add an optional `icon` to `TagDef` in `lib/tags.ts`; render it at
   13 px before the label for the needs, device and other groups.
5. Check: `npm run build`, screenshot the home page, a feature page and Finden in light and dark,
   at 1280 px and on a phone width (the sidebar becomes a drawer).
6. Landing and research (`web/`): `gt_icons.yml` is Lucide path data. Add the same area icons
   there (same names) if the landing grid gets icons, so all three surfaces share one list.
