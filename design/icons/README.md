# Icons spike: drawn icons for both apps

A test of [draw-icons](https://skills.ronykax.com/draw-icons) (Apache-2.0). It draws an
icon set from a few style rules. The question: can one set of the Kartei's own icons replace SF
Symbols on iOS and Material Symbols on Android, so both apps look the same?

![comparison](compare.png)

## What's here

- `candidates/<x>.yaml`: three looks. All three use the same drawings and differ in stroke and corners.
  - **A · Klar**: stroke 2, small round corners, round ends. Closest to SF.
  - **B · Grundform**: stroke 2, sharp corners, square ends. Bauhaus, to match the Grundform theme.
  - **C · Sanft**: stroke 1.5, soft (squircle) corners.
- `candidates/<x>/`: the sources (centrelines only), written by `tools/gen.mjs`.
- Icons: house, checklist, head (a card in mind), gear, index cards and open book, plus filled
  twins for the selected tab and the Vocabulary tile.
- `tools/symbolsets.py`: converts the sources into symbolsets. Strokes become outlines (picosvg),
  cut-outs are subtracted (skia-pathops), and four weights are written (stroke ×0.75/1/1.125/1.25).
  The output works as Xcode custom symbols and as SkipUI symbolsets.

## Wiring (candidate A is checked in)

- **iOS**: `Assets.xcassets/KarteiIcons/dk.<sf-name>.symbolset`, shown through `AppSymbol.image`
  in `NavBar` and the Home tiles. **Off by default**: launch with `-icons.custom 1`.
- **Android**: the same symbolsets under their SF names in `Module.xcassets/Symbols`. They replace
  the Material ones there, so no code change is needed. Note: rerunning
  `scripts/android_symbols.py` overwrites these 11 names.

## Regenerate

```sh
node design/icons/tools/gen.mjs                       # sources for every candidate
python3 design/icons/tools/symbolsets.py design/icons/candidates/a-klar.yaml design/icons/candidates/a-klar \
  german-ai-flashcards/Assets.xcassets/KarteiIcons --prefix dk.
python3 design/icons/tools/symbolsets.py design/icons/candidates/a-klar.yaml design/icons/candidates/a-klar \
  DieKarteiAndroid/Sources/DieKartei/Resources/Module.xcassets/Symbols
node design/icons/tools/sheet.mjs <symbolset dir> out.png   # NonZero contact sheet, 4 weights
```

`tools/patch_apk.py` puts a symbolset folder into an existing debug APK (re-signed with the debug
key) for a quick look on the emulator, with no Android rebuild.

## Verdict: works on both platforms

- Both apps showed the drawn icons: iOS 26 simulator (iPhone 18 Pro Max) and the Android emulator
  (API 37). One template file per icon serves both apps.
- The style rules carry over: the three looks came from one set of drawings.
- Caveats:
  - The drawn icons sit a little smaller than SF at the same font size.
  - B's outline gear clogs at Bold weight.
  - iOS loses SF extras on these icons (symbol effects, hierarchical colour).
- The draw-icons CLI expects a web project (React/Vite imports, HTML preview). For a Swift app it's
  the drawing, lint and render steps plus `symbolsets.py`.
