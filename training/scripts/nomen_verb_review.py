#!/usr/bin/env python3
"""After the read: merge a Nomen + Verb run into the app (docs/NOMEN_VERB.md ▸ The pipeline, step 6).

    python3 scripts/nomen_verb_review.py data/nomen-verb/2026-12            # what has been read
    python3 scripts/nomen_verb_review.py data/nomen-verb/2026-12 --merge    # write the bundle

The reader marks `reads_right` in the run's review.csv: ✓ (or y/yes/ok) keeps a row, ✗ (or n/no)
drops it. A ✗ is fixed at its source (seed_pairs.txt, trap_verdicts.txt, example_overrides.txt)
and the run rebuilt, never in the output files. --merge refuses while a passing row is unread,
writes german-ai-flashcards/Resources/nomen_verb.json from the run's candidates.json minus the ✗
rows, gates it with `kasus-cli audit-nomenverb --golden`, and prints the golden row to paste into
NomenVerbFixtures.golden.
"""
from __future__ import annotations

import argparse
import csv
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
BUNDLE = REPO / "german-ai-flashcards/Resources/nomen_verb.json"
CLI = ROOT / "kasus_cli/build/kasus-cli"
YES = {"✓", "y", "yes", "ok", "ja", "j", "x"}
NO = {"✗", "n", "no", "nein"}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("run", type=Path)
    ap.add_argument("--merge", action="store_true")
    args = ap.parse_args()
    run = args.run if args.run.is_absolute() else ROOT / args.run
    rows = list(csv.DictReader((run / "review.csv").open()))
    passing = [r for r in rows if r["gate"] == "ok"]
    verdict = {r["id"]: r["reads_right"].strip().lower() for r in rows}
    kept = [r for r in passing if verdict[r["id"]] in YES]
    dropped = [r for r in passing if verdict[r["id"]] in NO]
    unread = [r for r in passing if verdict[r["id"]] not in YES | NO]
    print(f"{len(passing)} passing rows: {len(kept)} ✓, {len(dropped)} ✗, {len(unread)} unread")
    for r in dropped:
        print(f"  ✗ {r['id']}: {r['note']}")
    if not args.merge:
        return 0
    if unread:
        print("Not merging: unread rows: " + ", ".join(r["id"] for r in unread[:10]) + (" …" if len(unread) > 10 else ""))
        return 1
    file = json.loads((run / "candidates.json").read_text())
    keep = {r["id"] for r in kept}
    file["entries"] = [e for e in file["entries"] if e["id"] in keep]
    BUNDLE.write_text(json.dumps(file, ensure_ascii=False, indent=1) + "\n")
    print(f"wrote {BUNDLE.relative_to(REPO)}: {len(file['entries'])} pairs")
    if not CLI.exists():
        subprocess.run([str(ROOT / "kasus_cli/build.sh")], check=True)
    return subprocess.run([str(CLI), "audit-nomenverb", str(BUNDLE), "--golden"]).returncode


if __name__ == "__main__":
    sys.exit(main())
