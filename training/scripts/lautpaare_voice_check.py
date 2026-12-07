#!/usr/bin/env python3
"""Lautpaare voice check: can each German system voice on this Mac say each pair apart?

Every word of every candidate pair (training/lautpaare/lautpaare_candidates.json) is rendered in
every German macOS voice (`say -v <identifier>`, AIFF → 16 kHz mono WAV with afconvert) and played
to the German tutor's own audio encoder (Gemma 4 E2B tutor, 4-bit, through mlx-vlm). The tutor is
the listener; nothing it says reaches the app.

Per clip it measures:
  * margin: log P(target) − log P(other) when asked „Welches Wort hörst du: "A" oder "B"?“,
    averaged over both orders of the two words (the listener leans to whichever is named first);
  * free: what it writes when asked „Welches Wort hörst du?“ with no choices (shown for colour).

Per pair and voice:
  * right   = both clips' margins > 0: the right word came back for both words (the raw test);
  * shift   = (margin_a + margin_b) / 2: how far the two clips pull apart in the right direction.
    The listener has strong word priors (it hears „Stadt“ for almost anything near it, a rarer
    word scores lower whatever was said); `shift` cancels that prior, because the same prior sits
    in both clips' margins with opposite signs. A pair passes in a voice when shift ≥ threshold.

The threshold is measured, not picked: the null is the same word said by two different voices
((margin of word a in voice v − margin of word a in voice w) / 2, every pair, word and voice
pair), which is how far two clips drift apart when nothing differs but the voice. The default
threshold is that null's 80th percentile. A pair is kept when it passes in at least half the
voices; a pair whose two words the voices can't tell apart passes a voice ~20% of the time, so it
survives that rule ~3% of the time (binomial, 10 voices). Caveats: the listener is a small
model, not a native speaker; macOS `say` voices are not the iOS voices (same names, other
engines and builds); a native speaker's listen-through is still owed.

    HF_HUB_OFFLINE=1 <venv>/bin/python training/scripts/lautpaare_voice_check.py render
    HF_HUB_OFFLINE=1 <venv>/bin/python training/scripts/lautpaare_voice_check.py listen
    python3 training/scripts/lautpaare_voice_check.py summary [--threshold X]

`listen` appends to the results file and skips clips already scored, so it can be resumed.

Android voices (docs/ON_DEVICE_AI.md ▸ 4 ▸ Android): the app's Settings ▸ Developer ▸ Lautpaare
voice check renders the words on the phone (`TextToSpeech.synthesizeToFile`) into
files/lautpaare-voicecheck/<voice>/<word>.wav; pull that folder, then

    LAUTPAARE_CLIPS=<clips> LAUTPAARE_OUT=training/lautpaare/pixel python3 … android <pulled folder>
    LAUTPAARE_CLIPS=<clips> LAUTPAARE_OUT=training/lautpaare/pixel HF_HUB_OFFLINE=1 <venv>/bin/python … listen --pairs kept
    LAUTPAARE_CLIPS=<clips> LAUTPAARE_OUT=training/lautpaare/pixel python3 … summary --threshold 0.28 --title "…"

`android` converts the phone's WAVs to the 16 kHz mono clips the listener reads and writes
voices.json; `--pairs kept` scores the bundled (kept) pairs first and only them. A summary written
to the default VOICE_CHECK.md keeps everything below its `<!-- not generated -->` line.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CANDIDATES = REPO / "training/lautpaare/lautpaare_candidates.json"
BUNDLE = REPO / "german-ai-flashcards/Resources/lautpaare.json"
OUT = Path(os.environ.get("LAUTPAARE_OUT", REPO / "training/lautpaare"))
if not OUT.is_absolute():
    OUT = REPO / OUT
RESULTS = OUT / "voice_check_results.jsonl"
SUMMARY_JSON = OUT / "voice_check_summary.json"
SUMMARY_MD = OUT / "VOICE_CHECK.md"
KEEP_MARK = "<!-- not generated -->"
CLIPS = Path(os.environ.get("LAUTPAARE_CLIPS", Path.home() / ".hermes/cache/scratch/ai-lautpaare/vc/clips"))
MODEL = "kessenma/gemma4-e2b-german-tutor-4bit"

VOICE_LIST_SWIFT = """
import AVFoundation
for v in AVSpeechSynthesisVoice.speechVoices() where v.language.hasPrefix("de") {
  print(v.identifier + "\\t" + v.name + "\\t" + String(v.quality.rawValue) + "\\t" + v.language)
}
"""


def pairs():
    data = json.loads(CANDIDATES.read_text(encoding="utf-8"))
    out = []
    for p in data["pairs"]:
        a, b = p["a"]["text"], p["b"]["text"]
        out.append({"id": pair_id(a, b), "contrast": p["contrast"], "a": a, "b": b})
    return out


def kept_ids():
    """The pairs the app bundles (the Mac check's kept ones)."""
    data = json.loads(BUNDLE.read_text(encoding="utf-8"))
    return {pair_id(p["a"]["text"], p["b"]["text"]) for p in data["pairs"]}


def android(args):
    """The phone's renders (<folder>/<voice>/<word>.wav + voices.json) as 16 kHz mono clips."""
    src = Path(args.folder)
    vs = json.loads((src / "voices.json").read_text())
    words = sorted({w for p in pairs() for w in (p["a"], p["b"])})
    missing = 0
    for v in vs:
        (CLIPS / v["tag"]).mkdir(parents=True, exist_ok=True)
        for w in words:
            got = src / v["id"] / f"{w}.wav"
            wav = clip_path(v["tag"], w)
            if not got.exists():
                missing += 1
                continue
            if not wav.exists():
                subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(got), str(wav)], check=True)
    (CLIPS / "voices.json").write_text(json.dumps(vs, indent=1, ensure_ascii=False))
    print(f"{len(vs)} voices × {len(words)} words into {CLIPS}; {missing} not rendered on the phone")


def pair_id(a: str, b: str) -> str:
    fold = str.maketrans({"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss", "Ä": "ae", "Ö": "oe", "Ü": "ue"})
    return f"{a.translate(fold).lower()}-{b.translate(fold).lower()}"


def voices():
    """German voices as (identifier, short tag, display name), from AVSpeechSynthesisVoice so two
    voices with one name (Anna compact and super-compact) stay apart; `say -v '?'` as a fallback."""
    try:
        env = dict(os.environ, DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer")
        src = CLIPS.parent / "voices.swift"
        src.parent.mkdir(parents=True, exist_ok=True)
        src.write_text(VOICE_LIST_SWIFT)
        out = subprocess.run(["xcrun", "swift", str(src)], capture_output=True, text=True, env=env, timeout=300).stdout
        found = []
        for line in out.splitlines():
            ident, name, quality, lang = line.split("\t")
            if not lang.startswith("de-DE"):
                continue
            # com.apple.voice.<compact|super-compact|enhanced|premium>.de-DE.Name, com.apple.eloquence.de-DE.Name
            parts = ident.split(".")
            kind = parts[3] if ident.startswith("com.apple.voice.") else parts[2]
            tag = f"{name}-{kind}"
            found.append((ident, tag, f"{name} ({kind})"))
        if found:
            return found
    except Exception as e:  # noqa: BLE001
        print("AVSpeech voice list failed, using say -v '?':", e, file=sys.stderr)
    out = subprocess.run(["say", "-v", "?"], capture_output=True, text=True).stdout
    names = sorted({line.split()[0] for line in out.splitlines() if "de_DE" in line})
    return [(n, n, n) for n in names]


def clip_path(tag: str, word: str) -> Path:
    return CLIPS / tag / f"{word}.wav"


def render(args):
    vs = voices()
    words = sorted({w for p in pairs() for w in (p["a"], p["b"])})
    print(f"{len(vs)} voices × {len(words)} words")
    for ident, tag, _ in vs:
        (CLIPS / tag).mkdir(parents=True, exist_ok=True)
        for w in words:
            wav = clip_path(tag, w)
            if wav.exists():
                continue
            aiff = wav.with_suffix(".aiff")
            subprocess.run(["say", "-v", ident, "-o", str(aiff), w], check=True)
            subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1", str(aiff), str(wav)], check=True)
            aiff.unlink()
    (CLIPS / "voices.json").write_text(json.dumps([{"id": i, "tag": t, "name": n} for i, t, n in vs], indent=1))
    print("rendered into", CLIPS)


class Listener:
    def __init__(self):
        import mlx.core as mx
        from mlx_vlm import generate, load
        from mlx_vlm.generate.ar import should_add_special_tokens
        from mlx_vlm.prompt_utils import apply_chat_template
        from mlx_vlm.utils import prepare_inputs

        self.mx, self.generate_fn, self.template, self.prepare = mx, generate, apply_chat_template, prepare_inputs
        self.model, self.proc = load(MODEL)
        self.cfg = self.model.config
        self.special = should_add_special_tokens(self.cfg.model_type, self.proc)

    def logprob(self, wav: str, question: str, answer: str) -> float:
        mx = self.mx
        prompt = self.template(self.proc, self.cfg, question, num_audios=1)
        head = self.prepare(self.proc, audio=[wav], prompts=[prompt], add_special_tokens=self.special)
        full = self.prepare(self.proc, audio=[wav], prompts=[prompt + answer], add_special_tokens=self.special)
        n0, n1 = head["input_ids"].shape[1], full["input_ids"].shape[1]
        data = {k: v for k, v in full.items() if k not in ("input_ids", "pixel_values", "attention_mask")}
        # mask=None: the processor's 0/1 attention mask breaks the causal mask in this path.
        out = self.model(full["input_ids"], None, mask=None, **data)
        logits = (out.logits if hasattr(out, "logits") else out)[0].astype(mx.float32)
        logp = logits - mx.logsumexp(logits, axis=-1, keepdims=True)
        ids = full["input_ids"][0].tolist()
        return float(sum(logp[i - 1, ids[i]].item() for i in range(n0, n1)))

    def free(self, wav: str) -> str:
        prompt = self.template(self.proc, self.cfg, "Welches Wort hörst du? Antworte nur mit dem Wort.", num_audios=1)
        r = self.generate_fn(self.model, self.proc, prompt, audio=[wav], max_tokens=8, temperature=0.0, verbose=False)
        return (r.text if hasattr(r, "text") else str(r)).strip()


def listen(args):
    vs = json.loads((CLIPS / "voices.json").read_text())
    done = set()
    if RESULTS.exists():
        for line in RESULTS.read_text().splitlines():
            r = json.loads(line)
            done.add((r["pair"], r["voice"], r["target"]))
    chosen = pairs()
    if args.pairs == "kept":
        keep = kept_ids()
        chosen = [p for p in chosen if p["id"] in keep]
    todo = [(p, v, t) for p in chosen for v in vs for t in ("a", "b")
            if (p["id"], v["tag"], t) not in done and clip_path(v["tag"], p[t]).exists()]
    if args.limit:
        todo = todo[: args.limit]
    print(f"{len(todo)} clips to score", flush=True)
    if not todo:
        return
    lis = Listener()
    OUT.mkdir(parents=True, exist_ok=True)
    started = time.time()
    with RESULTS.open("a") as f:
        for n, (p, v, t) in enumerate(todo, 1):
            target, other = (p["a"], p["b"]) if t == "a" else (p["b"], p["a"])
            wav = str(clip_path(v["tag"], target))
            margins = []
            for first, second in ((p["a"], p["b"]), (p["b"], p["a"])):
                q = f'Welches Wort hörst du: "{first}" oder "{second}"? Antworte nur mit dem Wort.'
                margins.append(lis.logprob(wav, q, target) - lis.logprob(wav, q, other))
            heard = lis.free(wav) if not args.no_free else ""
            row = {"pair": p["id"], "contrast": p["contrast"], "voice": v["tag"], "target": t, "word": target,
                   "margin": round(sum(margins) / 2, 3), "margins": [round(m, 3) for m in margins], "free": heard}
            f.write(json.dumps(row, ensure_ascii=False) + "\n")
            f.flush()
            if n % 25 == 0:
                rate = (time.time() - started) / n
                print(f"{n}/{len(todo)} · {rate:.2f} s/clip · ~{rate * (len(todo) - n) / 60:.0f} min left", flush=True)
    print("done", flush=True)


def norm(s: str) -> str:
    return re.sub(r"[^\wäöüß]", "", s.lower())


def null_shifts(rows, vs):
    margin = {(r["pair"], r["target"], r["voice"]): r["margin"] for r in rows}
    out = []
    for p in {r["pair"] for r in rows}:
        for t in ("a", "b"):
            for v in vs:
                for w in vs:
                    if v != w and (p, t, v) in margin and (p, t, w) in margin:
                        out.append((margin[(p, t, v)] - margin[(p, t, w)]) / 2)
    return sorted(out)


def summary(args):
    rows = [json.loads(line) for line in RESULTS.read_text().splitlines()]
    vs = [v["tag"] for v in json.loads((CLIPS / "voices.json").read_text())]
    by = {}
    for r in rows:
        by.setdefault((r["pair"], r["voice"]), {})[r["target"]] = r
    null = null_shifts(rows, vs)
    quantile = lambda q: null[min(len(null) - 1, int(q * (len(null) - 1)))]
    if args.threshold is None:
        args.threshold = round(quantile(0.8), 2)
    null_line = (f"Null (same word, two voices; {len(null)} comparisons): median {quantile(0.5):.2f}, "
                 f"80th percentile {quantile(0.8):.2f}, 90th {quantile(0.9):.2f}, 95th {quantile(0.95):.2f}.")
    out_pairs = []
    per_voice = {v: {"passed": 0, "right": 0, "failed": []} for v in vs}
    for p in pairs():
        cells = {}
        for v in vs:
            c = by.get((p["id"], v), {})
            if "a" not in c or "b" not in c:
                continue
            ma, mb = c["a"]["margin"], c["b"]["margin"]
            shift = (ma + mb) / 2
            right = ma > 0 and mb > 0
            passed = shift >= args.threshold
            free_right = norm(c["a"]["free"]) == norm(p["a"]) and norm(c["b"]["free"]) == norm(p["b"])
            cells[v] = {"shift": round(shift, 2), "right": right, "passed": passed, "freeRight": free_right,
                        "free": [c["a"]["free"], c["b"]["free"]]}
            per_voice[v]["passed"] += passed
            per_voice[v]["right"] += right
            if not passed:
                per_voice[v]["failed"].append(p["id"])
        n = len(cells)
        if n == 0:  # not scored in this set (listen --pairs kept)
            continue
        passed = sum(c["passed"] for c in cells.values())
        right = sum(c["right"] for c in cells.values())
        free = sum(c["freeRight"] for c in cells.values())
        keep = n > 0 and passed * 2 >= n
        out_pairs.append({**p, "voices": n, "passed": passed, "right": right, "freeRight": free, "keep": keep,
                          "cells": cells})
    summary = {"model": MODEL, "threshold": args.threshold, "null": null_line, "voices": vs, "pairs": out_pairs,
               "perVoice": per_voice}
    SUMMARY_JSON.write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n")

    lines = [f"# {args.title}", "",
             f"Generated by `training/scripts/lautpaare_voice_check.py summary --threshold {args.threshold}`.",
             "Pass = the two clips pull apart in the right direction by at least the threshold (nats),",
             "which cancels the listener's word priors. Right = the right word came back for both clips",
             "(forced choice). Free = what it wrote with no choices given, for both clips.", "", null_line,
             f"Threshold {args.threshold} (the null's 80th percentile unless given). Kept = passes in at least half the voices.", "",
             f"Voices: {', '.join(vs)}", "",
             "| Pair | Contrast | Pass | Right | Free | Kept | Failed in |", "|---|---|---|---|---|---|---|"]
    for p in out_pairs:
        failed = [v for v, c in p["cells"].items() if not c["passed"]]
        lines.append(f"| {p['a']} / {p['b']} | {p['contrast']} | {p['passed']}/{p['voices']} | {p['right']}/{p['voices']} "
                     f"| {p['freeRight']}/{p['voices']} | {'yes' if p['keep'] else '**dropped**'} | {', '.join(failed) or '–'} |")
    lines += ["", "| Voice | Pairs passed | Both right | Failed pairs |", "|---|---|---|---|"]
    for v in vs:
        pv = per_voice[v]
        lines.append(f"| {v} | {pv['passed']}/{len(out_pairs)} | {pv['right']}/{len(out_pairs)} | {', '.join(pv['failed']) or '–'} |")
    kept = sum(p["keep"] for p in out_pairs)
    lines += ["", f"Kept {kept} of {len(out_pairs)} pairs."]
    tail = ""
    if SUMMARY_MD.exists() and KEEP_MARK in SUMMARY_MD.read_text():
        tail = "\n" + KEEP_MARK + SUMMARY_MD.read_text().split(KEEP_MARK, 1)[1]
    SUMMARY_MD.write_text("\n".join(lines) + "\n" + tail)
    print("\n".join(lines))


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("render")
    an = sub.add_parser("android")
    an.add_argument("folder", help="the pulled files/lautpaare-voicecheck folder")
    li = sub.add_parser("listen")
    li.add_argument("--limit", type=int, default=0)
    li.add_argument("--no-free", action="store_true")
    li.add_argument("--pairs", choices=["all", "kept"], default="all")
    su = sub.add_parser("summary")
    su.add_argument("--threshold", type=float, default=None, help="default: the null's 80th percentile")
    su.add_argument("--title", default="Lautpaare voice check (macOS voices, Gemma 4 E2B tutor as the listener)")
    args = ap.parse_args()
    {"render": render, "android": android, "listen": listen, "summary": summary}[args.cmd](args)


if __name__ == "__main__":
    main()
