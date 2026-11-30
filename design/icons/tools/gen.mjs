// Writes the spike's icon sources once per candidate DNA (same geometry, corners per family).
// node gen.mjs  → cand/<name>/*.svg for every cand/<name>.yaml
import fs from 'node:fs';
import path from 'node:path';
const SKILL = process.env.DRAW_ICONS_SCRIPTS || `${process.env.HOME}/.hermes/skills/creative/draw-icons/scripts`;
const { parse } = await import(`${SKILL}/node_modules/yaml/dist/index.js`);
const { roundPolyline, rect } = await import(`${SKILL}/lib/shape.js`);

const here = process.argv[2] ? path.resolve(process.argv[2]) : path.resolve(path.dirname(new URL(import.meta.url).pathname), '../candidates');
const r3 = (n) => +n.toFixed(3);

function icons(dna) {
  const fam = dna.corners.family;
  const L = dna.corners.radius.large, S = dna.corners.radius.small;
  const poly = (pts, r, closed = false, boost = false) => roundPolyline(pts, r, fam, closed, { diagonalBoost: boost });
  const svg = (body, attrs = '') =>
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"${attrs}>\n${body.map((l) => '  ' + l).join('\n')}\n</svg>\n`;
  const P = (d, role) => `<path d="${d}"${role ? ` data-role="${role}"` : ''}/>`;
  const C = (cx, cy, r, role) => `<circle cx="${cx}" cy="${cy}" r="${r}"${role ? ` data-role="${role}"` : ''}/>`;
  const filled = ' data-style="filled"';

  // house: 45° roof, door
  const housePts = [[4, 21], [4, 11], [12, 3], [20, 11], [20, 21]];
  const house = poly(housePts, L, true, true);
  const door = poly([[10, 21], [10, 15], [14, 15], [14, 21]], S);

  // checklist: three check + line rows
  const rows = [6, 12, 18];
  const checks = rows.map((y) => poly([[3, y], [5, y + 2], [9, y - 2]], S));
  const lines = rows.map((y) => `M13 ${y}h8`);

  // head in profile facing right: cranium circle (11,10) r8, 45° nose, jaw, neck
  const nape = [6.2, 16.4];
  const face = poly([[19, 10], [21, 12], [19, 14], [19, 17], [15, 17], [15, 22]], [0, S, L, S, S, 0]);
  const headD = `M6.2 22V16.4A8 8 0 1 1 19 10` + face.replace(/^M[\d.\s,-]+?(?=[A-Za-z])/, '');
  const headSil = headD + 'H6.2Z';

  // gear: 8 block teeth (flanks parallel to each tooth's axis, so 0/45/90), root arcs, hub
  const GR = 7.5, GT = 10, GW = 1.25;
  const gearD = (() => {
    let d = '';
    const pts = [];
    for (let k = 0; k < 8; k++) {
      const a = (k * Math.PI) / 4, ax = [Math.cos(a), Math.sin(a)], pp = [-Math.sin(a), Math.cos(a)];
      const h = Math.sqrt(GR * GR - GW * GW);
      const at = (r, o) => [r3(12 + ax[0] * r + pp[0] * o), r3(12 + ax[1] * r + pp[1] * o)];
      pts.push([at(h, -GW), at(GT, -GW), at(GT, GW), at(h, GW)]);
    }
    pts.forEach((t, k) => {
      const seg = poly(t, [0, S, S, 0]);
      d += k === 0 ? seg : seg.replace(/^M/, 'L');
      const next = pts[(k + 1) % 8][0];
      d += `A${GR} ${GR} 0 0 1 ${next[0]} ${next[1]}`;
    });
    return d + 'Z';
  })();

  // index cards (Karteikarten): front card with its header rule, one card behind
  const card = rect(3, 9, 18, 12, L, dna);
  const rule = 'M3 13h18';
  const back = 'M5 5h14';

  // open book: two pages meeting at a spine, all edges 0/45/90
  const bookPts = [[12, 7], [9, 4], [2, 4], [2, 18], [9, 18], [12, 21], [15, 18], [22, 18], [22, 4], [15, 4]];
  const book = poly(bookPts, [0, L, L, L, L, 0, L, L, L, L], true);
  const spine = 'M12 7v14';

  return {
    house: svg([P(house), P(door)], ' data-aliases="home"'),
    'house-filled': svg([P(house, 'silhouette'), P('M11.5 21v-5h1v5', 'detail')], filled + ' data-aliases="home selected" data-waive-gap="door is two strokes on purpose: they merge into one solid door cut"'),
    checklist: svg([...checks.map((d) => P(d)), ...lines.map((d) => P(d))], ' data-aliases="grammar"'),
    head: svg([P(headD), P(rect(8, 8, 6, 4, S, dna))], ' data-aliases="library mind brain.head.profile"'),
    'head-filled': svg([P(headSil, 'silhouette'), P(rect(8, 8, 6, 4, S, dna), 'detail')], filled + ' data-aliases="library selected"'),
    gear: svg([P(gearD), C(12, 12, 3)], ' data-aliases="settings"'),
    'gear-filled': svg([P(gearD, 'silhouette'), C(12, 12, 3, 'detail')], filled + ' data-aliases="settings selected"'),
    'index-cards': svg([P(card), P(rule), P(back)], ' data-aliases="vocabulary deck kartei rectangle.stack"'),
    'index-cards-filled': svg([P(card, 'silhouette'), P('M7 13h10', 'detail'), P(back)], filled + ' data-aliases="vocabulary tile"'),
    'book-open': svg([P(book), P(spine)], ' data-aliases="reading book.pages"'),
    'book-open-filled': svg([P(book, 'silhouette'), P(spine, 'detail')], filled + ' data-aliases="reading tile"'),
  };
}

for (const f of fs.readdirSync(here).filter((f) => f.endsWith('.yaml'))) {
  const cfg = parse(fs.readFileSync(path.join(here, f), 'utf8'));
  const dna = { corners: { radius: { large: 2, small: 1 } }, ...cfg.dna };
  const out = path.join(here, f.replace(/\.yaml$/, ''));
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(out, { recursive: true });
  for (const [name, text] of Object.entries(icons(dna))) fs.writeFileSync(path.join(out, name + '.svg'), text);
  console.log(f, '→', Object.keys(icons(dna)).length, 'sources');
}
