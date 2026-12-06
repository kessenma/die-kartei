#!/usr/bin/env python3
"""Colour assets for the `Color(light:dark:)` calls the Android app compiles.

iOS builds those colours from a dynamic UIColor; SkipFuseUI has no dynamic colour, but SkipUI
reads a colour asset's light and dark values. So Android's `Color(light:dark:)`
(SharedViews/AppTheme+Platform.swift) loads `ld-<LIGHT>-<DARK>.colorset`, and this script writes
one for every pair used in the Swift files of the Android `DieKartei` module, the iOS files linked
into it included.

    python3 scripts/android_colors.py           # write the colorsets, drop unused ones
    python3 scripts/android_colors.py --check   # fail if a pair has no colorset (or one is stale)
"""
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "DieKarteiAndroid" / "Sources" / "DieKartei"
OUT = SRC / "Resources" / "Module.xcassets" / "ThemeColors"
PAIR = re.compile(r"Color\s*\(\s*light:\s*0x([0-9A-Fa-f]{1,6})\s*,\s*dark:\s*0x([0-9A-Fa-f]{1,6})\s*\)")
FOLDER = '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'


def pairs():
    found = set()
    for f in SRC.rglob("*.swift"):  # rglob lists the symlinked iOS files too
        for light, dark in PAIR.findall(f.read_text(errors="ignore")):
            found.add((light.upper().zfill(6), dark.upper().zfill(6)))
    return sorted(found)


def component(hex6: str) -> dict:
    return {
        "color-space": "srgb",
        "components": {
            "alpha": "1.000",
            "red": f"0x{hex6[0:2]}",
            "green": f"0x{hex6[2:4]}",
            "blue": f"0x{hex6[4:6]}",
        },
    }


def contents(light: str, dark: str) -> str:
    return json.dumps({
        "colors": [
            {"color": component(light), "idiom": "universal"},
            {"appearances": [{"appearance": "luminosity", "value": "dark"}],
             "color": component(dark), "idiom": "universal"},
        ],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n"


def name(light: str, dark: str) -> str:
    return f"ld-{light}-{dark}.colorset"


def main() -> int:
    want = {name(l, d): contents(l, d) for l, d in pairs()}
    have = {p.name for p in OUT.glob("*.colorset")} if OUT.is_dir() else set()
    if "--check" in sys.argv:
        bad = sorted(n for n, c in want.items()
                     if not (OUT / n / "Contents.json").is_file() or (OUT / n / "Contents.json").read_text() != c)
        extra = sorted(have - set(want))
        for n in bad:
            print(f"missing or out of date: {n} (run python3 scripts/android_colors.py)")
        for n in extra:
            print(f"no longer used: {n} (run python3 scripts/android_colors.py)")
        if bad or extra:
            return 1
        print(f"ok: {len(want)} light/dark colours have assets")
        return 0
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "Contents.json").write_text(FOLDER)
    for n, c in want.items():
        (OUT / n).mkdir(exist_ok=True)
        (OUT / n / "Contents.json").write_text(c)
    for n in have - set(want):
        shutil.rmtree(OUT / n)
    print(f"wrote {len(want)} colorsets into {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
