#!/usr/bin/env python3
"""Accessibility lint for the Android screens: every `Image(systemName:)` needs words for TalkBack.

On Android a bare symbol has no spoken name, or TalkBack reads the asset key ("speaker wave 2
fill"). An `Image(systemName:)` in DieKarteiAndroid/Sources/DieKartei passes when it is

  - decorative:           `.accessibilityHidden(true)` in its modifier chain, or
  - spoken:               `.spokenAs("…")` in its modifier chain (DecorativeLabel.swift: hides the symbol
                          and labels a container; a plain `.accessibilityLabel` on a symbol or its
                          Button leaves the asset name readable next to the label), or
An icon next to a Text inside a control still fails: SkipUI reads the symbol's name beside the
text ("bubble.left.and.bubble.right, Freestyle"). Hide it, and say a tick's state with
`.accessibilityAddTraits(on ? .isSelected : .isButton)` on the control.

A `Label(_, systemImage:)` is reported too: use `Label(_, decorativeSystemImage:)` (Features/Shared/DecorativeLabel.swift, shared),
or TalkBack reads the symbol's asset name before the title.

So is an `AccessibilityTraits` array literal (`[.isButton, .isSelected]`, `[]`): SkipFuseUI builds
one through an `init()` that is itself `[]`, which recurses until the app crashes (stack overflow).
Use `.isButton.union(.isSelected)`, and `.noTraits` (DecorativeLabel.swift) for none; `AccessibilityTraits()`
is the same empty init.

    python3 scripts/android_a11y_lint.py            # report, exit 0 (warning mode)
    python3 scripts/android_a11y_lint.py --strict   # report, exit 1 on any finding

It reads the source, it doesn't compile it: braces and parentheses are matched after comments and
string contents are blanked out. `// a11y-ok: <reason>` on the Image's line silences one finding.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "DieKarteiAndroid" / "Sources" / "DieKartei"
CONTROLS = {"Button", "NavigationLink", "Toggle", "Menu", "Link", "ShareLink"}
OK_IN_CHAIN = (".accessibilityHidden(true)", ".spokenAs(")


def blank(src: str) -> str:
    """Comments and string contents replaced by spaces (same length, newlines kept)."""
    out = list(src)
    i, n = 0, len(src)

    def wipe(a, b):
        for k in range(a, b):
            if out[k] != "\n":
                out[k] = " "

    while i < n:
        if src.startswith("//", i):
            j = src.find("\n", i)
            j = n if j < 0 else j
            wipe(i, j)
            i = j
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            wipe(i, j)
            i = j
        elif src.startswith('"""', i):
            j = src.find('"""', i + 3)
            j = n if j < 0 else j + 3
            wipe(i + 3, j - 3)
            i = j
        elif src[i] == '"':
            j = i + 1
            depth = 0  # inside \( ... ) interpolation
            while j < n and src[j] != "\n":
                if depth == 0 and src[j] == "\\" and j + 1 < n and src[j + 1] == "(":
                    depth, j = 1, j + 2
                    continue
                if depth:
                    depth += {"(": 1, ")": -1}.get(src[j], 0)
                elif src[j] == "\\":
                    j += 2
                    continue
                elif src[j] == '"':
                    break
                j += 1
            wipe(i + 1, j)
            i = j + 1
        else:
            i += 1
    return "".join(out)


def match(s: str, i: int) -> int:
    """Index just past the bracket that closes the one at s[i]."""
    pair = {"(": ")", "{": "}", "[": "]"}
    stack = [pair[s[i]]]
    j = i + 1
    while j < len(s) and stack:
        c = s[j]
        if c in pair:
            stack.append(pair[c])
        elif stack and c == stack[-1]:
            stack.pop()
        j += 1
    return j


def chain_end(s: str, i: int) -> int:
    """From just after an expression, skip its `.modifier(...)` / `.modifier { }` chain."""
    while True:
        m = re.compile(r"\s*\.\s*\w+").match(s, i)
        if not m:
            return i
        i = m.end()
        while True:
            m2 = re.compile(r"\s*([({])").match(s, i)
            if not m2:
                break
            i = match(s, m2.end() - 1)


def enclosing_open(s: str, i: int) -> int:
    """Index of the nearest unclosed `{` before i, or -1."""
    depth = 0
    for j in range(i - 1, -1, -1):
        c = s[j]
        if c == "}":
            depth += 1
        elif c == "{":
            if depth == 0:
                return j
            depth -= 1
    return -1


def control_of(s: str, brace: int):
    """If the closure opening at `brace` is a control's label, return (kind, start_of_call)."""
    before = s[:brace].rstrip()
    if before.endswith("label:"):
        # `Button { action } label: { … }` or `Button(action: x, label: { … })` styles
        k = before[: -len("label:")].rstrip()
        if k.endswith("}"):  # the action closure; find its opening brace and the call before it
            depth = 0
            for j in range(len(k) - 1, -1, -1):
                if k[j] == "}":
                    depth += 1
                elif k[j] == "{":
                    depth -= 1
                    if depth == 0:
                        k = k[:j].rstrip()
                        break
        if k.endswith(")"):
            k = k[: open_paren(k)].rstrip()
        m = re.search(r"(\w+)$", k)
        if m and m.group(1) in CONTROLS:
            return m.group(1), m.start(1)
        return "label", len(k)
    if before.endswith(")"):
        p = open_paren(before)
        m = re.search(r"(\w+)\s*$", before[:p])
        if m and m.group(1) in CONTROLS:
            args = before[p:]
            # Button("Title") { action }: the closure is the action, not the label.
            if m.group(1) == "Button" and "action:" not in args:
                return None
            return m.group(1), m.start(1)
        return None
    m = re.search(r"(\w+)$", before)
    if m and m.group(1) in CONTROLS and m.group(1) != "Button":  # `Button {` is the action
        return m.group(1), m.start(1)
    return None


def open_paren(s: str) -> int:
    depth = 0
    for j in range(len(s) - 1, -1, -1):
        if s[j] == ")":
            depth += 1
        elif s[j] == "(":
            depth -= 1
            if depth == 0:
                return j
    return 0


def control_end(s: str, start: int) -> int:
    """End of a control call starting at `start` (its args, closures, `label:` closures)."""
    word = re.match(r"\w+", s[start:])
    i = start + (len(word.group(0)) if word else 0)
    while True:
        m = re.compile(r"\s*([({])").match(s, i)
        if m:
            i = match(s, m.end() - 1)
            continue
        m = re.compile(r"\s*\w+:\s*\{").match(s, i)  # trailing labelled closure (label:)
        if m:
            i = match(s, m.end() - 1)
            continue
        return i


def lint_file(path: Path):
    raw = path.read_text()
    s = blank(raw)
    lines = raw.splitlines()
    for m in re.finditer(r"\bImage\s*\(\s*systemName\s*:", s):
        line = s.count("\n", 0, m.start()) + 1
        if "a11y-ok" in lines[line - 1]:
            continue
        call_end = match(s, s.index("(", m.start()))
        chain = s[call_end:chain_end(s, call_end)]
        if any(t in chain for t in OK_IN_CHAIN):
            continue
        name = re.search(r'systemName\s*:\s*([^)\n]*)', raw[m.start():call_end])
        name = name.group(1).strip() if name else "?"
        brace, verdict = m.start(), None
        while True:
            brace = enclosing_open(s, brace)
            if brace < 0:
                verdict = "not hidden, not labelled, and not inside a control"
                break
            ctl = control_of(s, brace)
            if not ctl:
                continue
            kind, start = ctl
            label_body = s[brace:match(s, brace)]
            end = control_end(s, start)
            after = s[end:chain_end(s, end)]
            # Neither a control's own .accessibilityLabel nor a Text next to the icon counts:
            # SkipUI keeps the symbol's asset name readable beside them ("bubble.left…, Freestyle").
            _ = after
            if re.search(r"\b(Text|Label)\s*\(", label_body):
                verdict = f"next to a Text in a {kind}: TalkBack reads its name too; .accessibilityHidden(true)"
            else:
                verdict = f"inside a {kind} with no Text: give the icon .spokenAs(\"…\")"
            break
        if verdict:
            yield line, name, verdict


def labels_with_symbols(path: Path):
    """`Label(…, systemImage:)` calls (TalkBack reads the symbol name before the title)."""
    raw = path.read_text()
    s = blank(raw)
    lines = raw.splitlines()
    for m in re.finditer(r"(?<![\w.])Label\s*\(", s):
        end = match(s, s.index("(", m.start()))
        if re.search(r"\bsystemImage\s*:", s[m.start():end]):
            line = s.count("\n", 0, m.start()) + 1
            if "a11y-ok" not in lines[line - 1]:
                yield line


def traits_literals(path: Path):
    """`AccessibilityTraits` array literals, which overflow the stack on Android."""
    raw = path.read_text()
    s = blank(raw)
    for m in re.finditer(r"accessibility(?:Add|Remove)Traits\s*\(([^()]*)\)", s):
        if "[" in m.group(1):
            yield s.count("\n", 0, m.start()) + 1
    for m in re.finditer(r"\bAccessibilityTraits\(\s*\)", s):  # the same empty init
        yield s.count("\n", 0, m.start()) + 1


def main() -> int:
    strict = "--strict" in sys.argv
    findings = []
    for path in sorted(SRC.rglob("*.swift")):
        for line, name, why in lint_file(path):
            findings.append(f"{path.relative_to(ROOT)}:{line}: Image(systemName: {name}): {why}")
        for line in labels_with_symbols(path):
            findings.append(f"{path.relative_to(ROOT)}:{line}: Label(_, systemImage:): use decorativeSystemImage:")
        for line in traits_literals(path):
            findings.append(f"{path.relative_to(ROOT)}:{line}: AccessibilityTraits literal crashes Android: use .union")
    for f in findings:
        print(("error: " if strict else "warning: ") + f)
    if findings:
        print(f"{len(findings)} accessibility finding(s): add .accessibilityHidden(true) "
              f"if decorative, else .spokenAs(\"…\") on the icon (Palette.swift)")
    else:
        print("ok: every Android icon is hidden or labelled")
    return 1 if (strict and findings) else 0


if __name__ == "__main__":
    sys.exit(main())
