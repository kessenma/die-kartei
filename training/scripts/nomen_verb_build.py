#!/usr/bin/env python3
"""Build the Nomen + Verb pair list: candidates -> attestation -> traps -> examples -> review files.

docs/NOMEN_VERB.md ▸ The lexicon is the plan. Nothing here decides what is correct German on a
model's say-so: a pair ships only when real sentences (Tatoeba) show it, its traps are NOT shown,
and a person has read the review.

Stages:
  1. candidates   data/nomen-verb/seed_pairs.txt (drafted list) + the dewiktionary dump's
                  "Charakteristische Wortkombinationen" / "Redewendungen" for each noun
  2. attestation  spaCy (de_core_news_md) over Tatoeba sentences holding the noun: the noun must
                  hang off the verb (object, subject of a passive, or inside the chunk's
                  preposition), with the chunk's preposition when it has one and none when not
  3. traps        a trap is flagged when Tatoeba or Wiktionary shows it with the noun
  4. examples     the best attested sentence: 5-14 words, Goethe vocabulary first, no names
  5. forms        3sg, Präteritum, Partizip II, auxiliary from Kaikki (de.wiktionary), cached
  6. LanguageTool on the chosen examples (public API, throttled), unless --no-lt
  7. review files candidates.json (bundle shape), review.csv, review.md, summary.json, README.md

Usage (from training/, with .venv):
    .venv/bin/python scripts/nomen_verb_build.py data/nomen-verb/2026-12
    .venv/bin/python scripts/nomen_verb_build.py data/nomen-verb/2026-12 --no-lt   # offline
Corpora: data/raw/deu_sentences.tsv (Tatoeba, CC-BY 2.0 FR), data/raw/dewiktionary-latest-
pages-articles.xml.bz2 (CC BY-SA). Both gitignored; see the README the run writes.
"""
from __future__ import annotations

import argparse
import bz2
import csv
import json
import re
import sqlite3
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]            # training/
REPO = ROOT.parent
SEED = ROOT / "data/nomen-verb/seed_pairs.txt"
VERDICTS = ROOT / "data/nomen-verb/trap_verdicts.txt"
OVERRIDES = ROOT / "data/nomen-verb/example_overrides.txt"
TATOEBA = ROOT / "data/raw/deu_sentences.tsv"
DUMP = ROOT / "data/raw/dewiktionary-latest-pages-articles.xml.bz2"
CACHE = ROOT / "data/nomen-verb/cache"
RES = REPO / "german-ai-flashcards/Resources"
WIKTIONARY = RES / "wiktionary_de.db"
GOETHE = [RES / f"{lv}_vocabulary.json" for lv in ("a1", "a2", "b1")]

FIELDS = ["noun", "genus", "chunk", "verb", "reflexive", "object", "level", "type", "english",
          "traps", "alternatives", "plainVerb"]
#: Tatoeba's stock characters: fine German, but a sentence about Tom teaches nothing a sentence
#: about "wir" doesn't, and a learner reads it as a name to look up.
NAMES = {"Tom", "Mary", "Maria", "John", "Johannes", "Alice", "Bob", "Ken", "Jim", "Jack", "Mike",
         "Paul", "Peter", "Toms", "Marias", "Tim", "Lisa", "Anna", "Thomas"}
CHUNK_PREPS = {"zur", "zum", "in", "im", "ins", "unter", "aufs", "außer", "um", "zu", "auf"}


# ------------------------------------------------------------------------------- 1. candidates

def read_seed(path: Path) -> tuple[list[dict], list[str]]:
    rows, errors = [], []
    for n, line in enumerate(path.read_text().splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) != len(FIELDS):
            errors.append(f"line {n}: {len(parts)} fields, want {len(FIELDS)}: {line}")
            continue
        r: dict = dict(zip(FIELDS, parts))
        r["reflexive"] = r["reflexive"] == "1"
        r["traps"] = [t for t in r["traps"].split(",") if t]
        r["alternatives"] = [t for t in r["alternatives"].split(",") if t]
        r["type"] = {"k": "kollokation", "f": "funktionsverbgefuege"}[r["type"]]
        r["plainVerb"] = r["plainVerb"] or None
        r["object"] = parse_object(r["object"])
        r["chunkPrep"] = chunk_prep(r["chunk"])
        r["id"] = slug(f"{strip_sich(r['chunk'])} {r['verb']}")
        rows.append(r)
    return rows, errors


def read_verdicts(path: Path) -> dict[tuple[str, str], str]:
    """(id, trap) -> the hand-read verdict on a trap the corpora showed beside its noun."""
    out = {}
    if path.exists():
        for line in path.read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                pid, trap, verdict = (p.strip() for p in line.split("|", 2))
                out[(pid, trap)] = verdict
    return out


def read_overrides(path: Path) -> dict[str, str]:
    """id -> „tatoeba:<id>“: the example sentence a reader picked over the ranking's choice."""
    out = {}
    if path.exists():
        for line in path.read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                pid, src = (p.strip() for p in line.split("|", 1))
                out[pid] = src.split()[0]
    return out


def parse_object(raw: str):
    if not raw:
        return None
    if "+" in raw:
        prep, case = raw.split("+")
        return {"prep": prep, "case": case}
    return {"case": raw}


def strip_sich(chunk: str) -> str:
    return re.sub(r"^sich\s+", "", chunk)


def chunk_prep(chunk: str) -> str | None:
    first = strip_sich(chunk).split()[0]
    return first.lower() if first.lower() in CHUNK_PREPS and first[0].islower() else None


def slug(text: str) -> str:
    t = unicodedata.normalize("NFKD", text.lower().replace("ß", "ss"))
    t = "".join(c for c in t if not unicodedata.combining(c))
    t = re.sub(r"\b(ein|eine|einen|einem|einer|der|die|das|den|dem|des|sein)\b", "", t)
    return re.sub(r"[^a-z]+", "-", t).strip("-")


# ------------------------------------------------------------------------------- Wiktionary dump

def wiktionary_sections(nouns: set[str]) -> dict[str, dict[str, list[str]]]:
    """noun -> {"K": [linked words], "R": [linked words]} from the dump, cached as JSON."""
    cache = CACHE / "wiktionary_sections.json"
    if cache.exists():
        data = json.loads(cache.read_text())
        if nouns <= set(data):
            return data
    if not DUMP.exists():
        print(f"  (no dump at {DUMP}; Wiktionary columns left empty)")
        return {}
    out: dict[str, dict[str, list[str]]] = {}
    title, buf, in_text = None, [], False
    with bz2.open(DUMP, "rt", encoding="utf-8") as f:
        for line in f:
            if "<title>" in line:
                title = line.split("<title>")[1].split("</title>")[0]
                continue
            if title not in nouns:
                continue
            if "<text" in line:
                in_text, buf = True, [line]
            elif in_text:
                buf.append(line)
            if in_text and "</text>" in line:
                in_text = False
                text = "".join(buf)
                # Only the German section.
                m = re.search(r"\(\{\{Sprache\|Deutsch\}\}\)(.*?)(?=\n== [^=]|\Z)", text, re.S)
                body = m.group(1) if m else text
                sec = {}
                for key, head in (("K", "Charakteristische Wortkombinationen"), ("R", "Redewendungen"),
                                  ("B", "Beispiele")):
                    words = []
                    for mm in re.finditer(r"\{\{" + head + r"\}\}(.*?)(?=\n\{\{[A-ZÄÖÜ]|\Z)", body, re.S):
                        words += re.findall(r"\[\[([^\]|#]+)", mm.group(1)) if key != "B" else [mm.group(1)]
                    sec[key] = words
                out[title] = sec
    CACHE.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps(out, ensure_ascii=False))
    return out


# ------------------------------------------------------------------------------- 2. attestation

def umlaut(stem: str) -> str:
    """The last vowel umlauted, as a plural does it: Zahn → Zähn, Vorwurf → Vorwürf, Raum → Räum."""
    i = max(stem.rfind(v) for v in "aouAOU")
    if i < 0:
        return stem
    if stem[i] == "u" and i > 0 and stem[i - 1] in "aA":
        i -= 1
    return stem[:i] + {"a": "ä", "o": "ö", "u": "ü", "A": "Ä", "O": "Ö", "U": "Ü"}[stem[i]] + stem[i + 1:]


def mine(rows: list[dict]) -> tuple[dict, dict]:
    """(noun, verb) -> list of hits; and noun -> Counter of every governing verb seen.

    A hit is {"id", "text", "prep", "tokens", "form"}: the sentence, the preposition the noun sits
    in (None when it sits in none), the token count and the verb form used."""
    cache = CACHE / "tatoeba_hits.json"
    nouns = sorted({r["noun"] for r in rows})
    key = "v3:" + ",".join(nouns)
    if cache.exists():
        data = json.loads(cache.read_text())
        if data.get("key") == key:
            hits = {tuple(k.split("|")): v for k, v in data["hits"].items()}
            return hits, {n: Counter(c) for n, c in data["verbs"].items()}

    import spacy
    stems = set()
    for n in nouns:
        s = n[:-1] if len(n) > 4 else n
        stems |= {s, umlaut(s)}
    pattern = re.compile(r"\b(?:" + "|".join(sorted(map(re.escape, stems), key=len, reverse=True)) + r")")
    sents = []
    with TATOEBA.open(encoding="utf-8") as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 3:
                continue
            sid, _, text = parts[:3]
            if len(text) <= 160 and pattern.search(text):
                sents.append((sid, text))
    print(f"  {len(sents)} Tatoeba sentences hold a candidate noun; parsing")
    nlp = spacy.load("de_core_news_md", disable=["ner"])
    noun_set = set(nouns)
    hits: dict[tuple[str, str], list] = defaultdict(list)
    verbs: dict[str, Counter] = defaultdict(Counter)
    t0 = time.time()
    for i, doc in enumerate(nlp.pipe((t for _, t in sents), batch_size=512)):
        sid, text = sents[i]
        for tok in doc:
            if tok.lemma_ not in noun_set or tok.pos_ not in ("NOUN", "PROPN"):
                continue
            prep = tok.head.text.lower() if tok.head.pos_ == "ADP" else None
            for verb_tok in governing_verbs(tok):
                lemma = verb_lemma(verb_tok)
                obj = object_like(tok, verb_tok)
                if obj:
                    verbs[tok.lemma_][lemma] += 1
                hits[(tok.lemma_, lemma)].append(
                    {"id": sid, "text": text, "prep": prep, "tokens": len(doc), "form": verb_tok.text,
                     "rel": tok.dep_ if prep is None else f"{tok.head.dep_}>{tok.dep_}", "obj": obj})
        if i and i % 20000 == 0:
            print(f"    {i} parsed, {time.time() - t0:.0f}s")
    CACHE.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps({"key": key, "hits": {"|".join(k): v for k, v in hits.items()},
                                 "verbs": verbs}, ensure_ascii=False))
    return hits, verbs


def governing_verbs(tok):
    """The verbs a noun belongs to: its ancestors up to three steps (through a preposition), and
    the participle or infinitive an auxiliary ancestor carries (passive, modal, Perfekt)."""
    out, node = [], tok
    for _ in range(3):
        if node.head is node:
            break
        node = node.head
        if node.pos_ in ("VERB", "AUX"):
            out.append(node)
            out += [c for c in node.children if c.dep_ == "oc" and c.pos_ in ("VERB", "AUX")]
            break
    return out


#: How a noun may hang off its verb for the pair to count: accusative / dative / genitive
#: object, a predicate noun of a copula pair, or (through its preposition) a prepositional
#: object or adverbial. Not the subject of an active verb: „Die Nachricht ließ ihn kalt“ says
#: nothing about *eine Nachricht lassen*.
OBJECT_DEPS = {"oa", "oa2", "da", "og", "pd", "cvc"}
PP_DEPS = {"mo", "op", "mnr", "pd", "cvc", "oa", "da"}


def object_like(noun, verb) -> bool:
    if noun.head.pos_ == "ADP":
        return noun.head.dep_ in PP_DEPS and (noun.head.head == verb or noun.head.head.head == verb)
    if noun.dep_ in OBJECT_DEPS:
        return True
    # The subject of a passive: „Eine Entscheidung wurde getroffen.“
    if noun.dep_ == "sb" and noun.head.lemma_ == "werden" and verb is not noun.head and verb.tag_ == "VVPP":
        return True
    return False


def verb_lemma(tok) -> str:
    prefix = "".join(c.text.lower() for c in tok.children if c.dep_ == "svp")
    lemma = tok.lemma_
    if lemma == "--":
        lemma = tok.text.lower()
    return prefix + lemma if prefix and not lemma.startswith(prefix) else lemma


def chunk_hits(r: dict, hits: dict, verb: str) -> list:
    """Hits of (noun, verb) in this entry's shape: inside its preposition, or in none."""
    want = r["chunkPrep"]
    out = []
    for h in hits.get((r["noun"], verb), []):
        if not h.get("obj"):
            continue
        if want:
            # zur = zu der, zum = zu dem, im = in dem, ins = in das, aufs = auf das
            norm = {"zur": "zu", "zum": "zu", "im": "in", "ins": "in", "aufs": "auf"}
            if norm.get(h["prep"], h["prep"]) == norm.get(want, want):
                out.append(h)
        elif h["prep"] is None:
            out.append(h)
    return out


# ------------------------------------------------------------------------------- 4. examples

def goethe_words() -> set[str]:
    words = set()
    for p in GOETHE:
        for e in json.loads(p.read_text()):
            words.add(e["word"].lower())
    return words


DETERMINERS = {"ein", "eine", "einen", "einem", "einer", "der", "die", "das", "den", "dem", "des",
               "sein", "seine", "ihr", "ihre", "sich"}
#: Spellings from before the 1996 reform: right in their day, wrong to learn from now.
OLD_SPELLING = re.compile(r"\b(mu(ß|ss)t?|daß|wußte|müßte|läßt|Schluß|Kuß)\b")


def fits_chunk(r: dict, text: str) -> bool:
    """The sentence uses the chunk itself: a prepositional chunk as written („zu Ende“, not „zu
    einem Ende“), and any word of a plain chunk that isn't an article („Erste“ in „Erste Hilfe“)."""
    chunk = strip_sich(r["chunk"])
    if r["chunkPrep"]:
        return re.search(r"(?<![\wäöüß])" + re.escape(chunk) + r"(?![\wäöüß])", text) is not None
    words = re.findall(r"[A-Za-zÄÖÜäöüß]+", text)
    needed = [w for w in chunk.split() if w.lower() not in DETERMINERS and w != r["noun"]
              and not w.startswith(r["noun"][:-1])]
    return all(w in words for w in needed)


def rank_examples(r: dict, candidates: list, goethe: set[str], nlp) -> list[dict]:
    """Every attested sentence fit to learn from, best first: 5-14 words, the chunk as written, no
    names, today's spelling, Goethe vocabulary, close to 8 words, a statement."""
    ranked, seen = [], set()
    for h in candidates:
        if h["text"] in seen:
            continue
        seen.add(h["text"])
        text = h["text"]
        words = re.findall(r"[A-Za-zÄÖÜäöüß]+", text)
        if not 5 <= len(words) <= 14 or any(w in NAMES for w in words) or text[-1:] not in ".!?":
            continue
        if OLD_SPELLING.search(text) or not fits_chunk(r, text):
            continue
        doc = nlp(text)
        content = [t for t in doc if t.pos_ in ("NOUN", "VERB", "ADJ", "ADV")]
        known = sum(1 for t in content if t.lemma_.lower() in goethe or t.text.lower() in goethe)
        coverage = known / max(1, len(content))
        score = (coverage >= 0.85, coverage, -abs(len(words) - 8), text[-1] == ".")
        ranked.append((score, {"text": text, "source": f"tatoeba:{h['id']}", "coverage": round(coverage, 2),
                               "form": h["form"]}))
    ranked.sort(key=lambda x: x[0], reverse=True)
    return [e for _, e in ranked]


# ------------------------------------------------------------------------------- 5. forms

def kaikki_forms(verb: str) -> dict | None:
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / f"kaikki-{slug(verb)}.jsonl"
    if not path.exists():
        url = "https://kaikki.org/dewiktionary/Deutsch/meaning/{}/{}/{}.jsonl".format(
            urllib.parse.quote(verb[0]), urllib.parse.quote(verb[:2]), urllib.parse.quote(verb))
        try:
            data = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "DieKartei/0.1"}),
                                          timeout=30).read()
        except Exception as e:  # noqa: BLE001
            print(f"  forms: {verb}: {e}")
            return None
        path.write_bytes(data)
    for line in path.read_text().splitlines():
        d = json.loads(line)
        if d.get("pos") != "verb":
            continue
        forms = d.get("forms", [])
        present = [f["form"] for f in forms if f.get("tags") == ["present"]]
        past = [f["form"] for f in forms if f.get("tags") == ["past"]]
        part = [f["form"] for f in forms if f.get("tags") == ["participle-2", "perfect"]]
        aux = [f["form"] for f in forms if f.get("tags") == ["auxiliary", "perfect"]]
        if len(present) >= 3 and past and part and aux:
            return {"3sg": present[2], "prät": past[0], "part": part[0], "aux": aux[0]}
    return None


# ------------------------------------------------------------------------------- 6. LanguageTool

def languagetool_url() -> tuple[str, float]:
    """A local server on LanguageTool's default port 8010 when one is running (`brew install
    languagetool`, then `languagetool-server --port 8010`; see the run README), else the public API
    at its free rate (20 requests a minute)."""
    try:
        langs = json.loads(urllib.request.urlopen("http://localhost:8010/v2/languages", timeout=2).read())
        if any(lang.get("longCode") == "de-DE" for lang in langs):
            return "http://localhost:8010/v2/check", 0.0
    except Exception:  # noqa: BLE001
        pass
    return "https://api.languagetool.org/v2/check", 3.2


def languagetool(texts: list[str]) -> dict[str, list[str]]:
    url, pause = languagetool_url()
    print(f"  LanguageTool: {url}")
    cache = CACHE / "languagetool.json"
    done = json.loads(cache.read_text()) if cache.exists() else {}
    todo = [t for t in texts if t not in done]
    for i, t in enumerate(todo):
        body = urllib.parse.urlencode({"text": t, "language": "de-DE"}).encode()
        for attempt in range(3):
            try:
                res = json.loads(urllib.request.urlopen(url, body, timeout=30).read())
                done[t] = [f"{m['rule']['id']}: {m['message']}" for m in res.get("matches", [])]
                break
            except Exception as e:  # noqa: BLE001
                time.sleep(10 * (attempt + 1))
                if attempt == 2:
                    print(f"  LT failed on {t!r}: {e}")
        cache.write_text(json.dumps(done, ensure_ascii=False))
        time.sleep(pause)
        if i and i % 20 == 0:
            print(f"    LanguageTool {i}/{len(todo)}")
    return done


# ------------------------------------------------------------------------------- main

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("--no-lt", action="store_true")
    ap.add_argument("--min-hits", type=int, default=2)
    args = ap.parse_args()
    out: Path = args.out if args.out.is_absolute() else ROOT / args.out
    out.mkdir(parents=True, exist_ok=True)

    rows, errors = read_seed(SEED)
    if errors:
        print("\n".join(errors))
        return 1
    ids = Counter(r["id"] for r in rows)
    dupes = [i for i, c in ids.items() if c > 1]
    if dupes:
        print("duplicate ids:", dupes)
        return 1
    print(f"{len(rows)} drafted pairs")

    db = sqlite3.connect(WIKTIONARY)

    def pos_of(word: str) -> set[str]:
        return {p for (p,) in db.execute("select pos from words where word=? and (translation is null or translation not like 'inflection of%')", (word,))}

    def genus_of(word: str) -> set[str]:
        return {g for (g,) in db.execute("select gender from words where word=? and pos='noun'", (word,)) if g}

    verdicts = read_verdicts(VERDICTS)
    example_overrides = read_overrides(OVERRIDES)
    wik = wiktionary_sections({r["noun"] for r in rows})
    hits, verbs_by_noun = mine(rows)
    goethe = goethe_words()
    import spacy
    nlp = spacy.load("de_core_news_md", disable=["ner"])

    results = []
    for r in rows:
        noun, verb = r["noun"], r["verb"]
        notes: list[str] = []
        own = chunk_hits(r, hits, verb)
        r["attested"] = len({h["id"] for h in own})
        # The dictionary.
        if "noun" not in pos_of(noun):
            notes.append("nv.noun.unknown")
        elif r["genus"] not in genus_of(noun):
            notes.append(f"nv.noun.genus (dictionary: {','.join(sorted(genus_of(noun))) or '-'})")
        for v in [verb] + r["traps"] + r["alternatives"] + ([r["plainVerb"]] if r["plainVerb"] else []):
            base = re.sub(r"^sich\s+", "", v).split()[0]
            if "verb" not in pos_of(base):
                notes.append(f"nv.verb.unknown ({v})")
        sec = wik.get(noun, {})
        listed = set(sec.get("K", [])) | set(sec.get("R", []))
        r["wiktionary"] = verb in listed or any(verb in w for w in listed)
        # Traps: shown with the noun in this shape anywhere?
        trap_report = {}
        for t in r["traps"]:
            th = chunk_hits(r, hits, t)
            trap_report[t] = {"tatoeba": len({h["id"] for h in th}), "wiktionary": t in listed,
                              "sample": [h["text"] for h in th[:3]]}
            if (th or t in listed) and (r["id"], t) not in verdicts:
                notes.append(f"nv.trap.attested ({t}: {len(th)} Tatoeba{', Wiktionary' if t in listed else ''})")
            if t in r["alternatives"] or t == verb:
                notes.append(f"nv.trap.isAlternative ({t})")
        for t, rep in trap_report.items():
            rep["verdict"] = verdicts.get((r["id"], t))
        r["trapReport"] = trap_report
        # Other verbs this noun takes in this shape: possible alternatives the draft missed.
        others = Counter()
        for v in verbs_by_noun.get(noun, {}):
            if v in (verb, *r["traps"], *r["alternatives"]) or v in ("sein", "haben", "werden") and v != verb:
                continue
            if not v.islower() or "verb" not in pos_of(v):
                continue  # a spaCy lemma slip („sag“, „wussen“), not a verb
            n = len({h["id"] for h in chunk_hits(r, hits, v)})
            if n >= 3:
                others[v] = n
        r["otherVerbs"] = others.most_common(6)
        r["exampleCandidates"] = rank_examples(r, own, goethe, nlp)[:6]
        override = example_overrides.get(r["id"])
        if override:
            pool = rank_examples(r, own, goethe, nlp) + [
                {"text": h["text"], "source": f"tatoeba:{h['id']}", "coverage": 0, "form": h["form"]} for h in own]
            r["exampleCandidates"] = [e for e in pool if e["source"] == override][:1] + r["exampleCandidates"]
            if not r["exampleCandidates"] or r["exampleCandidates"][0]["source"] != override:
                notes.append(f"nv.example.override ({override} is not an attested sentence)")
        r["example"] = r["exampleCandidates"][0] if r["exampleCandidates"] else None
        r["ownSample"] = [h["text"] for h in own[:3]]
        if r["attested"] < args.min_hits:
            notes.append(f"nv.unattested ({r['attested']} sentence{'s' if r['attested'] != 1 else ''})")
        if not r["example"]:
            notes.append("nv.example.none")
        forms = kaikki_forms(verb)
        if not forms:
            notes.append("nv.forms.missing")
        r["forms"] = forms
        r["notes"] = notes
        results.append(r)
        print(f"  {r['id']:32} {r['attested']:4}  {'; '.join(notes)}")

    if not args.no_lt:
        lt = languagetool([e["text"] for r in results for e in r["exampleCandidates"]])
        for r in results:
            for e in r["exampleCandidates"]:
                e["languagetool"] = lt.get(e["text"], [])
            if r["example"] and r["example"]["languagetool"] and r["id"] not in example_overrides:
                clean = [e for e in r["exampleCandidates"] if not e["languagetool"]]
                if clean:
                    r["example"] = clean[0]
            if r["example"] and r["example"].get("languagetool"):
                r["notes"].append("nv.example.languagetool")

    write_outputs(out, results)
    return 0


#: A trap the corpora show beside its noun rejects the pair until trap_verdicts.txt says why it's
#: fine (noise) or what the reader should know (note).
REJECTING = ("nv.noun.unknown", "nv.verb.unknown", "nv.trap.isAlternative", "nv.trap.attested",
             "nv.unattested", "nv.example.none", "nv.forms.missing")


def passes(r: dict) -> bool:
    return not any(n.startswith(REJECTING) for n in r["notes"])


def bundle_entry(r: dict) -> dict:
    e = {k: r[k] for k in ("id", "noun", "genus", "chunk", "verb", "reflexive", "object", "level", "type",
                            "english", "traps", "alternatives", "plainVerb", "forms")}
    e["genus"] = {"m": "der", "f": "die", "n": "das"}[r["genus"]]
    e["example"] = {"text": r["example"]["text"], "source": r["example"]["source"]} if r["example"] else None
    e["attested"] = r["attested"]
    return e


def write_outputs(out: Path, results: list[dict]) -> None:
    ok = [r for r in results if passes(r)]
    (out / "candidates.json").write_text(json.dumps({"version": 1, "entries": [bundle_entry(r) for r in ok]},
                                                    ensure_ascii=False, indent=1) + "\n")
    (out / "check.jsonl").write_text("".join(json.dumps({k: r[k] for k in ("id", "attested", "wiktionary", "notes", "trapReport", "otherVerbs")}, ensure_ascii=False) + "\n" for r in results))
    with (out / "review.csv").open("w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["id", "level", "pair", "english", "traps (should be wrong)", "alternatives (also right)",
                    "plain verb", "example", "attested", "gate", "reads_right", "note"])
        for r in results:
            w.writerow([r["id"], r["level"], pair_text(r), r["english"], ", ".join(r["traps"]),
                        ", ".join(r["alternatives"]), r["plainVerb"] or "",
                        r["example"]["text"] if r["example"] else "", r["attested"],
                        "ok" if passes(r) else "; ".join(r["notes"]), "", ""])
    lines = ["# Nomen + Verb — review", "",
             f"{len(ok)} of {len(results)} drafted pairs pass the gate "
             f"(B1 {sum(r['level'] == 'B1' for r in ok)}, B2 {sum(r['level'] == 'B2' for r in ok)}).", "",
             "For each row: is the pair natural German with this meaning? Are the traps really wrong "
             "with this noun? Is the example a good sentence to learn from? Mark `reads_right` in "
             "review.csv (✓ / ✗) and say why in `note`.", ""]
    for level in ("B1", "B2"):
        lines += [f"## {level}", ""]
        for r in [r for r in results if r["level"] == level]:
            mark = "" if passes(r) else "  ⛔ " + "; ".join(n for n in r["notes"] if n.startswith(REJECTING))
            lines.append(f"### {pair_text(r)} — *{r['english']}*{mark}")
            lines.append("")
            lines.append(f"- not: {', '.join('*' + t + '*' for t in r['traps'])}"
                         + (f" · also: {', '.join('*' + a + '*' for a in r['alternatives'])}" if r["alternatives"] else "")
                         + (f" · plain verb: *{r['plainVerb']}*" if r["plainVerb"] else ""))
            if r["example"]:
                lt_note = " · LanguageTool: " + "; ".join(r["example"]["languagetool"]) if r["example"].get("languagetool") else ""
                lines.append(f"- „{r['example']['text']}“ ({r['example']['source']}, Goethe words {int(r['example']['coverage'] * 100)}%){lt_note}")
                others = [e for e in r["exampleCandidates"] if e["source"] != r["example"]["source"]][:2]
                if others:
                    lines.append("  - other sentences: " + " · ".join(f"„{e['text']}“ ({e['source']})" for e in others))
            lines.append(f"- seen in {r['attested']} Tatoeba sentences" + (" · in Wiktionary" if r["wiktionary"] else ""))
            for t, rep in r["trapReport"].items():
                v = rep.get("verdict")
                if v and v.startswith("note"):
                    lines.append(f"- ℹ️ trap *{t}*: {v[5:].strip()}")
                elif not v and (rep["tatoeba"] or rep["wiktionary"]):
                    lines.append(f"- ⚠️ trap *{t}* seen beside the noun:")
                    lines += [f"  - „{s}“" for s in rep["sample"]] or ["  - (listed in Wiktionary)"]
            if not passes(r) and r["attested"]:
                lines += [f"  - seen: „{h}“" for h in r.get("ownSample", [])]
            if r["otherVerbs"]:
                lines.append("- other verbs Tatoeba shows with it: " + ", ".join(f"{v} ({n})" for v, n in r["otherVerbs"]))
            lines.append("")
    (out / "review.md").write_text("\n".join(lines))
    summary = {
        "drafted": len(results), "passing": len(ok),
        "byLevel": Counter(r["level"] for r in ok), "byType": Counter(r["type"] for r in ok),
        "byVerb": Counter(r["verb"] for r in ok).most_common(),
        "rejected": Counter(n.split(" ")[0] for r in results for n in r["notes"] if n.startswith(REJECTING)),
        "warnings": Counter(n.split(" ")[0] for r in results for n in r["notes"] if not n.startswith(REJECTING)),
    }
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=1) + "\n")
    print(json.dumps(summary, ensure_ascii=False))


def pair_text(r: dict) -> str:
    obj = r["object"]
    tail = f" {obj['prep']} (+{obj['case'][:3].capitalize()}.)" if obj and obj.get("prep") else ""
    who = {"dat": "jemandem ", "akk": "jemanden "}.get(obj.get("case"), "") if obj and not obj.get("prep") else ""
    chunk = r["chunk"]
    if chunk.startswith("sich "):
        return f"sich {who}{chunk[5:]} {r['verb']}{tail}"
    return f"{who}{chunk} {r['verb']}{tail}"


if __name__ == "__main__":
    sys.exit(main())
