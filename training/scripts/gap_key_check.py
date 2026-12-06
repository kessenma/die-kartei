#!/usr/bin/env python3
"""Gap key check: which bundled keyed gaps does the tutor doubt?

The tutor-as-scorer content check (docs/ON_DEVICE_AI.md ▸ 1). Every bundled multiple-choice gap
with a hand-written key (gap_choice_items.json, placement_grammar.json and its cloze texts,
grammar_exercises.json) is filled with each option and scored as the tutor's own reply to
"Übersetze ins Deutsche: <the item's English>" through the model's real chat template (thinking
off), as docs/on-device-ai/probes/scorer_probe.py does in its "en" mode. Listed: every item where
the key is not the best option, or leads the best other option by less than 3 nats (the lead the
app trusts, `TutorScorer.leadThreshold`).

It changes no content. A listed item is for a person to read: the key may be fine and the English
not say enough (praep-wechsel-011: "I'm driving the car in front of the garage." doesn't say the
car ends up there), or the item may have two right answers.

Needs mlx-lm (Python 3.12):
    uv venv --python 3.12 $SCRATCH/venv && uv pip install --python $SCRATCH/venv mlx-lm
    HF_HUB_OFFLINE=1 $SCRATCH/venv/bin/python training/scripts/gap_key_check.py \\
        [--model kessenma/gemma4-e2b-german-tutor-4bit] [--lead 3] [--out report.md] [--json rows.json]
"""
import argparse
import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "german-ai-flashcards" / "Resources"
NEUTRAL = "Schreibe einen korrekten deutschen Satz."
TRANSLATE = "Übersetze ins Deutsche: "


def items():
    """The probe's items, in its order (scorer_probe.py `items`)."""
    out = []
    for it in json.load(open(RES / "gap_choice_items.json"))["items"]:
        g = it["gaps"][0]
        out.append(dict(id=it["id"], file="gap_choice_items.json", set="reflexiv/" + it["focus"],
                        template=it["sentence"].replace("{1}", "{}"), options=g["options"], answer=g["answer"],
                        english=it.get("english", "")))
    pg = json.load(open(RES / "placement_grammar.json"))
    for it in pg["items"]:
        out.append(dict(id=it["id"], file="placement_grammar.json", set="placement/" + it["level"],
                        template=it["sentence"].replace("______", "{}"), options=it["options"], answer=it["correct"],
                        english=it.get("english", "")))
    for c in pg["cloze"]:
        for i, g in enumerate(c["gaps"]):
            t = c["text"]
            for j, other in enumerate(c["gaps"]):
                t = t.replace("{%d}" % j, "{}" if j == i else other["correct"])
            out.append(dict(id=f'{c["id"]}#{i}', file="placement_grammar.json (cloze)", set="placement/cloze",
                            template=t, options=g["options"], answer=g["correct"], english=""))
    for cat in json.load(open(RES / "grammar_exercises.json"))["categories"]:
        for ex in cat["exercises"]:
            out.append(dict(id=ex["id"], file="grammar_exercises.json", set="uebung/" + cat["id"],
                            template=ex["sentence"].replace("______", "{}"),
                            options=ex.get("options") or cat["options"], answer=ex["correctAnswer"],
                            english=ex.get("english", "")))
    return [o for o in out if o["template"].count("{}") == 1 and o["answer"] in o["options"]]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--model", default="kessenma/gemma4-e2b-german-tutor-4bit")
    ap.add_argument("--lead", type=float, default=3.0, help="list items whose key leads by less than this (nats)")
    ap.add_argument("--out", help="write the markdown report here (default: stdout)")
    ap.add_argument("--json", help="write every scored row here")
    args = ap.parse_args()

    from transformers import AutoTokenizer
    _orig = AutoTokenizer.register

    def _safe(*a, **k):
        try:
            _orig(*a, **k)
        except Exception:
            pass
    AutoTokenizer.register = _safe
    import mlx.core as mx
    import mlx.nn as nn
    from mlx_lm import load

    model, tok = load(args.model)
    inner = tok._tokenizer if hasattr(tok, "_tokenizer") else tok

    prefixes = {}

    def prefix(user):
        if user not in prefixes:
            pre = tok.apply_chat_template([{"role": "user", "content": user}], add_generation_prompt=True,
                                          enable_thinking=False)
            if isinstance(pre, str):
                pre = inner.encode(pre, add_special_tokens=False)
            prefixes[user] = list(pre)
        return prefixes[user]

    def score(text, user):
        pre = prefix(user)
        ids = inner.encode(text, add_special_tokens=False)
        logits = model(mx.array(pre + ids)[None])
        lp = nn.log_softmax(logits[0, len(pre) - 1:-1, :].astype(mx.float32), axis=-1)
        return float(mx.take_along_axis(lp, mx.array(ids)[:, None], axis=-1).sum().item())

    rows = []
    t0 = time.time()
    for it in items():
        user = TRANSLATE + it["english"] if it["english"] else NEUTRAL
        scored = {}
        for o in it["options"]:
            s = it["template"].format(o)
            s = s[0].upper() + s[1:] if it["template"].startswith("{}") else s
            scored[o] = score(s, user)
        key = scored[it["answer"]]
        best_other, other_score = max(((o, v) for o, v in scored.items() if o != it["answer"]), key=lambda x: x[1])
        rows.append(dict(id=it["id"], file=it["file"], set=it["set"], answer=it["answer"], english=it["english"],
                         sentence=it["template"].format("[" + it["answer"] + "]"),
                         key_lead=round(key - other_score, 2), rival=best_other,
                         scores={o: round(v, 2) for o, v in sorted(scored.items(), key=lambda x: -x[1])}))
    secs = time.time() - t0

    doubted = sorted((r for r in rows if r["key_lead"] < args.lead), key=lambda r: r["key_lead"])
    loses = [r for r in doubted if r["key_lead"] < 0]
    lines = [f"# Gap key check · {args.model}", "",
             f"{len(rows)} bundled keyed gaps, scored with the item's English (or the neutral request for the "
             f"cloze texts) in {secs:.0f} s. The key loses on {len(loses)}; it leads by less than "
             f"{args.lead:g} nats on {len(doubted) - len(loses)} more. Nothing was changed: read each one.", "",
             "| Item | File | Sentence (key in brackets) | English | Key lead | Best other |",
             "|---|---|---|---|---|---|"]
    for r in doubted:
        lines.append(f"| `{r['id']}` | {r['file']} | {r['sentence']} | {r['english'] or '—'} | "
                     f"{r['key_lead']:+.2f} | {r['rival']} |")
    report = "\n".join(lines) + "\n"
    if args.out:
        Path(args.out).write_text(report)
    else:
        sys.stdout.write(report)
    if args.json:
        json.dump(rows, open(args.json, "w"), ensure_ascii=False, indent=1)
    print(f"[gap_key_check] {len(rows)} items, {len(loses)} key loses, {len(doubted)} below {args.lead:g} nats, "
          f"{secs / len(rows) * 1000:.0f} ms per item", file=sys.stderr)


if __name__ == "__main__":
    main()
