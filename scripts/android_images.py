#!/usr/bin/env python3
"""Copy the iOS app's own images into the Android app's asset catalog.

The Android screens load them as on iOS, `Image("logo-gemma", bundle: .module)`; SkipUI finds
`<name>.imageset` in any folder of `Module.xcassets` (light and dark variants included). They are
plain copies, not symlinks: Skip's resource copy resolves links logically, which breaks relative
ones (see scripts/core_sync.py). Git stores identical files once, so the copies cost no history.

The 3D scene stills (`prep3d-`/`verb3d-`/`kasus3d-*-dim.png`) are loose PNGs in iOS's Resources
(`UIImage(named:)` finds them there); they go into `SceneStills/` as one imageset each, the PNG a
plain copy, for Android's `PrepositionScene.image(for:state:)`.

    python3 scripts/android_images.py           # copy / refresh every listed imageset
    python3 scripts/android_images.py --check   # fail if a copy is missing or differs from iOS
"""
import filecmp
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IOS = ROOT / "german-ai-flashcards" / "Assets.xcassets"
OUT = ROOT / "DieKarteiAndroid" / "Sources" / "DieKartei" / "Resources" / "Module.xcassets" / "AppImages"
# Model and source logos, the Figur still, the Lernpyramide pieces.
PREFIXES = ("logo-", "github-mark", "figur-still", "pyramid-icon-")
# The 3D scene stills (task 5.7): iOS's Stills Only / Reduce Motion pictures of every scene.
IOS_RES = ROOT / "german-ai-flashcards" / "Resources"
STILLS_OUT = OUT.parent / "SceneStills"
STILLS_GLOB = "*3d-*-dim.png"
FOLDER_JSON = '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'


def still_contents(png: Path) -> str:
    return ('{\n  "images" : [\n    {\n      "filename" : "%s",\n      "idiom" : "universal",\n'
            '      "scale" : "1x"\n    }\n  ],\n  "info" : {\n    "author" : "xcode",\n'
            '    "version" : 1\n  }\n}\n' % png.name)


def stills():
    return sorted(IOS_RES.glob(STILLS_GLOB))


def still_ok(png: Path) -> bool:
    d = STILLS_OUT / f"{png.stem}.imageset"
    return (d.is_dir()
            and sorted(f.name for f in d.iterdir() if f.name != ".DS_Store") == sorted(["Contents.json", png.name])
            and filecmp.cmp(png, d / png.name, shallow=False)
            and (d / "Contents.json").read_text() == still_contents(png))


def sync_stills() -> int:
    STILLS_OUT.mkdir(parents=True, exist_ok=True)
    (STILLS_OUT / "Contents.json").write_text(FOLDER_JSON)
    pngs = stills()
    for png in pngs:
        if still_ok(png):
            continue
        d = STILLS_OUT / f"{png.stem}.imageset"
        if d.exists():
            shutil.rmtree(d)
        d.mkdir()
        shutil.copyfile(png, d / png.name)
        (d / "Contents.json").write_text(still_contents(png))
    names = {f"{p.stem}.imageset" for p in pngs}
    for d in STILLS_OUT.glob("*.imageset"):
        if d.name not in names:
            shutil.rmtree(d)
    return len(pngs)


def wanted():
    return sorted(p for p in IOS.glob("*.imageset") if p.name.startswith(PREFIXES))


def same(a: Path, b: Path) -> bool:
    if not b.is_dir():
        return False
    names = sorted(f.name for f in a.iterdir() if f.name != ".DS_Store")
    if names != sorted(f.name for f in b.iterdir() if f.name != ".DS_Store"):
        return False
    return all(filecmp.cmp(a / n, b / n, shallow=False) for n in names)


def main() -> int:
    sets = wanted()
    if "--check" in sys.argv:
        bad = [s.name for s in sets if not same(s, OUT / s.name)]
        extra = sorted(p.name for p in OUT.glob("*.imageset") if not (IOS / p.name).is_dir())
        for n in bad:
            print(f"out of date: {n} (run python3 scripts/android_images.py)")
        for n in extra:
            print(f"no longer on iOS: {n}")
        pngs = stills()
        bad_stills = [p.name for p in pngs if not still_ok(p)]
        names = {f"{p.stem}.imageset" for p in pngs}
        extra_stills = sorted(d.name for d in STILLS_OUT.glob("*.imageset") if d.name not in names)
        for n in bad_stills[:10]:
            print(f"out of date: scene still {n} (run python3 scripts/android_images.py)")
        if len(bad_stills) > 10:
            print(f"… and {len(bad_stills) - 10} more scene stills")
        for n in extra_stills:
            print(f"no longer on iOS: scene still {n}")
        if bad or extra or bad_stills or extra_stills:
            return 1
        print(f"ok: {len(sets)} app images and {len(pngs)} scene stills match iOS")
        return 0
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "Contents.json").write_text(FOLDER_JSON)
    for s in sets:
        dst = OUT / s.name
        if dst.exists():
            shutil.rmtree(dst)
        shutil.copytree(s, dst, ignore=shutil.ignore_patterns(".DS_Store"))
    for p in OUT.glob("*.imageset"):
        if not (IOS / p.name).is_dir():
            shutil.rmtree(p)
    print(f"copied {len(sets)} imagesets into {OUT.relative_to(ROOT)}")
    print(f"copied {sync_stills()} scene stills into {STILLS_OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
