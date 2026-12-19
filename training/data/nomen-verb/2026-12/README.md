# Nomen + Verb · run 2026-12

The first pair list for docs/NOMEN_VERB.md (Phase 0). Built 2026-12-01 by
`scripts/nomen_verb_build.py`; nothing here is in the app yet.

## Result

- **114 pairs drafted** (`../seed_pairs.txt`), 13 more dropped by hand before the build (listed
  there as comments, each with the reason: the trap turned out to be right German).
- **105 pass the gate**: B1 51, B2 54; 73 Kollokationen, 32 Funktionsverbgefüge. The app's own
  gate agrees (`kasus-cli audit-nomenverb candidates.json`: 105/105, composition OK).
- **9 rejected**: 7 with fewer than two Tatoeba sentences, 1 with no usable example, 1 whose
  trap Wiktionary lists as right (Anzeige aufgeben + stellen).
- Every kept pair: attested in Tatoeba (median 27 sentences, at least 2), every trap checked
  against Tatoeba and Wiktionary (41 hits read by hand: `../trap_verdicts.txt`), a real example
  sentence (LanguageTool-clean but 2 style notes, 11 picked by hand: `../example_overrides.txt`),
  verb forms from Wiktionary.
- Most common answers: machen 15, stellen 10, nehmen 8, bringen 7 (cap is 20% each).

## Files

| File | What |
|---|---|
| `review.md` | **the one to read**: every pair with its traps, alternatives, example and notes |
| `review.csv` | the same, one row each, with empty `reads_right` and `note` columns |
| `candidates.json` | the passing pairs in the app's format (`NomenVerbFile`) |
| `check.jsonl` | the gate's notes, trap evidence and other verbs seen, per pair |
| `summary.json` | counts |

## For Kyle — questions (answer here or in chat, all at once)

Answer on your phone: https://questions.diekartei.app/b/nomen-verb (the ids match).

1. **The read.** In `review.csv`, put ✓ or ✗ in `reads_right` for each row (a note on any ✗).
   All 105 take about half an hour; if that's too much, every B2 row plus any B1 row with an ℹ️
   line in `review.md`. Your teacher's eye on a dozen B2 rows would be worth more than mine.
   Then `python3 scripts/nomen_verb_review.py data/nomen-verb/2026-12 --merge` (or tell me to).
2. **„um Hilfe fragen“** shows in 4 Tatoeba sentences and is common in speech; written standard
   is „um Hilfe bitten“. Keep *fragen* as the trap (my pick), or drop the pair?
3. **„in Frage stellen“ or „infrage stellen“?** Both are correct; Duden recommends *infrage*
   and LanguageTool flags *in Frage* as a style note. The list uses *in Frage* (what most
   teachers write); the app will accept both when grading either way.
4. **Pairs with too little evidence** (one Tatoeba sentence or no usable example):
   eine Ausbildung machen, eine Versicherung abschließen, den Überblick behalten,
   Rücksprache halten, Protokoll führen, Bilanz ziehen, eine Behauptung aufstellen, eine
   Auswahl treffen, eine Anzeige aufgeben. They're real pairs; the corpus is just small.
   Should I add a "vouched" list so the ones you OK ship with their one sentence? I'd vouch
   for the first three (B1 everyday and job German).

## Rebuild

From `training/`, with the environment below:

```bash
.venv/bin/python scripts/nomen_verb_build.py data/nomen-verb/2026-12          # ~2 min with caches
.venv/bin/python scripts/nomen_verb_build.py data/nomen-verb/2026-12 --no-lt  # skip LanguageTool
training/kasus_cli/build.sh && training/kasus_cli/build/kasus-cli audit-nomenverb data/nomen-verb/2026-12/candidates.json
```

A wrong row is fixed at its source (`seed_pairs.txt`, `trap_verdicts.txt`,
`example_overrides.txt`), never in this folder. Caches (`../cache/`, gitignored) hold the
Tatoeba parse, the Wiktionary sections, the Kaikki verb forms and LanguageTool answers; delete
`cache/tatoeba_hits.json` after changing the mining code (or bump its key in the script).

## Environment (installed on the Mac mini, 2026-12-01)

- **`training/.venv`** (gitignored): `uv venv --python 3.12 .venv`, then
  `uv pip install --python .venv/bin/python spacy language_tool_python` and
  `.venv/bin/python -m spacy download de_core_news_md`. (The older scripts use
  `de_core_news_sm`; `_md` parses the noun–verb relations better.)
- **LanguageTool, local**: `brew install languagetool` (brings a Java runtime). Start it only
  while building: `languagetool-server --port 8010` (port 8081 is taken on this Mac). Without it
  the script falls back to the public API at 20 requests a minute.
- **Corpora** in `training/data/raw/` (gitignored): `deu_sentences.tsv` from
  <https://downloads.tatoeba.org/exports/per_language/deu/deu_sentences.tsv.bz2> (CC-BY 2.0 FR)
  and `dewiktionary-latest-pages-articles.xml.bz2` from
  <https://dumps.wikimedia.org/dewiktionary/latest/> (CC BY-SA; ~270 MB). Kaikki's JSON leaves
  out the *Charakteristische Wortkombinationen* section, hence the raw dump.
