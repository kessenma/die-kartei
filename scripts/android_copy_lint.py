#!/usr/bin/env python3
"""Copy lint for the Android app: no Apple words in text an Android user can see.

Scans string literals in every Swift file the Android app compiles (the DieKartei module with
its linked iOS files, and the shared core) for iPhone, iPad, iOS, Mac, macOS, Apple Intelligence,
iCloud, App Store, Siri and VoiceOver. Shared copy should name the device through `ThisDevice`
("\\(ThisDevice.name)", "\\(ThisDevice.system)"), which says "phone" / "Android" there.

Skipped: comments, code under `#if os(macOS)` / `#if !os(Android)` / `#if canImport(UIKit)`, and
lines marked `// android-copy-ok: <reason>` (an enum's raw value, a sentence about iOS on purpose).

    python3 scripts/android_copy_lint.py           # report, exit 1 on any finding
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIRS = [ROOT / "DieKarteiAndroid" / "Sources" / "DieKartei", ROOT / "DieKarteiCore" / "Sources"]
WORDS = re.compile(r"\b(iPhone|iPad|iOS|iPadOS|Mac|macOS|Apple Intelligence|iCloud|App Store|Siri|VoiceOver)\b")
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
SKIP_IF = re.compile(r"^\s*#if\s+(os\(macOS\)|!os\(Android\)|canImport\(UIKit\)|canImport\(AppKit\))")


def files():
    seen = set()
    for d in DIRS:
        for f in d.rglob("*.swift"):  # rglob lists symlinked files too
            real = f.resolve()
            if real not in seen:
                seen.add(real)
                yield f


def findings(path: Path):
    depth = 0          # nesting inside a skipped #if
    for n, line in enumerate(path.read_text(errors="ignore").splitlines(), 1):
        s = line.strip()
        if depth:
            if s.startswith("#if"):
                depth += 1
            elif s.startswith("#endif"):
                depth -= 1
            elif s.startswith("#else") and depth == 1:
                depth = 0
            continue
        if SKIP_IF.match(line):
            depth = 1
            continue
        if s.startswith("//") or "android-copy-ok" in line:
            continue
        code = line.split("//", 1)[0] if '"' not in line.split("//", 1)[0][-1:] else line
        for lit in STRING.findall(code):
            m = WORDS.search(lit)
            if m:
                yield n, m.group(1), lit[:80]


def main() -> int:
    out = []
    for f in sorted(files()):
        for n, word, lit in findings(f):
            out.append(f"{f.relative_to(ROOT)}:{n}: \"{word}\" in {lit}")
    for o in out:
        print("error: " + o)
    if out:
        print(f"{len(out)} Apple word(s) in Android copy: use ThisDevice, reword, or mark "
              "`// android-copy-ok: <reason>`")
        return 1
    print("ok: no Apple words in Android copy")
    return 0


if __name__ == "__main__":
    sys.exit(main())
