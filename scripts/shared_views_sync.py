#!/usr/bin/env python3
"""Keep the iOS view files the Android app compiles in step with DieKarteiAndroid/shared_views.txt.

The list holds paths under german-ai-flashcards/, one per line (# starts a comment). Each listed
file is a relative symlink in DieKarteiAndroid/Sources/DieKartei/SharedViews/, named like the
file. Real files in that folder (IOSViewShims.swift, AppTheme+Platform.swift) are Android's own
and left alone.

    python3 scripts/shared_views_sync.py            # relink from the list
    python3 scripts/shared_views_sync.py --check    # fail if the links and the list disagree
    python3 scripts/shared_views_sync.py --prune [FILE ...]
        slow (an Android build per round, ~30 s each): add the candidates (the given files, or
        every score-0/score-1 file shared_views.py ranks) to the list, make `fix`'s edits in
        them, build the Android module with `skip android build`, drop the files the compiler
        rejects, repeat until it builds, then write the list (dropped files with their first
        error as comments) and undo the edits in the dropped files. Prints the other edits Skip
        needs (see `lint`) as notes. Kotlin-side errors only show in the full app build
        (`skip app launch --android`), so run that before committing.
    python3 scripts/shared_views_sync.py --fix FILE ...
        make the safe mechanical iOS edits in those files: `private` off view state, `#Preview`
        under `#if !os(Android)` (both invisible on iOS). Review the diff.
"""
import os, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "german-ai-flashcards"
ANDROID = ROOT / "DieKarteiAndroid"
DIR = ANDROID / "Sources" / "DieKartei" / "SharedViews"
LIST = ANDROID / "shared_views.txt"
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def read_list():
    files = []
    for line in LIST.read_text().splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            files.append(line)
    return files


def write_list(files, notes=None):
    """The header comment, one path per line, then the files the last --prune dropped (with their
    first error) as comments."""
    head = []
    if LIST.exists():
        for line in LIST.read_text().splitlines():
            if not line.startswith("#") or line.startswith("# Tried and dropped"):
                break
            head.append(line)
    out = head + sorted(set(files))
    if notes:
        out += ["", "# Tried and dropped by the last --prune (first error):"]
        out += [f"#   {rel}: {why}" for rel, why in sorted(notes.items())]
    LIST.write_text("\n".join(out) + "\n")


def target(rel):
    return os.path.relpath(APP / rel, DIR)


def links():
    return {p.name: os.readlink(p) for p in DIR.iterdir() if p.is_symlink()}


def problems(files):
    """Where the links and the list disagree."""
    out = []
    names = {}
    for rel in files:
        name = pathlib.Path(rel).name
        if name in names:
            out.append(f"{rel}: same file name as {names[name]} (the links are flat)")
        names[name] = rel
        if not (APP / rel).exists():
            out.append(f"{rel}: listed in shared_views.txt but missing (moved or deleted?)")
    have = links()
    for name, rel in names.items():
        if name not in have:
            out.append(f"{rel}: listed but not linked (run scripts/shared_views_sync.py)")
        elif have[name] != target(rel):
            out.append(f"SharedViews/{name}: points to {have[name]}, the list says {rel}")
    for name in sorted(set(have) - set(names)):
        out.append(f"SharedViews/{name}: linked but not in shared_views.txt")
    return out


WRAPPERS = r"State|Environment|Binding|FocusState|AppStorage|Namespace|GestureState|ScaledMetric|StateObject|ObservedObject|Bindable"


def lint(s):
    """Hints for a candidate: the iOS-file edits Skip forces, found in 2.1-2.4 (each invisible on
    iOS). A static guess, so --prune prints them and the build decides."""
    issues = []
    for line in s.splitlines():
        if re.match(r"\s*import\s+(SwiftData|UIKit|AppKit|PencilKit|RealityKit|MLX\w*|AVFoundation|Vision|PhotosUI)\b", line):
            issues.append(f"imports {line.split()[1]} (Apple-only)")
    open_ifs = []
    for line in s.splitlines():
        if line.startswith("#if"):
            open_ifs.append(line.strip())
        elif line.startswith("#endif") and open_ifs:
            open_ifs.pop()
        elif line.startswith("#Preview") and "#if !os(Android)" not in open_ifs:
            issues.append("#Preview outside `#if !os(Android)` (no macro on Android)")
            break
    for m in re.finditer(rf"@({WRAPPERS})\b[^\n]*?\bprivate\s+(var|let)\s+(\w+)", s):
        issues.append(f"`private` on @{m.group(1)} `{m.group(3)}` (Skip can't bridge private view state)")
    for m in re.finditer(r"^\s*(?:private|fileprivate)\s+struct\s+(\w+)\s*:\s*[^{]*\b(View|ViewModifier)\b", s, re.M):
        issues.append(f"`private struct {m.group(1)}: {m.group(2)}` (Skip can't bridge private view types)")
    if re.search(r"accessibility(Add|Remove)?Traits\(\s*\[", s):
        issues.append("AccessibilityTraits array literal (crashes Android: use .isButton.union(...))")
    if re.search(r"Label\([^)]*systemImage:", s):
        issues.append("Label(_, systemImage:) (TalkBack reads the symbol name: decorativeSystemImage:)")
    return issues


def fix(s):
    """The two edits `lint` reports that are safe to make blindly: `private` off view state, and
    `#Preview` blocks under `#if !os(Android)`. (Private view *types* are left to a person: made
    internal, two files' `private struct Row` would collide.)"""
    s = re.sub(rf"(@(?:{WRAPPERS})\b[^\n]*?)\bprivate\s+(var|let)\b", r"\1\2", s)
    lines, out, i = s.split("\n"), [], 0
    depth_if = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("#if"):
            depth_if += 1
        elif line.startswith("#endif"):
            depth_if -= 1
        if line.startswith("#Preview") and depth_if == 0:
            out.append("#if !os(Android)")
            while True:  # this preview and any that follow it
                depth, j = 0, i
                while True:
                    depth += lines[j].count("{") - lines[j].count("}")
                    out.append(lines[j])
                    j += 1
                    if depth <= 0 and "{" in "".join(lines[i:j]):
                        break
                k = j
                while k < len(lines) and lines[k].strip() == "":
                    k += 1
                if k < len(lines) and lines[k].startswith("#Preview"):
                    out += lines[j:k]
                    i = k
                    continue
                i = j
                break
            out.append("#endif")
            continue
        out.append(line)
        i += 1
    return "\n".join(out)


def link(files):
    DIR.mkdir(parents=True, exist_ok=True)
    want = {pathlib.Path(rel).name: target(rel) for rel in files}
    for name, dest in links().items():
        if want.get(name) != dest:
            (DIR / name).unlink()
    have = links()
    for name, dest in want.items():
        if name not in have:
            (DIR / name).symlink_to(dest)


def build():
    env = dict(os.environ)
    r = subprocess.run(["bash", "-c", "source ~/.zprofile >/dev/null 2>&1; skip android build"],
                       cwd=ANDROID, capture_output=True, text=True, env=env)
    return r.returncode, ANSI.sub("", r.stdout + r.stderr)


def failing(log, files):
    """Listed files the compiler reports errors in, with their first error."""
    by_path = {}
    for rel in files:
        by_path[str((DIR / pathlib.Path(rel).name))] = rel
        by_path[str((APP / rel).resolve())] = rel
    bad = {}
    for m in re.finditer(r"^(/[^:\n]+\.swift):(\d+):\d+: error: (.*)$", log, re.M):
        path = m.group(1)
        rel = by_path.get(path) or by_path.get(str(pathlib.Path(path).resolve()))
        if rel and rel not in bad:
            bad[rel] = f"{m.group(3)[:140]} (line {m.group(2)})"
    return bad


def ranked_candidates(max_score=1):
    r = subprocess.run([sys.executable, str(ROOT / "docs/android-parity/tools/shared_views.py")],
                       cwd=ROOT, capture_output=True, text=True, check=True)
    out = []
    for m in re.finditer(r"^\| (\d+) \| \d+ \| `([^`]+)` \|", r.stdout, re.M):
        if int(m.group(1)) <= max_score:
            out.append(m.group(2))
    return out


def prune(extra):
    base = read_list()
    candidates = [c for c in (extra or ranked_candidates()) if c not in base]
    print(f"{len(base)} listed, trying {len(candidates)} more")
    # Make the safe edits (`fix`) in every candidate so the build reports the real blocker, and
    # put the files that don't make it back as they were.
    originals = {}
    for rel in candidates:
        path = APP / rel
        text = path.read_text(errors="ignore")
        if fix(text) != text:
            originals[rel] = text
            path.write_text(fix(text))
        for issue in lint(fix(text)):
            print(f"  note {rel}: {issue}")

    def restore(rels):
        for rel in rels:
            if rel in originals:
                (APP / rel).write_text(originals[rel])

    files, dropped = base + candidates, {}
    for round_ in range(1, 40):
        link(files)
        code, log = build()
        if code == 0:
            break
        bad = failing(log, files)
        bad_new = {k: v for k, v in bad.items() if k not in base}
        if not bad_new:
            link(base)
            restore(candidates)
            errs = [l for l in log.splitlines() if ": error:" in l][:15]
            print("\n".join(errs) or log[-3000:])
            sys.exit("build failed outside the candidates (a listed file, a shim or Android's "
                     "own code): fix that first; the links and the files are back as they were")
        for rel, why in sorted(bad_new.items()):
            print(f"round {round_}: drop {rel}: {why}")
        dropped.update(bad_new)
        files = [f for f in files if f not in bad_new]
    else:
        link(base)
        restore(candidates)
        sys.exit("gave up after 40 rounds; the links and the files are back as they were")
    restore(dropped)
    write_list(files, dropped)
    kept = [rel for rel in originals if rel in files]
    if kept:
        print("edited (private off view state, #Preview guarded): " + ", ".join(kept))
    print(f"{len(files)} files in shared_views.txt build for Android ({len(files) - len(base)} new, "
          f"{len(dropped)} dropped)")


def main():
    if "--fix" in sys.argv:
        for rel in [a for a in sys.argv[1:] if not a.startswith("--")]:
            path = APP / rel
            before = path.read_text()
            after = fix(before)
            if after != before:
                path.write_text(after)
                print(f"fixed {rel}")
        return
    if "--prune" in sys.argv:
        prune([a for a in sys.argv[1:] if not a.startswith("--")])
        return
    files = read_list()
    if "--check" in sys.argv:
        issues = problems(files)
        if issues:
            print("The iOS views the Android app compiles are out of step:")
            for line in issues:
                print("  " + line)
            print("Fix the file (the edits are invisible on iOS), or relink with")
            print("scripts/shared_views_sync.py after editing DieKarteiAndroid/shared_views.txt.")
            sys.exit(1)
        print(f"{len(files)} shared views linked")
        return
    link(files)
    print(f"linked {len(files)} files")


if __name__ == "__main__":
    main()
