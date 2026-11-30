#!/usr/bin/env python3
"""Draw-icons sources → symbolsets usable by Xcode (custom symbols) and SkipUI (Android).

    python3 design/icons/tools/symbolsets.py <config.yaml> <sourceDir> <outDir> [--prefix dk.]

Needs picosvg + skia-pathops (pip install picosvg) and the draw-icons skill (DRAW_ICONS_SCRIPTS).

Runs parts.mjs (compiles each source per weight with the draw-icons compiler), turns strokes into
filled outlines with picosvg, subtracts the detail cut-outs with skia-pathops, and writes one
`<prefix><sf-name>.symbolset` per SF name in MAP, in the Material-template geometry that
scripts/android_symbols.py documents (SkipUI reads the direct <path>s of each weight group,
NonZero, ignoring transforms; actool needs all six guide lines).
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

import pathops
from picosvg.svg import SVG
from picosvg.svg_pathops import remove_overlaps, skia_path, svg_commands, transform
from picosvg.svg_transform import Affine2D
from picosvg.svg_types import SVGPath

HERE = Path(__file__).resolve().parent
NODE = next(Path.home().glob(".hermes/tools/node-*/bin/node"))

# SF name the apps use → draw-icons source
MAP = {
    "house": "house", "house.fill": "house-filled",
    "checklist": "checklist", "checklist.checked": "checklist",
    "brain.head.profile": "head", "brain.head.profile.fill": "head-filled",
    "gearshape.2": "gear", "gearshape.2.fill": "gear-filled",
    "rectangle.stack": "index-cards", "rectangle.stack.fill": "index-cards-filled",
    "book.pages": "book-open",
}

BASELINE_M, CAPLINE_M = 1126.0, 1055.54
BOX, CENTRE_Y = 120.0, -35.23
GROUP_X = {"Light-M": 1098.18, "Regular-M": 1394.06, "Semibold-M": 1689.91, "Bold-M": 1985.97}
GUIDE_Y = {"S": (696, 625.541), "M": (BASELINE_M, CAPLINE_M), "L": (1556, 1485.54)}
GUIDES = "".join(
    f'<line id="{kind}-{sc}" style="fill:none;stroke:#27AAE1;stroke-width:0.577;" x1="263" x2="3036" '
    f'y1="{y:g}" y2="{y:g}"/>'
    for sc, ys in GUIDE_Y.items() for kind, y in zip(("Baseline", "Capline"), ys))
CONTENTS = '{"symbols":[{"filename":"%s.svg","idiom":"universal"}],"info":{"author":"xcode","version":1}}\n'


def union_of(svg_text: str) -> pathops.Path:
    pico = SVG.fromstring(svg_text).topicosvg()
    acc = pathops.Path()
    for shape in pico.shapes():
        p = shape.as_path()
        clean = skia_path(remove_overlaps(p.as_cmd_seq(), p.fill_rule), "nonzero")
        acc = pathops.op(acc, clean, pathops.PathOp.UNION, fix_winding=True)
    return acc


def glyph_d(pos: str, neg: str | None) -> str:
    path = union_of(pos)
    if neg:
        path = pathops.op(path, union_of(neg), pathops.PathOp.DIFFERENCE, fix_winding=True)
    s = BOX / 24
    cmds = transform(svg_commands(path), Affine2D(s, 0, 0, s, 0, CENTRE_Y - BOX / 2))
    return SVGPath.from_commands(cmds).round_floats(2).d


def template(paths: dict[str, str]) -> str:
    groups = "".join(f'<g id="{gid}" transform="matrix(1 0 0 1 {GROUP_X[gid]:g} {BASELINE_M:g})">'
                     f'<path d="{d}"/></g>' for gid, d in paths.items())
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="3300" height="2000">'
            f'<g id="Guides">{GUIDES}</g><g id="Symbols">{groups}</g></svg>\n')


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    prefix = ""
    if "--prefix" in sys.argv:
        prefix = sys.argv[sys.argv.index("--prefix") + 1]
        args.remove(prefix)
    cfg, src, out = args
    data = json.loads(subprocess.run([str(NODE), str(HERE / "parts.mjs"), cfg, src],
                                     check=True, capture_output=True, text=True).stdout)
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    for sf, name in MAP.items():
        weights = data[name]
        svg = template({w: glyph_d(v["pos"], v["neg"]) for w, v in weights.items()})
        d = out / f"{prefix}{sf}.symbolset"
        d.mkdir(exist_ok=True)
        for old in d.glob("*.svg"):
            old.unlink()
        (d / f"{prefix}{sf}.svg").write_text(svg)
        (d / "Contents.json").write_text(CONTENTS % f"{prefix}{sf}")
    print(f"wrote {len(MAP)} symbolsets to {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
