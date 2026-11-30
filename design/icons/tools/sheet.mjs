import fs from 'node:fs';
import path from 'node:path';
const SKILL = process.env.DRAW_ICONS_SCRIPTS || `${process.env.HOME}/.hermes/skills/creative/draw-icons/scripts`;
const { Resvg } = (await import(`${SKILL}/node_modules/@resvg/resvg-js/index.js`)).default ?? await import(`${SKILL}/node_modules/@resvg/resvg-js/index.js`);
const [dir, outPng] = process.argv.slice(2);
const sets = fs.readdirSync(dir).filter((d) => d.endsWith('.symbolset')).sort();
const W = ['Light-M', 'Regular-M', 'Semibold-M', 'Bold-M'];
let cells = '', y = 0;
for (const s of sets) {
  const svg = fs.readFileSync(path.join(dir, s, s.replace('.symbolset', '.svg')), 'utf8');
  W.forEach((w, i) => {
    const m = svg.match(new RegExp(`<g id="${w}"[^>]*><path d="([^"]+)"`));
    if (m) cells += `<g transform="translate(${10 + i * 70} ${y + 100})"><rect x="-5" y="-100" width="130" height="130" fill="#eef" transform="scale(0.5)"/><path fill-rule="nonzero" transform="scale(0.5)" d="${m[1]}"/></g>`;
  });
  cells += `<text x="300" y="${y + 40}" font-size="12" font-family="Helvetica">${s.replace('.symbolset', '')}</text>`;
  y += 72;
}
const page = `<svg xmlns="http://www.w3.org/2000/svg" width="460" height="${y + 20}"><rect width="100%" height="100%" fill="#fff"/>${cells}</svg>`;
fs.writeFileSync(outPng, new Resvg(page, { fitTo: { mode: 'zoom', value: 1.5 }, font: { loadSystemFonts: true } }).render().asPng());
