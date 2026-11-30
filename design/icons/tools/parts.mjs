// node parts.mjs <config.yaml> <sourceDir>  → JSON on stdout:
// { name: { "<weight>": { pos: "<svg>", neg: "<svg>" } } }
// pos = everything that adds ink (filled silhouette + strokes), neg = the detail cut-outs.
// Weights get the DNA stroke scaled like SF/Material weight groups.
import fs from 'node:fs';
const SKILL = process.env.DRAW_ICONS_SCRIPTS || `${process.env.HOME}/.hermes/skills/creative/draw-icons/scripts`;
const { parse } = await import(`${SKILL}/node_modules/yaml/dist/index.js`);
const { resolved } = await import(`${SKILL}/lib/config.js`);
const { listSources, loadSource } = await import(`${SKILL}/lib/source.js`);
const { compileSvg } = await import(`${SKILL}/lib/compile.js`);
const { role } = await import(`${SKILL}/lib/svg.js`);

const [cfgFile, dir] = process.argv.slice(2);
const cfg = resolved(parse(fs.readFileSync(cfgFile, 'utf8')));
const WEIGHTS = { 'Light-M': 0.75, 'Regular-M': 1, 'Semibold-M': 1.125, 'Bold-M': 1.25 };
const out = {};
for (const e of listSources(dir).filter((e) => e.kind === 'icon')) {
  const src = loadSource(e);
  out[e.name] = {};
  for (const [w, k] of Object.entries(WEIGHTS)) {
    const dna = { ...cfg.dna, stroke: cfg.dna.stroke * k };
    const pos = compileSvg({ ...src, elements: src.elements.filter((x) => role(x) !== 'detail') }, dna);
    const details = src.elements.filter((x) => role(x) === 'detail');
    const neg = details.length
      ? compileSvg({ ...src, elements: details.map((x) => ({ ...x, attrs: { ...x.attrs, 'data-role': undefined } })) }, dna, { style: 'outline' })
      : null;
    out[e.name][w] = { pos, neg };
  }
}
process.stdout.write(JSON.stringify(out));
