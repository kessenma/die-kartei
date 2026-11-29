#!/usr/bin/env python3
"""Copy the iOS app's own images into the Android app's asset catalog.

The Android screens load them as on iOS, `Image("logo-gemma", bundle: .module)`; SkipUI finds
`<name>.imageset` in any folder of `Module.xcassets` (light and dark variants included). They are
plain copies, not symlinks: Skip's resource copy resolves links logically, which breaks relative
ones (see scripts/core_sync.py). Git stores identical files once, so the copies cost no history.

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
        if bad or extra:
            return 1
        print(f"ok: {len(sets)} app images match iOS")
        return 0
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "Contents.json").write_text('{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n')
    for s in sets:
        dst = OUT / s.name
        if dst.exists():
            shutil.rmtree(dst)
        shutil.copytree(s, dst, ignore=shutil.ignore_patterns(".DS_Store"))
    for p in OUT.glob("*.imageset"):
        if not (IOS / p.name).is_dir():
            shutil.rmtree(p)
    print(f"copied {len(sets)} imagesets into {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
