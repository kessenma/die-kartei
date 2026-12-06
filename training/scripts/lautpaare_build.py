#!/usr/bin/env python3
"""Build german-ai-flashcards/Resources/lautpaare.json from the authored candidates.

Reads training/lautpaare/lautpaare_candidates.json (written by hand, never generated) and the
voice check's summary (training/lautpaare/voice_check_summary.json, from
lautpaare_voice_check.py), then writes the pairs the check kept. Each word gets its source:

  * goethe-a1 / goethe-a2 / goethe-b1: the word, or its lemma, is a headword of that Goethe list
    (the lowest level wins; Resources/a1|a2|b1_vocabulary.json);
  * wiktionary: the word form is in the bundled Wiktionary db (Resources/wiktionary_de.db);
  * closed-class: a function word neither list carries (wen, ihn, den, vier, diese), marked
    `closedClass` by hand in the candidates.

A word with no source stops the build. `--check` validates the bundled file against the same
rules without writing (scripts/check_content.py calls it).

    python3 training/scripts/lautpaare_build.py            # write the resource
    python3 training/scripts/lautpaare_build.py --check    # validate the bundled resource
"""
from __future__ import annotations

import argparse
import json
import sqlite3
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
RES = REPO / "german-ai-flashcards/Resources"
CANDIDATES = REPO / "training/lautpaare/lautpaare_candidates.json"
SUMMARY = REPO / "training/lautpaare/voice_check_summary.json"
OUT = RES / "lautpaare.json"
VERSION = 1
POS = {"noun", "verb", "adjective", "adverb", "pronoun", "preposition", "conjunction", "article",
       "determiner", "numeral"}


def pair_id(a: str, b: str) -> str:
    fold = str.maketrans({"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss", "Ä": "ae", "Ö": "oe", "Ü": "ue"})
    return f"{a.translate(fold).lower()}-{b.translate(fold).lower()}"


class Sources:
    def __init__(self) -> None:
        self.goethe: dict[str, dict[str, str]] = {}
        for level in ("a1", "a2", "b1"):
            for e in json.loads((RES / f"{level}_vocabulary.json").read_text(encoding="utf-8")):
                self.goethe.setdefault(level, {})[e["word"]] = e["word"]
        db = sqlite3.connect(RES / "wiktionary_de.db")
        self.wikt = {r[0] for r in db.execute("select word from words")}

    def level(self, *forms: str | None) -> str | None:
        for level in ("a1", "a2", "b1"):
            if any(f and f in self.goethe[level] for f in forms):
                return level.upper()
        return None

    def source(self, w: dict) -> tuple[str | None, str | None]:
        level = self.level(w["text"], w.get("lemma"))
        if level and self.level(w["text"]):
            return level, f"goethe-{level.lower()}"
        if w["text"] in self.wikt:
            return level, "wiktionary"
        if level:
            return level, f"goethe-{level.lower()}"
        if w.get("closedClass") or w.get("source") == "closed-class":
            return None, "closed-class"
        return None, None


def problems(data: dict, sources: Sources | None) -> list[str]:
    found = []
    contrasts = {c["id"] for c in data["contrasts"]}
    seen = set()
    for c in data["contrasts"]:
        if not any(p["contrast"] == c["id"] for p in data["pairs"]):
            found.append(f"contrast {c['id']} has no pairs")
        for k in ("label", "english", "tip"):
            if not c.get(k):
                found.append(f"contrast {c['id']}: no {k}")
    for p in data["pairs"]:
        pid = p.get("id") or pair_id(p["a"]["text"], p["b"]["text"])
        if pid in seen:
            found.append(f"duplicate pair {pid}")
        seen.add(pid)
        if p["contrast"] not in contrasts:
            found.append(f"{pid}: unknown contrast {p['contrast']}")
        if p["a"]["text"] == p["b"]["text"]:
            found.append(f"{pid}: the same word twice")
        for side in ("a", "b"):
            w = p[side]
            if not w.get("english"):
                found.append(f"{pid}: {w['text']} has no English")
            if w.get("pos") not in POS:
                found.append(f"{pid}: {w['text']} has part of speech {w.get('pos')!r}")
            if " " in w["text"]:
                found.append(f"{pid}: {w['text']} is not one word")
            if sources is not None:
                _, src = sources.source(w)
                if src is None:
                    found.append(f"{pid}: {w['text']} is in no Goethe list, not in the Wiktionary db, and not marked closedClass")
                if "source" in w and src is not None and w["source"] != src:
                    found.append(f"{pid}: {w['text']} source {w['source']} but the lists say {src}")
    return found


def build() -> None:
    data = json.loads(CANDIDATES.read_text(encoding="utf-8"))
    sources = Sources()
    issues = problems(data, sources)
    if issues:
        sys.exit("candidates have problems:\n  " + "\n  ".join(issues))
    summary = json.loads(SUMMARY.read_text(encoding="utf-8")) if SUMMARY.exists() else None
    if summary is None:
        sys.exit(f"no voice check summary at {SUMMARY}: run lautpaare_voice_check.py first")
    checked = {p["id"]: p for p in summary["pairs"]}
    pairs = []
    for p in data["pairs"]:
        pid = pair_id(p["a"]["text"], p["b"]["text"])
        check = checked.get(pid)
        if check is None:
            sys.exit(f"{pid} was not voice-checked")
        if not check["keep"]:
            continue
        out = {"id": pid, "contrast": p["contrast"]}
        for side in ("a", "b"):
            w = dict(p[side])
            level, src = sources.source(w)
            w.pop("closedClass", None)
            if level:
                w["goethe"] = level
            w["source"] = src
            out[side] = w
        out["macVoices"] = check["voices"]
        out["macVoicesPassed"] = check["passed"]
        pairs.append(out)
    used = {p["contrast"] for p in pairs}
    resource = {
        "version": VERSION,
        "about": "Lautpaare · Sound pairs. Authored by hand (training/lautpaare/lautpaare_candidates.json), "
                 "kept when the German macOS voices said them apart (training/lautpaare/VOICE_CHECK.md). "
                 "Built by training/scripts/lautpaare_build.py; do not edit by hand.",
        "contrasts": [c for c in data["contrasts"] if c["id"] in used],
        "pairs": pairs,
    }
    OUT.write_text(json.dumps(resource, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    dropped = len(data["pairs"]) - len(pairs)
    print(f"wrote {OUT.relative_to(REPO)}: {len(pairs)} pairs in {len(resource['contrasts'])} contrasts ({dropped} dropped by the voice check)")


def check() -> int:
    data = json.loads(OUT.read_text(encoding="utf-8"))
    issues = problems(data, Sources())
    for p in data["pairs"]:
        if p["id"] != pair_id(p["a"]["text"], p["b"]["text"]):
            issues.append(f"{p['id']}: id doesn't match its words")
        for side in ("a", "b"):
            if not p[side].get("source"):
                issues.append(f"{p['id']}: {p[side]['text']} has no source")
    if issues:
        print("lautpaare.json:\n  " + "\n  ".join(issues))
        return 1
    print(f"lautpaare.json OK: {len(data['pairs'])} pairs, {len(data['contrasts'])} contrasts")
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    if args.check:
        sys.exit(check())
    build()
