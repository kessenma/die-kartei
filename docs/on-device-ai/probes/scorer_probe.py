#!/usr/bin/env python3
"""Tutor-as-scorer probe: does the tutor give the keyed answer the highest sentence probability?

For each bundled multiple-choice gap (gold key written by hand), fill the gap with every option,
score the whole sentence as plain text (sum of next-token log-probabilities, BOS first), and take
the best. No generation, no prompt. Read-only on the repo.

Usage: python scorer_probe.py <hf repo id> <label>
"""
import json
import sys
import time
from collections import defaultdict
from pathlib import Path

RES = Path.home() / "ws/die-kartei/german-ai-flashcards/Resources"
OUT = Path(__file__).parent / "results"  # git-ignored output, not committed


def items():
    out = []
    for it in json.load(open(RES / "gap_choice_items.json"))["items"]:
        g = it["gaps"][0]
        out.append(dict(id=it["id"], set="reflexiv/" + it["focus"], level=it.get("level", ""),
                        template=it["sentence"].replace("{1}", "{}"), options=g["options"], answer=g["answer"], english=it.get("english", "")))
    pg = json.load(open(RES / "placement_grammar.json"))
    for it in pg["items"]:
        out.append(dict(id=it["id"], set="placement/" + it["level"], level=it["level"],
                        template=it["sentence"].replace("______", "{}"), options=it["options"], answer=it["correct"], english=it.get("english", "")))
    for c in pg["cloze"]:
        for i, g in enumerate(c["gaps"]):
            t = c["text"]
            for j, other in enumerate(c["gaps"]):
                t = t.replace("{%d}" % j, "{}" if j == i else other["correct"])
            out.append(dict(id=f'{c["id"]}#{i}', set="placement/cloze", level=c["level"],
                            template=t, options=g["options"], answer=g["correct"], english=""))
    for cat in json.load(open(RES / "grammar_exercises.json"))["categories"]:
        for ex in cat["exercises"]:
            out.append(dict(id=ex["id"], set="uebung/" + cat["id"], level="",
                            template=ex["sentence"].replace("______", "{}"),
                            options=ex.get("options") or cat["options"], answer=ex["correctAnswer"], english=ex.get("english", "")))
    return [o for o in out if o["template"].count("{}") == 1 and o["answer"] in o["options"]]


def main():
    repo, label = sys.argv[1], sys.argv[2]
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

    model, tok = load(repo)

    mode = sys.argv[3] if len(sys.argv) > 3 else "chat"
    inner = tok._tokenizer if hasattr(tok, "_tokenizer") else tok
    if mode in ("chat", "en"):
        # The tutors are chat models: score the sentence as the model's own turn after a neutral
        # request, through the real chat template (BOS included), thinking off as in the app.
        msgs = [{"role": "user", "content": "Schreibe einen korrekten deutschen Satz."}]
        prefix = tok.apply_chat_template(msgs, add_generation_prompt=True, enable_thinking=False)
        if isinstance(prefix, str):
            prefix = inner.encode(prefix, add_special_tokens=False)
        prefix = list(prefix)
    else:
        prefix = [inner.bos_token_id]
    print("mode", mode, "prefix tokens", len(prefix), repr(inner.decode(prefix))[:160])

    def chat_prefix(content):
        pre = tok.apply_chat_template([{"role": "user", "content": content}], add_generation_prompt=True, enable_thinking=False)
        if isinstance(pre, str):
            pre = inner.encode(pre, add_special_tokens=False)
        return list(pre)

    def score(text, english=""):
        pre = prefix
        if mode == "en" and english:
            # The card's English side is known in the app: score the German as its translation.
            pre = chat_prefix("Übersetze ins Deutsche: " + english)
        ids = inner.encode(text, add_special_tokens=False)
        x = mx.array(pre + ids)[None]
        logits = model(x)
        lp = nn.log_softmax(logits[0, len(pre) - 1:-1, :].astype(mx.float32), axis=-1)
        tgt = mx.array(ids)
        return float(mx.take_along_axis(lp, tgt[:, None], axis=-1).sum().item()), len(ids)

    rows = []
    t0 = time.time()
    for it in items():
        scored = []
        for o in it["options"]:
            s = it["template"].format(o)
            s = s[0].upper() + s[1:] if it["template"].startswith("{}") else s
            scored.append((score(s, it.get("english", ""))[0], o))
        scored.sort(reverse=True)
        best, second = scored[0], scored[1]
        key_lp = next(lp for lp, o in scored if o == it["answer"])
        other = max(lp for lp, o in scored if o != it["answer"])
        rows.append(dict(id=it["id"], set=it["set"], answer=it["answer"], pick=best[1],
                         right=best[1] == it["answer"], margin=round(best[0] - second[0], 3),
                         key_margin=round(key_lp - other, 3),
                         sentence=it["template"].format("[" + best[1] + "]"),
                         scores={o: round(lp, 2) for lp, o in scored}))
    secs = time.time() - t0
    OUT.mkdir(exist_ok=True)
    json.dump(rows, open(OUT / f"{label}-{mode}.json", "w"), ensure_ascii=False, indent=1)

    n = len(rows)
    by = defaultdict(list)
    for r in rows:
        by[r["set"]].append(r)
    print(f"== {label} [{mode}] ({repo}) · {n} gaps · {secs:.0f}s · {secs / n * 1000:.0f} ms per gap")
    print(f"overall: {sum(r['right'] for r in rows)}/{n} = {sum(r['right'] for r in rows) / n:.1%}")
    for k in sorted(by):
        v = by[k]
        print(f"  {k:28s} {sum(r['right'] for r in v):3d}/{len(v):3d} = {sum(r['right'] for r in v) / len(v):.0%}")
    print("gate (answer only when the best option leads by ≥ τ nats):")
    for tau in (0, 0.5, 1, 2, 3, 4):
        kept = [r for r in rows if r["margin"] >= tau]
        if kept:
            wrong = sum(not r["right"] for r in kept)
            print(f"  τ={tau:<3}: answers {len(kept):3d}/{n} ({len(kept) / n:.0%}), wrong {wrong} ({wrong / len(kept):.1%})")
    print("misses:")
    for r in rows:
        if not r["right"] and len(sys.argv) > 4:
            print(f"  {r['id']}: key {r['answer']!r}, picked {r['pick']!r} by {r['margin']} · {r['sentence']}")


if __name__ == "__main__":
    main()
